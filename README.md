# BooruPlasmoid

Виджет для KDE Plasma показывающий иллюстрации с Booru сайтов.

**Это vibe coding проект**, созданный с помощью ИИ.

## Возможности

- Изображения, GIF и видео с booru-сайтов, включая Danbooru, Gelbooru, Derpibooru и пользовательские совместимые источники.
- Поиск по тегам, рейтингу, оценке и периоду, случайная смена или последовательное листание.
- Настройка внешнего вида, кадрирование, закрепление и сохранение иллюстраций.

## Установка

Требуется KDE Plasma 6, Qt Quick и Qt Multimedia 6, компонент Plasma 5 Support, Python 3 и `ffprobe` (входит в FFmpeg).

В Arch Linux зависимости можно установить командой:

```sh
sudo pacman -S plasma-workspace plasma5support qt6-multimedia python ffmpeg
```

Скачайте файл `BooruPlasmoid-1.0.plasmoid` из Releases и установите через меню добавления виджетов или командой:

```sh
kpackagetool6 -t Plasma/Applet -i BooruPlasmoid-1.0.plasmoid
```

---

# English

A KDE Plasma widget that displays illustrations from booru sites.

**This is a vibe coding project**, created with the help of AI.

## Features

- Images, GIFs and videos from booru sites, including Danbooru, Gelbooru, Derpibooru and compatible custom sources.
- Search by tags, rating, score and time period, with random rotation or sequential browsing.
- Customizable appearance, cropping, pinning and downloading illustrations.

## Installation

Requires KDE Plasma 6, Qt Quick and Qt Multimedia 6, Plasma 5 Support, Python 3 and `ffprobe` (included in FFmpeg).

On Arch Linux, install the dependencies with:

```sh
sudo pacman -S plasma-workspace plasma5support qt6-multimedia python ffmpeg
```

Download `BooruPlasmoid-1.0.plasmoid` from Releases and install it through the widget explorer or with:

```sh
kpackagetool6 -t Plasma/Applet -i BooruPlasmoid-1.0.plasmoid
```

## License

GNU General Public License v3.0 only. See [LICENSE](LICENSE).
