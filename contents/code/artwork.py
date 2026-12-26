"""Load, prepare and save artwork for the Plasma widget."""

import base64
import json
import ipaddress
import socket
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
from urllib.parse import unquote, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener


MAX_IMAGE_BYTES = 10 * 1024 * 1024
MAX_MEDIA_BYTES = 64 * 1024 * 1024
MEDIA_PATH = re.compile(r"\.(?:jpg|jpeg|png|webp|gif|webm|mp4)$", re.I)


def validate_media_url(url, source_base=""):
    parsed = urlsplit(url)
    if (parsed.scheme not in {"https", "http"} or not parsed.hostname or parsed.username
            or parsed.password or (source_base and not MEDIA_PATH.search(parsed.path))):
        raise ValueError("Unexpected media URL")
    source_host = urlsplit(source_base).hostname
    if parsed.hostname != source_host:
        addresses = socket.getaddrinfo(parsed.hostname, parsed.port or (443 if parsed.scheme == "https" else 80))
        if not addresses or any(not ipaddress.ip_address(item[4][0]).is_global for item in addresses):
            raise ValueError("Unexpected private media host")

CACHE_NAME = re.compile(r"image-[a-zA-Z0-9_-]+\.(?:jpg|png|webp|gif|webm|mp4)")
PNG = b"\x89PNG\r\n\x1a\n"


class ImageRedirect(HTTPRedirectHandler):
    def __init__(self, source_base):
        self.source_base = source_base

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        validate_media_url(newurl, self.source_base)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def cache_dir():
    runtime = os.environ.get("XDG_RUNTIME_DIR")
    base = Path(runtime) if runtime else Path(tempfile.gettempdir())
    directory = base / f"plasma-anime-window-{os.getuid()}"
    directory.mkdir(mode=0o700, exist_ok=True)
    entry = directory.lstat()
    if not stat.S_ISDIR(entry.st_mode) or entry.st_uid != os.getuid() or entry.st_mode & 0o077:
        raise PermissionError("The image cache is not private")
    return directory


def cache_file(token):
    if not CACHE_NAME.fullmatch(token):
        raise ValueError("Invalid image token")
    return cache_dir() / token


def download(url, source_base=""):
    validate_media_url(url, source_base)
    request = Request(url, headers={
        "User-Agent": "Plasma-Anime-Window/1.18",
        "Accept": "image/jpeg,image/png,image/webp,image/gif,video/webm,video/mp4",
    })
    chunks = []
    animated = Path(urlsplit(url).path).suffix.lower() in {".gif", ".webm", ".mp4"}
    remaining = (MAX_MEDIA_BYTES if animated else MAX_IMAGE_BYTES) + 1
    deadline = time.monotonic() + 16
    with build_opener(ImageRedirect(source_base)).open(request, timeout=9) as response:
        mime = response.headers.get_content_type()
        while remaining:
            chunk = response.read1(min(65536, remaining))
            if not chunk:
                break
            chunks.append(chunk)
            remaining -= len(chunk)
            if time.monotonic() > deadline:
                raise TimeoutError("Image download timed out")
    data = b"".join(chunks)
    if not data or not remaining:
        raise ValueError("Unsupported image size")
    if mime == "image/png" and data.startswith(PNG):
        return data, ".png"
    if mime == "image/jpeg" and data.startswith(b"\xff\xd8\xff"):
        return data, ".jpg"
    if mime == "image/webp" and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return data, ".webp"
    if mime in {"image/gif", "application/octet-stream"} and data.startswith((b"GIF87a", b"GIF89a")):
        return data, ".gif"
    if mime in {"video/webm", "application/octet-stream"} and data.startswith(b"\x1a\x45\xdf\xa3"):
        return data, ".webm"
    if mime in {"video/mp4", "application/octet-stream"} and data[4:8] == b"ftyp":
        return data, ".mp4"
    raise ValueError("Unexpected media format")


def has_audio_track(path):
    probe = subprocess.run(
        ["ffprobe", "-v", "error", "-protocol_whitelist", "file",
         "-select_streams", "a", "-show_entries", "stream=index", "-of", "json", str(path)],
        capture_output=True, check=True, timeout=5,
    )
    return bool(json.loads(probe.stdout)["streams"])


def prepare(url, source_base=""):
    data, extension = download(url, source_base)
    with tempfile.NamedTemporaryFile(dir=cache_dir(), prefix="image-", suffix=extension, delete=False) as file:
        try:
            file.write(data)
            file.flush()
        except OSError:
            Path(file.name).unlink(missing_ok=True)
            raise
    path = Path(file.name)
    kind = "gif" if extension == ".gif" else "video" if extension in {".webm", ".mp4"} else "image"
    try:
        has_audio = kind == "video" and has_audio_track(path)
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        path.unlink(missing_ok=True)
        raise ValueError("Could not inspect video tracks") from error
    return {"token": path.name, "image": path.as_uri(), "kind": kind, "hasAudio": has_audio}


def save(token, site, post_id, folder_url):
    if not re.fullmatch(r"[a-z0-9][a-z0-9_-]{0,80}", site):
        raise ValueError("Invalid source")
    folder = urlsplit(folder_url)
    if (folder.scheme != "file" or folder.netloc not in ("", "localhost") or folder.query
            or folder.fragment or not folder.path.startswith("/") or not re.fullmatch(r"[1-9][0-9]*", post_id)):
        raise ValueError("Invalid folder or post")
    source = cache_file(token)
    directory = Path(unquote(folder.path))
    with source.open("rb") as input_file:
        for index in range(1000):
            suffix = f"-{index + 1}" if index else ""
            destination = directory / f"{site}-{post_id}{suffix}{source.suffix}"
            try:
                output_file = destination.open("xb")
            except FileExistsError:
                continue
            try:
                with output_file:
                    shutil.copyfileobj(input_file, output_file)
            except OSError:
                destination.unlink(missing_ok=True)
                raise
            return {"name": destination.name}
    raise FileExistsError("No unused filename")


def thumbnail(token):
    path = cache_file(token)
    frame = subprocess.run(
        ["ffmpeg", "-nostdin", "-v", "error", "-protocol_whitelist", "file",
         "-threads", "1", "-i", str(path), "-frames:v", "1", "-vf",
         "scale=112:112:force_original_aspect_ratio=decrease", "-q:v", "5",
         "-c:v", "mjpeg", "-f", "image2pipe", "pipe:1"],
        capture_output=True, timeout=6, check=True,
    ).stdout
    if not frame or len(frame) > 32768:
        return {}
    return {"preview": "data:image/jpeg;base64," + base64.b64encode(frame).decode("ascii")}


def main():
    operation, _job, *args = sys.argv[1:]
    if operation == "prepare":
        result = prepare(*args)
    elif operation == "save":
        result = save(*args)
    elif operation == "thumbnail":
        try:
            result = thumbnail(*args)
        except (OSError, subprocess.SubprocessError):
            result = {}
    elif operation == "release":
        cache_file(*args).unlink(missing_ok=True)
        result = {}
    else:
        raise ValueError("Unknown operation")
    print(json.dumps(result))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, TypeError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
