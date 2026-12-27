import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import QtQuick.Window
import QtMultimedia as Media
import QtCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import "Posts.js" as Posts
import "Panel.js" as Panel

PlasmoidItem {
    id: root

    property real artworkRatio: 0.8
    readonly property bool fixedFrame: Plasmoid.configuration.fixedFrame
    readonly property bool cropActive: fixedFrame && Plasmoid.configuration.cropArtwork
    implicitWidth: 330
    implicitHeight: fixedFrame ? 420 : Math.round(Math.min(440, 310 / artworkRatio) + 48)
    Layout.preferredHeight: implicitHeight
    Layout.minimumWidth: 206
    Layout.minimumHeight: 152
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    fullRepresentation: Item {
        id: gallery

        implicitWidth: 330
        implicitHeight: root.implicitHeight

        readonly property string searchTags: Plasmoid.configuration.searchTags
        readonly property var scoreFilter: Posts.scoreFilter(Plasmoid.configuration.scoreMode,
                                                             Plasmoid.configuration.scoreValue)
        readonly property bool autoRotate: Plasmoid.configuration.autoRotate
        readonly property int refreshMinutes: Plasmoid.configuration.refreshMinutes
        readonly property var site: Posts.selectedSource(Plasmoid.configuration.sourceRecords,
                                                        Plasmoid.configuration.sourceId, Plasmoid.configuration.sourceSite)
        readonly property string ratings: Posts.checkedRatings(site, Plasmoid.configuration.ratings,
                                                               Plasmoid.configuration.rating).join(",")
        readonly property int mediaSelection: Posts.savedMediaSelection(Plasmoid.configuration.mediaSelection,
                                                                         Plasmoid.configuration.mediaFormat,
                                                                         Plasmoid.configuration.mediaMode,
                                                                         Plasmoid.configuration.videosEnabled)
        property int wantedMediaSelection: 0
        property bool mediaVisible: false
        readonly property bool pinned: Plasmoid.configuration.lockedPost !== ""
        property bool deferredSearch: false
        property var restoredPin: null
        readonly property string fileKind: imageFile ? imageFile.kind : ""
        readonly property bool fileHasAudio: fileKind === "video" && imageFile.hasAudio === true
        readonly property url mediaUrl: imageFile ? imageFile.image : ""
        readonly property int postPeriod: Plasmoid.configuration.postPeriod
        property var wantedCutoff: null
        readonly property int browseMode: Plasmoid.configuration.browseMode
        readonly property var browseOrder: browseMode > 0
            ? Posts.selectedOrder(Posts.browseOrders(site.engine), Plasmoid.configuration.browseOrder, browseMode)
            : null
        property bool favoritesView: false
        property bool historyView: false
        readonly property var sourcesForHistory: Posts.sourceList(Plasmoid.configuration.sourceRecords, false)
        readonly property var history: Posts.recentPosts(Plasmoid.configuration.randomHistory)
        readonly property string historyRequest: Plasmoid.configuration.historyRequest
        onHistoryRequestChanged: {
            if (initialized && historyRequest)
                Qt.callLater(openHistoryRequest);
        }

        function openHistoryRequest() {
            const key = historyRequest;
            Plasmoid.configuration.historyRequest = "";
            const post = history.find(item => item.site + ":" + item.id === key);
            showSaved(post, false, true);
        }

        readonly property int historyIndex: candidate ? history.findIndex(item =>
            item.site === candidate.site && item.id === candidate.id) : -1
        readonly property bool browsing: historyView || favoritesView || (browseMode > 0 && !(candidate && candidate.direct))
        property var wantedBrowseOrder: null
        property var browseStreams: []
        property var browseHistory: []
        property var browseSeen: new Set()
        property int browseIndex: -1
        property bool browseEnd: false
        property var pendingRatings: []
        property var wantedSite: null
        property string wantedRating: ""
        property bool initialized: false
        property var wantedTags: []
        property var wantedScore: null
        property var request: null
        property int generation: 0
        property var choices: []
        property int beforeId: 0
        property bool morePages: true
        property int attempts: 0
        property var candidate: null
        property var imageFile: null
        property var downloadTarget: null
        property bool reloadAfterDownload: false
        property string downloadNotice: ""
        property int lastId: 0
        property bool loading: false
        property string statusText: ""

        readonly property var favorites: Posts.readFavorites(Plasmoid.configuration.favoritePosts)
        readonly property int favoriteIndex: {
            if (!mediaVisible || !candidate)
                return -1;
            const current = Posts.savedPost(candidate);
            return favorites.findIndex(item => Posts.samePost(item, current));
        }
        readonly property bool canChange: !pinned && !loading && !downloadTarget
        readonly property bool canLike: mediaVisible && !loading && !!candidate
        readonly property var postSource: candidate && !candidate.direct
            ? sourcesForHistory.find(item => item.key === candidate.site) : null

        function toggleFavorite() {
            if (!canLike)
                return;
            const post = Posts.savedPost(candidate);
            if (favoriteIndex >= 0)
                removeFavorite(post);
            else
                saveFavorites([post].concat(favorites));
        }

        readonly property bool pinAvailable: autoRotate || root.fixedFrame || pinned
        readonly property bool pinEnabled: !loading && !downloadTarget && (pinned || mediaVisible)

        function buttonChecked(key) {
            switch (key) {
            case "like": return favoriteIndex >= 0;
            case "pin": return pinned;
            case "crop": return root.cropActive;
            case "audio": return !Plasmoid.configuration.videoMuted;
            default: return false;
            }
        }

        function activeButton(key) {
            switch (key) {
            case "menu": return panel.pages.length > 0 || panel.extraItems.length > 0;
            case "refresh": return !browsing || historyView;
            case "previous":
            case "next": return browsing;
            case "crop": return root.fixedFrame;
            case "pin": return pinAvailable;
            case "audio": return mediaVisible && fileHasAudio && videoPlayer.hasAudio;
            default: return true;
            }
        }

        function buttonEnabled(key) {
            switch (key) {
            case "post":
            case "tags": return mediaVisible;
            case "like": return canLike;
            case "save": return canLike && !downloadTarget;
            case "pin": return pinEnabled;
            case "crop": return !pinned;
            case "refresh": return canChange && !cooldown.running;
            case "previous": return canChange && (historyView ? historyIndex + 1 < history.length : favoritesView ? favoriteIndex > 0 : browseIndex > 0);
            case "next": return canChange && (historyView ? historyIndex > 0 : favoritesView ? favoriteIndex + 1 < favorites.length
                                            : !browseEnd || browseIndex + 1 < browseHistory.length);
            default: return true;
            }
        }

        function runButton(key, fromMenu) {
            if (fromMenu && !Panel.pages.some(page => page.key === key))
                panel.close();
            switch (key) {
            case "post": Qt.openUrlExternally(candidate.url); break;
            case "like": toggleFavorite(); break;
            case "menu":
                panel.showPage(panel.extraItems.length ? -1 : Panel.pages.findIndex(page => page.key === panel.pages[0].key));
                break;
            case "history": panel.showPage(3); break;
            case "tags": panel.showPage(0); break;
            case "favorites": panel.showPage(1); break;
            case "url": panel.showPage(2); break;
            case "save": beginDownload(); break;
            case "next": stepBrowse(1); break;
            case "refresh": historyView ? applySearch() : nextArtwork(); break;
            case "previous": stepBrowse(-1); break;
            case "pin": togglePin(); break;
            case "settings": configureWidget(); break;
            case "audio":
                Plasmoid.configuration.videoMuted = !Plasmoid.configuration.videoMuted;
                Plasmoid.configuration.writeConfig();
                break;
            case "crop":
                Plasmoid.configuration.cropArtwork = !root.cropActive;
                Plasmoid.configuration.writeConfig();
                break;
            }
        }

        function configureWidget() {
            Plasmoid.internalAction("configure").trigger();
        }

        function removeFavorite(post) {
            saveFavorites(favorites.filter(item => !Posts.samePost(item, post)));
        }

        function saveFavorites(updated) {
            Plasmoid.configuration.favoritePosts = JSON.stringify(updated);
            Plasmoid.configuration.writeConfig();
            if (favoritesView && !updated.length)
                favoritesView = false;
        }

        function openSaved(post) {
            if (post.direct) {
                if (!Posts.directUrl(post.file))
                    throw new Error("Invalid URL");
                return {id: post.id, site: "url", direct: true, kind: post.kind, images: [post.file],
                        tags: [], sourceBase: "", url: post.file};
            }
            const source = sourcesForHistory.find(item => item.key === post.site);
            if (!source || !Number.isSafeInteger(post.id) || post.id <= 0 ||
                    !Posts.permittedImage(post.file) || Posts.mediaKind(post.file) !== post.kind)
                throw new Error("Invalid saved artwork");
            return {id: post.id, site: post.site, kind: post.kind, images: [post.file],
                    tags: post.tags || [], categories: post.categories || {}, sourceBase: source.base, url: Posts.postUrl(source, post.id, "")};
        }

        function storeHistory(posts) {
            Plasmoid.configuration.randomHistory = JSON.stringify(posts);
            Plasmoid.configuration.writeConfig();
        }

        onHistoryChanged: {
            if (historyView && !history.length) {
                historyView = false;
                scheduleRotation();
            }
        }

        function rememberRandom(post) {
            const saved = Posts.savedPost(post);
            const recent = history.filter(item => !Posts.samePost(item, saved));
            saved.viewedAt = Date.now();
            storeHistory([saved].concat(recent.slice(0, 9)));
            if (!imageFile.token)
                return;
            worker.run("thumbnail", [imageFile.token], function(result) {
                if (!result || !result.preview)
                    return;
                const current = gallery.history;
                const index = current.findIndex(item => item.viewedAt === saved.viewedAt && Posts.samePost(item, saved));
                if (index >= 0) {
                    const updated = current.slice();
                    updated[index] = Object.assign({}, current[index], { preview: result.preview });
                    gallery.storeHistory(updated);
                }
            });
        }

        function showSaved(post, fromFavorites, fromHistory) {
            if (!canChange || !post)
                return;
            try {
                candidate = openSaved(post);
                settingsRefresh.stop();
                rotation.stop();
                generation++;
                favoritesView = fromFavorites;
                historyView = !!fromHistory;
                wantedMediaSelection = 7;
                loading = true;
                statusText = "Загружаю иллюстрацию…";
                fetchNextImage();
            } catch (error) {
                downloadNotice = "Источник недоступен. Проверь настройки.";
                noticeTimer.restart();
            }
        }

        function nextArtwork() {
            if (candidate && candidate.direct && !favoritesView)
                applySearch();
            else if (browsing)
                stepBrowse(1);
            else
                refresh();
        }

        function setTags(text) {
            if (!postSource || loading || downloadTarget || Posts.parseTags(text, postSource) === null)
                return;
            const config = Plasmoid.configuration;
            if (postSource.key !== site.key) {
                config.sourceId = postSource.key;
                config.ratings = postSource.ratings[0].key;
            }
            config.searchTags = text;
            config.writeConfig();
            settingsRefresh.restart();
        }

        HoverHandler { id: pointerOverGallery }

        readonly property bool shortcutsActive: pointerOverGallery.hovered && !panel.visible && !downloadTarget
        Shortcut {
            sequence: Plasmoid.configuration.nextKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive && gallery.canChange
            onActivated: gallery.nextArtwork()
        }
        Shortcut {
            sequence: Plasmoid.configuration.previousKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive && gallery.canChange && gallery.browsing
            onActivated: gallery.stepBrowse(-1)
        }
        Shortcut {
            sequence: Plasmoid.configuration.likeKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive && gallery.canLike
            onActivated: gallery.toggleFavorite()
        }
        Shortcut {
            sequence: Plasmoid.configuration.tagsKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive
            onActivated: panel.showPage(0)
        }
        Shortcut {
            sequence: Plasmoid.configuration.historyKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive
            onActivated: panel.showPage(3)
        }
        Shortcut {
            sequence: Plasmoid.configuration.favoritesKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive
            onActivated: panel.showPage(1)
        }
        Shortcut {
            sequence: Plasmoid.configuration.urlKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive && gallery.canChange
            onActivated: panel.showPage(2, true)
        }
        Shortcut {
            sequence: Plasmoid.configuration.downloadKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive && gallery.canLike
            onActivated: gallery.beginDownload()
        }
        Shortcut {
            sequence: Plasmoid.configuration.pinKey
            context: Qt.ApplicationShortcut
            enabled: gallery.shortcutsActive && gallery.pinAvailable && gallery.pinEnabled
            onActivated: gallery.togglePin()
        }

        onSearchTagsChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onScoreFilterChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onSiteChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onMediaSelectionChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onPostPeriodChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onBrowseOrderChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onRatingsChanged: {
            if (initialized)
                settingsRefresh.restart();
        }

        onAutoRotateChanged: {
            if (initialized)
                scheduleRotation();
        }

        onRefreshMinutesChanged: {
            if (initialized)
                scheduleRotation();
        }

        function scheduleRotation() {
            rotation.stop();
            if (!panel.visible && !(candidate && candidate.direct) && !pinned && !browsing
                    && autoRotate && !loading && !downloadTarget)
                rotation.start();
        }

        function applySearch() {
            if (pinned) {
                deferredSearch = true;
                return;
            }
            if (downloadTarget) {
                reloadAfterDownload = true;
                return;
            }
            const xhr = request;
            request = null;
            if (xhr)
                xhr.abort();
            deadline.stop();
            retry.stop();
            browseDelay.stop();
            rotation.stop();
            cooldown.stop();
            loading = false;
            lastId = 0;
            refresh();
        }

        function refresh() {
            if (pinned || loading || cooldown.running || downloadTarget)
                return;
            favoritesView = false;
            historyView = false;
            generation++;
            loading = true;
            candidate = null;
            clearImage();
            statusText = "Загружаю иллюстрацию…";
            attempts = 0;
            beforeId = 0;
            choices = [];
            morePages = true;
            rotation.stop();
            wantedTags = Posts.parseTags(searchTags, site);
            wantedScore = scoreFilter;
            wantedMediaSelection = mediaSelection;
            wantedCutoff = site.periodSupported === false ? null : Posts.periodCutoff(postPeriod, Date.now());
            wantedSite = site;
            pendingRatings = ratings.split(",");
            wantedBrowseOrder = browseOrder;
            browseIndex = -1;
            browseEnd = false;
            browseHistory = [];
            browseSeen = new Set();
            browseStreams = pendingRatings.map(rating => ({ rating: rating, page: 1, cursor: 0, items: [], done: false }));
            if (wantedTags === null) {
                finish("Проверь теги в настройках");
                return;
            }
            if (wantedBrowseOrder)
                loadBrowseNext();
            else
                advanceRating();
        }

        function stepBrowse(delta) {
            if (pinned || loading || downloadTarget)
                return;
            if (historyView) {
                showSaved(history[historyIndex - delta], false, true);
                return;
            }
            if (favoritesView) {
                const next = favoriteIndex < 0 ? 0 : favoriteIndex + delta;
                showSaved(favorites[next], true);
                return;
            }
            const index = browseIndex + delta;
            if (index < 0 || (browseEnd && index >= browseHistory.length))
                return;
            loading = true;
            if (index < browseHistory.length)
                showBrowsePost(index);
            else
                loadBrowseNext();
        }

        function showBrowsePost(index) {
            browseIndex = index;
            const post = browseHistory[index];
            candidate = Object.assign({}, post, {images: post.images.slice()});
            statusText = "Загружаю иллюстрацию…";
            fetchNextImage();
        }

        function loadBrowseNext() {
            const stream = browseStreams.find(item => !item.done && !item.items.length);
            if (stream) {
                fetchBrowsePage(stream);
                return;
            }
            const first = Posts.firstBrowseStream(browseStreams, wantedBrowseOrder);
            if (!first) {
                browseEnd = true;
                finish(browseHistory.length ? "Последняя иллюстрация" : "Нет иллюстраций по этому запросу за выбранный период");
                return;
            }
            const post = first.items.shift();
            browseHistory.push(post);
            showBrowsePost(browseHistory.length - 1);
        }

        function fetchBrowsePage(stream) {
            const url = Posts.browseUrl(wantedSite, stream, wantedTags, wantedScore, wantedBrowseOrder, wantedCutoff,
                                        wantedMediaSelection);
            getPosts(url, function(xhr) {
                if (xhr.status !== 200) {
                    gallery.finish(gallery.requestError(xhr.status));
                    return;
                }
                let results;
                try {
                    results = Posts.postList(JSON.parse(xhr.responseText || "[]"));
                    if (!results)
                        throw new Error("Expected a list of posts");
                } catch (error) {
                    gallery.finish("Не удалось прочитать ответ " + gallery.wantedSite.name);
                    return;
                }
                stream.done = results.length < Posts.browsePageSize;
                if (results.length) {
                    stream.cursor = results[results.length - 1].id;
                    stream.page++;
                }
                for (const result of results) {
                    const post = Posts.selectPost(result, gallery.wantedSite, stream.rating, 0,
                                                  gallery.wantedTags, gallery.wantedScore, gallery.wantedCutoff,
                                                  gallery.wantedMediaSelection);
                    if (!post || gallery.browseSeen.has(post.id))
                        continue;
                    gallery.browseSeen.add(post.id);
                    post.sortValue = Posts.browseValue(result, gallery.wantedBrowseOrder);
                    stream.items.push(post);
                }
                browseDelay.restart();
            });
        }

        function finish(message) {
            deadline.stop();
            loading = false;
            statusText = message;
            cooldown.restart();
            scheduleRotation();
        }

        function tryAnother() {
            deadline.stop();
            candidate = null;
            clearImage();
            retry.start();
        }

        property real cropZoom: 1
        property real cropPanX: 0
        property real cropPanY: 0

        function clampPan(value) {
            return Math.max(-1, Math.min(1, value));
        }

        function resetCropTransform() {
            cropZoom = 1;
            cropPanX = 0;
            cropPanY = 0;
        }

        function moveCrop(dx, dy) {
            const overflowX = (mediaContent.width - artwork.width) / 2;
            const overflowY = (mediaContent.height - artwork.height) / 2;
            cropPanX = overflowX > 0 ? clampPan(cropPanX + dx / overflowX) : 0;
            cropPanY = overflowY > 0 ? clampPan(cropPanY + dy / overflowY) : 0;
        }

        function zoomCrop(delta, x, y) {
            const previousWidth = mediaContent.width;
            const previousHeight = mediaContent.height;
            if (previousWidth <= 0 || previousHeight <= 0)
                return;
            const nextZoom = Math.max(1, Math.min(5, cropZoom * Math.pow(1.15, delta / 120)));
            const factor = nextZoom / cropZoom;
            const nextWidth = previousWidth * factor;
            const nextHeight = previousHeight * factor;
            const anchorX = x - artwork.width / 2;
            const anchorY = y - artwork.height / 2;
            const oldX = cropPanX * (previousWidth - artwork.width) / 2;
            const oldY = cropPanY * (previousHeight - artwork.height) / 2;
            const overflowX = (nextWidth - artwork.width) / 2;
            const overflowY = (nextHeight - artwork.height) / 2;

            cropPanX = overflowX > 0 ? clampPan((anchorX - (anchorX - oldX) * factor) / overflowX) : 0;
            cropPanY = overflowY > 0 ? clampPan((anchorY - (anchorY - oldY) * factor) / overflowY) : 0;
            cropZoom = nextZoom;
        }

        function togglePin() {
            const config = Plasmoid.configuration;
            if (pinned) {
                config.lockedPost = "";
                config.writeConfig();
                restoredPin = null;
                if (deferredSearch || !mediaVisible) {
                    deferredSearch = false;
                    applySearch();
                } else {
                    scheduleRotation();
                }
            } else if (mediaVisible && candidate && candidate.displayUrl) {
                config.lockedPost = JSON.stringify(Object.assign(Posts.savedPost(candidate), {
                    zoom: cropZoom, panX: cropPanX, panY: cropPanY
                }));
                config.writeConfig();
                rotation.stop();
            }
        }

        function restorePin() {
            try {
                const pin = JSON.parse(Plasmoid.configuration.lockedPost);
                candidate = openSaved(pin);
                restoredPin = pin;
                deferredSearch = true;
                wantedMediaSelection = 7;
                loading = true;
                statusText = "Загружаю закреплённую иллюстрацию…";
                generation++;
                fetchNextImage();
            } catch (error) {
                finish("Не удалось восстановить закреплённую иллюстрацию");
            }
        }

        function clearImage() {
            const previous = imageFile;
            mediaVisible = false;
            resetCropTransform();
            playbackDeadline.stop();
            imageFile = null;
            if (previous && previous.kind === "video" && typeof clip.clearOutput === "function")
                clip.clearOutput();
            worker.release(previous);
        }

        function beginDownload() {
            if (!artwork.visible || !candidate || !imageFile || downloadTarget)
                return;
            downloadTarget = { id: candidate.id, site: candidate.site, token: imageFile.token };
            downloadNotice = "";
            rotation.stop();
            const folder = Plasmoid.configuration.downloadFolder;
            if (folder === "")
                folderDialog.open();
            else if (!folder.startsWith("/"))
                closeDownload("Укажи полный путь к папке в настройках.");
            else
                saveToFolder(Posts.folderUrl(folder));
        }

        function saveToFolder(folder) {
            const target = downloadTarget;
            if (!target)
                return;
            worker.run("save", [target.token, target.site, target.id, folder], function(result) {
                gallery.closeDownload(result ? "Сохранено: " + result.name
                                             : "Не удалось сохранить файл. Проверь папку и права на запись.");
            });
        }

        function closeDownload(message) {
            downloadTarget = null;
            downloadNotice = message;
            if (message)
                noticeTimer.restart();
            if (reloadAfterDownload) {
                reloadAfterDownload = false;
                applySearch();
            } else {
                scheduleRotation();
            }
        }

        function requestError(status) {
            if (status === 401 || status === 403)
                return "Доступ к " + wantedSite.name + " ограничен. Проверь API-ключ в настройках источников.";
            return "Не удалось загрузить посты с " + wantedSite.name + " (" + status + ")";
        }

        function postRequest(url, source) {
            const xhr = new XMLHttpRequest();
            xhr.open("GET", url);
            xhr.responseType = "text";
            xhr.setRequestHeader("Accept", "application/json");
            xhr.setRequestHeader("User-Agent", "Plasma-Anime-Window/1.20"
                + (source.engine === "e621" && source.login ? " (by " + source.login + " on e621)" : ""));
            if (source.engine !== "gelbooru" && source.engine !== "philomena" && source.base.startsWith("https://")
                    && source.login && source.apiKey)
                xhr.setRequestHeader("Authorization", "Basic " + Qt.btoa(source.login + ":" + source.apiKey));
            return xhr;
        }

        function getPosts(url, onDone) {
            const xhr = postRequest(url, wantedSite);
            request = xhr;
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== XMLHttpRequest.DONE || gallery.request !== xhr)
                    return;
                gallery.request = null;
                deadline.stop();
                onDone(xhr);
            };
            deadline.restart();
            xhr.send();
        }

        function nextCandidate() {
            if (choices.length) {
                const index = Math.floor(Math.random() * choices.length);
                candidate = choices.splice(index, 1)[0];
                candidate.randomPick = true;
                fetchNextImage();
            } else if (morePages && attempts < 3) {
                fetchPost();
            } else {
                advanceRating();
            }
        }

        function advanceRating(errorMessage) {
            if (!pendingRatings.length) {
                finish(errorMessage || (wantedScore ? "Нет иллюстраций для выбранных тегов, рейтингов, оценки и периода"
                                                    : "Нет иллюстраций для выбранных тегов, рейтингов и периода"));
                return;
            }
            const index = Math.floor(Math.random() * pendingRatings.length);
            wantedRating = pendingRatings.splice(index, 1)[0];
            attempts = 0;
            beforeId = 0;
            morePages = true;
            fetchPost();
        }

        function fetchPost() {
            attempts++;
            getPosts(Posts.postsUrl(wantedSite, wantedRating, wantedTags, beforeId, wantedScore, wantedCutoff, attempts,
                                   wantedMediaSelection), function(xhr) {
                if (xhr.status === 404) {
                    gallery.morePages = false;
                    gallery.nextCandidate();
                    return;
                }
                if (xhr.status !== 200) {
                    gallery.advanceRating(gallery.requestError(xhr.status));
                    return;
                }
                let post;
                try {
                    post = JSON.parse(xhr.responseText || "[]");
                } catch (error) {
                    gallery.advanceRating("Не удалось прочитать ответ " + gallery.wantedSite.name);
                    return;
                }
                const list = Posts.postList(post);
                const posts = list || [post];
                if (list && gallery.wantedSite.engine !== "danbooru") {
                    gallery.morePages = gallery.wantedCutoff !== null || list.length > 0;
                } else if (list) {
                    const last = list[list.length - 1];
                    gallery.morePages = list.length === 80 && !!last && Number.isSafeInteger(last.id)
                        && last.id > 0 && last.id !== gallery.beforeId;
                    if (gallery.morePages)
                        gallery.beforeId = last.id;
                }
                gallery.choices = posts.map(item => Posts.selectPost(item, gallery.wantedSite, gallery.wantedRating,
                                                                    gallery.lastId, gallery.wantedTags, gallery.wantedScore,
                                                                    gallery.wantedCutoff, gallery.wantedMediaSelection))
                    .filter(Boolean);
                if (gallery.choices.length)
                    gallery.nextCandidate();
                else
                    gallery.tryAnother();
            });
        }

        function fetchNextImage() {
            const url = candidate.images.shift();
            if (!url) {
                if (pinned)
                    finish("Не удалось загрузить закреплённую иллюстрацию");
                else if (candidate.direct || favoritesView || historyView)
                    finish("Не удалось загрузить файл. Проверь прямую ссылку или вернись к поиску.");
                else if (wantedBrowseOrder)
                    finish("Не удалось загрузить эту иллюстрацию");
                else
                    tryAnother();
                return;
            }
            clearImage();
            const epoch = generation;
            worker.run("prepare", [url, candidate.direct ? "" : candidate.sourceBase || site.base], function(file) {
                if (epoch !== gallery.generation) {
                    worker.release(file);
                } else if (file && (gallery.candidate.direct || file.kind === gallery.candidate.kind)) {
                    gallery.candidate.kind = file.kind;
                    if (!Posts.acceptsMedia(Posts.playbackKind(file), gallery.wantedMediaSelection)) {
                        worker.release(file);
                        gallery.skipMediaOutsideSelection();
                        return;
                    }
                    if (file.kind === "video")
                        playbackDeadline.restart();
                    gallery.candidate.displayUrl = url;
                    gallery.imageFile = file;
                } else {
                    worker.release(file);
                    gallery.fetchNextImage();
                }
            });
        }

        function skipMediaOutsideSelection() {
            if (!wantedBrowseOrder) {
                tryAnother();
                return;
            }
            browseHistory.splice(browseIndex, 1);
            const next = browseIndex;
            browseIndex--;
            if (next < browseHistory.length)
                showBrowsePost(next);
            else
                browseDelay.restart();
        }

        function mediaReady(width, height) {
            if (!candidate || !imageFile || width <= 0 || height <= 0)
                return;
            root.artworkRatio = width / height;
            if (loading) {
                playbackDeadline.stop();
                if (restoredPin) {
                    cropZoom = Math.max(1, Math.min(5, Number(restoredPin.zoom) || 1));
                    cropPanX = clampPan(Number(restoredPin.panX) || 0);
                    cropPanY = clampPan(Number(restoredPin.panY) || 0);
                    restoredPin = null;
                }
                mediaVisible = true;
                lastId = candidate.id;
                if (candidate.randomPick)
                    rememberRandom(candidate);
                finish("");
            }
        }

        Timer {
            id: playbackDeadline
            interval: 8000
            onTriggered: gallery.fetchNextImage()
        }

        ImageWorker { id: worker }

        Dialogs.FolderDialog {
            id: folderDialog

            title: "Куда сохранить иллюстрацию?"
            acceptLabel: "Сохранить сюда"
            currentFolder: StandardPaths.writableLocation(StandardPaths.DownloadLocation)
            onAccepted: gallery.saveToFolder(selectedFolder)
            onRejected: gallery.closeDownload("")
        }

        Timer {
            id: noticeTimer
            interval: 4500
            onTriggered: gallery.downloadNotice = ""
        }

        Component.onCompleted: {
            initialized = true;
            if (pinned)
                restorePin();
            else
                refresh();
        }
        Component.onDestruction: {
            if (request) {
                request.onreadystatechange = function() {};
                request.abort();
            }
        }

        Timer {
            id: rotation
            interval: Math.max(1, Math.min(1440, gallery.refreshMinutes)) * 60000
            onTriggered: gallery.refresh()
        }

        Timer {
            id: cooldown
            interval: 4000
        }

        Timer {
            id: retry
            interval: 1200
            onTriggered: gallery.nextCandidate()
        }

        Timer {
            id: browseDelay
            interval: 270
            onTriggered: gallery.loadBrowseNext()
        }

        Timer {
            id: settingsRefresh
            interval: 250
            onTriggered: gallery.applySearch()
        }

        Timer {
            id: deadline
            interval: 15000
            onTriggered: {
                const xhr = gallery.request;
                gallery.request = null;
                if (xhr)
                    xhr.abort();
                if (gallery.wantedBrowseOrder) {
                    gallery.finish("Загрузка страницы заняла слишком много времени");
                } else {
                    gallery.candidate = null;
                    gallery.clearImage();
                    gallery.advanceRating("Загрузка заняла слишком много времени");
                }
            }
        }

        GalleryMenu {
            id: panel
            controller: gallery
            parent: gallery
            x: Math.round((gallery.width - width) / 2)
            y: Math.max(0, gallery.height - card.mainBarHeight - height)
            onAboutToShow: rotation.stop()
            onClosed: gallery.scheduleRotation()
        }

        Rectangle {
            id: card

            readonly property var appearance: Plasmoid.configuration
            readonly property bool toolbarVisible: !appearance.controlsOnHover || toolbarHover.hovered || panel.visible
            readonly property real toolbarOpacity: toolbarVisible ? appearance.controlsOpacity / 100 : 0
            readonly property real gradientFactor: 1 + appearance.gradientStrength / 100
            readonly property real backgroundAlpha: appearance.backgroundOpacity / 100
            readonly property int inset: Math.max(appearance.imagePadding, appearance.frameWidth)
            readonly property var actions: Panel.toolbar(appearance.toolbarItems, panel.extraItems.length > 0)
                .filter(item => gallery.activeButton(item.key))
            readonly property int columns: Math.max(1, Math.min(actions.length, Math.floor((gallery.width - 17) / 30)))
            readonly property int mainBarHeight: actions.length ? Math.ceil(actions.length / columns) * 34 + 6 : 0
            readonly property int bottomBar: appearance.controlsOnHover ? 0 : mainBarHeight
            readonly property real availableWidth: Math.max(1, gallery.width - 6 - 2 * inset)
            readonly property real availableHeight: Math.max(1, gallery.height - 6 - 2 * inset - bottomBar)
            readonly property real imageWidth: root.cropActive ? availableWidth : Math.min(availableWidth, availableHeight * root.artworkRatio)
            readonly property real imageHeight: root.cropActive ? availableHeight : imageWidth / root.artworkRatio

            anchors.centerIn: parent
            width: root.fixedFrame ? Math.max(1, gallery.width - 6)
                : Math.min(gallery.width - 6, Math.max(206, columns * 30 + 11, imageWidth + 2 * inset))
            height: root.fixedFrame ? Math.max(1, gallery.height - 6) : imageHeight + 2 * inset + bottomBar
            radius: Math.min(appearance.cardRadius, width / 2, height / 2)
            antialiasing: true
            border.width: appearance.frameWidth
            border.color: Qt.alpha(appearance.frameColor, appearance.frameOpacity < 0 ? appearance.frameColor.a : appearance.frameOpacity / 100)
            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: Qt.alpha(Qt.lighter(card.appearance.backgroundColor, card.gradientFactor), card.backgroundAlpha)
                }
                GradientStop {
                    position: 1.0
                    color: Qt.alpha(Qt.darker(card.appearance.backgroundColor, card.gradientFactor), card.backgroundAlpha)
                }
            }

            Item {
                id: artwork

                anchors.horizontalCenter: parent.horizontalCenter
                y: card.inset + (root.fixedFrame ? (card.availableHeight - height) / 2 : 0)
                clip: root.cropActive
                width: card.imageWidth
                height: card.imageHeight
                visible: gallery.mediaVisible
                opacity: card.appearance.artworkOpacity / 100
                readonly property real sourceWidth: gallery.fileKind === "video" ? clip.sourceRect.width
                    : gallery.fileKind === "gif" ? animation.implicitWidth : picture.implicitWidth
                readonly property real sourceHeight: gallery.fileKind === "video" ? clip.sourceRect.height
                    : gallery.fileKind === "gif" ? animation.implicitHeight : picture.implicitHeight
                layer.enabled: GraphicsInfo.api !== GraphicsInfo.Software && visible
                layer.smooth: true
                layer.effect: ShaderEffect {
                    property var source
                    readonly property real pixelRatio: Math.max(1, artwork.Screen.devicePixelRatio)
                    readonly property real pixelWidth: Math.max(1, artwork.width * pixelRatio)
                    readonly property real pixelHeight: Math.max(1, artwork.height * pixelRatio)
                    readonly property size imageExtent: Qt.size(artwork.width, artwork.height)
                    readonly property vector2d texelStep: Qt.vector2d(1 / pixelWidth, 1 / pixelHeight)
                    readonly property real cornerRadius: card.appearance.imageRadius
                    readonly property real edgeFeather: 0.5 / pixelRatio
                    readonly property real strength: 0.62 * Math.min(1, artwork.sourceWidth / pixelWidth,
                                                                       artwork.sourceHeight / pixelHeight)
                    fragmentShader: "CrispArtwork.frag.qsb"
                }
                Accessible.role: Accessible.Graphic
                Accessible.name: "Аниме-иллюстрация"

                Item {
                    id: mediaContent

                    width: root.cropActive ? Math.max(artwork.width, artwork.height * root.artworkRatio) * gallery.cropZoom
                                           : artwork.width
                    height: root.cropActive ? width / root.artworkRatio : artwork.height
                    x: (artwork.width - width) / 2 + (root.cropActive ? gallery.cropPanX * (width - artwork.width) / 2 : 0)
                    y: (artwork.height - height) / 2 + (root.cropActive ? gallery.cropPanY * (height - artwork.height) / 2 : 0)

                    Image {
                        id: picture

                        anchors.fill: parent
                        visible: gallery.fileKind === "image"
                        source: gallery.fileKind === "image" ? gallery.mediaUrl : ""
                        sourceSize: Qt.size(2560, 2560)
                        fillMode: Image.PreserveAspectFit
                        autoTransform: true
                        smooth: true
                        mipmap: true
                        asynchronous: true
                        cache: false
                        onStatusChanged: {
                            if (gallery.fileKind !== "image" || !gallery.loading)
                                return;
                            if (status === Image.Ready)
                                gallery.mediaReady(implicitWidth, implicitHeight);
                            else if (status === Image.Error)
                                gallery.fetchNextImage();
                        }
                    }

                    AnimatedImage {
                        id: animation

                        anchors.fill: parent
                        visible: gallery.fileKind === "gif"
                        source: gallery.fileKind === "gif" ? gallery.mediaUrl : ""
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        cache: false
                        playing: gallery.fileKind === "gif" && gallery.visible
                        onStatusChanged: {
                            if (gallery.fileKind !== "gif" || !gallery.loading)
                                return;
                            if (status === AnimatedImage.Ready)
                                gallery.mediaReady(implicitWidth, implicitHeight);
                            else if (status === AnimatedImage.Error)
                                gallery.fetchNextImage();
                        }
                    }

                    Media.VideoOutput {
                        id: clip

                        anchors.fill: parent
                        visible: gallery.fileKind === "video"
                        fillMode: Media.VideoOutput.PreserveAspectFit
                        Component.onCompleted: {
                            // Qt 6.9 added the option to preserve the final frame.
                            if ("endOfStreamPolicy" in clip)
                                clip["endOfStreamPolicy"] = Media.VideoOutput.KeepLastFrame;
                        }
                        onSourceRectChanged: {
                            if (gallery.fileKind === "video")
                                gallery.mediaReady(sourceRect.width, sourceRect.height);
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.cropActive && gallery.mediaVisible && !gallery.pinned
                    acceptedButtons: Qt.LeftButton
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real lastX: 0
                    property real lastY: 0

                    onPressed: function(mouse) {
                        lastX = mouse.x;
                        lastY = mouse.y;
                    }
                    onPositionChanged: function(mouse) {
                        if (pressed)
                            gallery.moveCrop(mouse.x - lastX, mouse.y - lastY);
                        lastX = mouse.x;
                        lastY = mouse.y;
                    }
                    onWheel: function(wheel) {
                        const amount = wheel.angleDelta.y || wheel.pixelDelta.y * 3;
                        gallery.zoomCrop(amount, wheel.x, wheel.y);
                        wheel.accepted = true;
                    }
                    onDoubleClicked: gallery.resetCropTransform()
                }

                Media.MediaPlayer {
                    id: videoPlayer

                    videoOutput: clip
                    audioOutput: Media.AudioOutput {
                        muted: Plasmoid.configuration.videoMuted
                    }
                    source: gallery.fileKind === "video" ? gallery.mediaUrl : ""
                    onSourceChanged: {
                        if (source.toString() !== "")
                            play();
                        else
                            stop();
                    }
                    loops: !gallery.fileHasAudio || Plasmoid.configuration.videoLoop
                        ? Media.MediaPlayer.Infinite : 1
                    onLoopsChanged: {
                        if (gallery.fileKind === "video" && loops === Media.MediaPlayer.Infinite
                                && mediaStatus === Media.MediaPlayer.EndOfMedia) {
                            position = 0;
                            play();
                        }
                    }
                    onErrorOccurred: {
                        if (gallery.fileKind === "video" && gallery.loading)
                            gallery.fetchNextImage();
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                width: parent.width - 22
                visible: gallery.statusText !== "" && !artwork.visible
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: gallery.statusText
                color: "#f0f5ff"
                font.family: "Roboto"
                font.pixelSize: 14
            }

            Item {
                id: toolbarArea

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.min(card.height, card.mainBarHeight)

                HoverHandler {
                    id: toolbarHover
                }

                Rectangle {
                    id: overlayBackdrop

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 3
                    height: Math.min(Math.max(0, card.height - 6), card.mainBarHeight)
                    radius: Math.min(12, card.radius)
                    visible: card.appearance.controlsOnHover && opacity > 0
                    opacity: card.toolbarOpacity
                    color: "#cf111b2c"
                    border.width: 1
                    border.color: "#426f9fc5"
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 7
                    anchors.topMargin: 2
                    anchors.bottomMargin: 4
                    columns: card.columns
                    rowSpacing: 0
                    columnSpacing: 2
                    opacity: card.toolbarOpacity
                    enabled: card.toolbarVisible
                    Behavior on opacity { NumberAnimation { duration: 150 } }

                    Repeater {
                        model: card.actions
                        delegate: GalleryAction {
                            controller: gallery
                            overlayMode: card.appearance.controlsOnHover
                        }
                    }
                }
            }
        }
    }
}
