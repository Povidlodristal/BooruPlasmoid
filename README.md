# BooruPlasmoid

A KDE Plasma widget that displays illustrations from booru sites.

**This is a vibe coding project**. The entire codebase was written by AI based on my prompts.

## Features

- Images, GIFs and videos from booru sites, including Danbooru, Gelbooru, Derpibooru and compatible custom sources.
- Search by tags, rating, score and time period, with random rotation or sequential browsing. Choose the sort order in browsing mode.
- Customizable appearance, cropping, pinning and downloading illustrations.
- Local favorites and a history of the last 10 random posts with thumbnails.
- Color-coded post tags, direct media links, customizable toolbars and keyboard shortcuts.
- One-click saving with `Ctrl+S` or the download button once you choose a folder in the widget settings.

## Installation

Requires KDE Plasma 6, Qt Quick and Qt Multimedia 6, Plasma 5 Support, Python 3 and FFmpeg (`ffmpeg` and `ffprobe`).

Download [BooruPlasmoid-1.2.plasmoid](https://github.com/Povidlodristal/BooruPlasmoid/releases/download/v1.2/BooruPlasmoid-1.2.plasmoid) and install it through the widget explorer or with:

```sh
kpackagetool6 -t Plasma/Applet -i BooruPlasmoid-1.2.plasmoid
```

To upgrade an existing installation, use `-u` instead of `-i`.

---

# Русский

Виджет для KDE Plasma показывающий иллюстрации с Booru сайтов.

**Это vibe coding проект**, созданный с помощью ИИ.

## Возможности

- Изображения, GIF и видео с booru-сайтов, включая Danbooru, Gelbooru, Derpibooru и пользовательские совместимые источники.
- Поиск по тегам, рейтингу, оценке и периоду, случайная смена или листание с выбором сортировки.
- Настройка внешнего вида, кадрирование, закрепление и сохранение иллюстраций.
- Локальное избранное и история последних 10 случайных постов с миниатюрами.
- Цветные категории тегов, прямые ссылки на файлы, настраиваемые панели и горячие клавиши.
- Сохранение в один клик кнопкой «Скачать» или через `Ctrl+S`. Выбери папку в разделе «Иллюстрации» в настройках виджета.

## Установка

Требуется KDE Plasma 6, Qt Quick и Qt Multimedia 6, компонент Plasma 5 Support, Python 3 и FFmpeg (`ffmpeg` и `ffprobe`).

Скачайте [BooruPlasmoid-1.2.plasmoid](https://github.com/Povidlodristal/BooruPlasmoid/releases/download/v1.2/BooruPlasmoid-1.2.plasmoid) и установите через меню добавления виджетов или командой:

```sh
kpackagetool6 -t Plasma/Applet -i BooruPlasmoid-1.2.plasmoid
```

Для обновления установленного виджета замените `-i` на `-u`.

## License

GNU General Public License v3.0 only. See [LICENSE](LICENSE).
