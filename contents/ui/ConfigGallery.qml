import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import QtCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "Posts.js" as Posts

Kirigami.ScrollablePage {
    id: form

    property string cfg_downloadFolder: ""
    property string cfg_sourceId: ""
    property string cfg_ratings: ""
    property string cfg_searchTags: "1girl"
    property int cfg_scoreMode: 0
    property int cfg_scoreValue: 500
    property int cfg_browseMode: 0
    property string cfg_browseOrder: ""
    readonly property var orders: Posts.browseOrders(site.engine)
    readonly property var order: Posts.selectedOrder(orders, cfg_browseOrder, cfg_browseMode)
    property int cfg_postPeriod: 0
    property int cfg_mediaSelection: 0
    property bool cfg_videoLoop: true
    readonly property int selectedMedia: Posts.savedMediaSelection(cfg_mediaSelection, Plasmoid.configuration.mediaFormat,
                                                                    Plasmoid.configuration.mediaMode,
                                                                    Plasmoid.configuration.videosEnabled)
    property bool cfg_autoRotate: true
    property int cfg_refreshMinutes: 30
    readonly property var availableSites: Posts.sourceList(Plasmoid.configuration.sourceRecords, false)
    readonly property var site: Posts.selectedSource(Plasmoid.configuration.sourceRecords, cfg_sourceId,
                                                     Plasmoid.configuration.sourceSite)
    readonly property var selected: Posts.checkedRatings(site, cfg_ratings, Plasmoid.configuration.rating)

    function saveConfig() {
        cfg_browseOrder = order.key;
        cfg_browseMode = cfg_browseMode > 0 ? 1 : 0;
        cfg_sourceId = site.key;
        cfg_ratings = selected.join(",");
        cfg_mediaSelection = selectedMedia;
    }

    function selectDownloadFolder(url) {
        const path = url.toString();
        if (path.startsWith("file:///"))
            cfg_downloadFolder = decodeURIComponent(path.slice("file://".length));
    }

    Dialogs.FolderDialog {
        id: destination
        title: "Выбери папку для быстрого сохранения"
        acceptLabel: "Выбрать"
        onAccepted: form.selectDownloadFolder(selectedFolder)
    }

    Kirigami.FormLayout {
        QQC2.ComboBox {
            wheelEnabled: false
            Kirigami.FormData.label: "Сайт"
            model: form.availableSites
            textRole: "name"
            valueRole: "key"
            currentIndex: form.availableSites.findIndex(item => item.key === form.site.key)
            onActivated: {
                form.cfg_sourceId = currentValue;
                if (form.site.periodSupported === false)
                    form.cfg_postPeriod = 0;
                form.cfg_ratings = form.site.ratings[0].key;
                if (form.site.engine !== "danbooru" && form.cfg_searchTags.trim().toLowerCase() === "1girl")
                    form.cfg_searchTags = "";
            }
        }

        Flow {
            Kirigami.FormData.label: "Рейтинги"
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: form.site.ratings
                QQC2.CheckBox {
                    required property var modelData
                    text: modelData.label
                    checked: form.selected.includes(modelData.key)
                    enabled: !checked || form.selected.length > 1
                    onToggled: {
                        const key = modelData.key;
                        const next = form.selected.filter(rating => rating !== key);
                        if (checked)
                            next.push(key);
                        if (next.length)
                            form.cfg_ratings = next.join(",");
                    }
                }
            }
        }

        QQC2.TextField {
            id: tags
            text: form.cfg_searchTags
            onTextEdited: form.cfg_searchTags = text

            Kirigami.FormData.label: "Теги сайта"
            Layout.fillWidth: true
            placeholderText: form.site.engine === "philomena" ? "twilight sparkle, -comic" : "hatsune_miku -comic"
            maximumLength: 512
            selectByMouse: true
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: Posts.parseTags(tags.text, form.site) === null
                ? "Введи обычные теги сайта. Рейтинг и оценка настраиваются отдельно."
                : form.site.engine === "philomena" ? "Разделяй теги запятыми. Внутри тега можно использовать пробелы. Минус исключает тег."
                : "Разделяй теги пробелами или запятыми. Минус исключает тег. Пустое поле ищет по всему сайту."
        }

        QQC2.ComboBox {
            wheelEnabled: false
            id: scoreMode
            currentIndex: form.cfg_scoreMode
            onActivated: form.cfg_scoreMode = currentIndex

            Kirigami.FormData.label: "Оценка (score)"
            model: ["Любая", "Больше порога", "Меньше порога"]
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: scoreValue
            value: form.cfg_scoreValue
            onValueModified: form.cfg_scoreValue = value

            Kirigami.FormData.label: "Порог"
            from: -2147483648
            to: 2147483647
            editable: true
            enabled: scoreMode.currentIndex > 0
        }

        QQC2.ComboBox {
            wheelEnabled: false
            Kirigami.FormData.label: "Режим"
            model: ["Случайные картинки", "Листание"]
            currentIndex: form.cfg_browseMode > 0 ? 1 : 0
            onActivated: function(index) {
                form.cfg_browseOrder = form.order.key;
                form.cfg_browseMode = index;
            }
        }

        QQC2.ComboBox {
            wheelEnabled: false
            visible: form.cfg_browseMode > 0
            Kirigami.FormData.label: "Сортировка"
            model: form.orders
            textRole: "label"
            currentIndex: form.orders.indexOf(form.order)
            onActivated: function(index) { form.cfg_browseOrder = form.orders[index].key; }
        }

        QQC2.ComboBox {
            wheelEnabled: false
            Kirigami.FormData.label: "Период публикации"
            model: ["За всё время", "За последние сутки", "За последнюю неделю",
                    "За последний месяц", "За последний год"]
            currentIndex: form.cfg_postPeriod
            enabled: form.site.periodSupported !== false
            onActivated: function(index) { form.cfg_postPeriod = index; }
        }

        Flow {
            Kirigami.FormData.label: "Форматы"
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: Posts.mediaTypes
                QQC2.CheckBox {
                    required property var modelData
                    text: modelData.label
                    checked: (form.selectedMedia & modelData.bit) !== 0
                    enabled: !checked || form.selectedMedia !== modelData.bit
                    onToggled: {
                        const next = checked ? form.selectedMedia | modelData.bit
                                             : form.selectedMedia & ~modelData.bit;
                        if (next)
                            form.cfg_mediaSelection = next;
                    }
                }
            }
        }

        QQC2.CheckBox {
            text: "Повторять видео"
            checked: form.cfg_videoLoop
            enabled: Posts.acceptsMedia("video", form.selectedMedia)
            onToggled: form.cfg_videoLoop = checked
        }

        RowLayout {
            Kirigami.FormData.label: "Папка сохранения"
            Layout.fillWidth: true
            QQC2.TextField {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: form.cfg_downloadFolder
                placeholderText: "Спрашивать каждый раз"
                selectByMouse: true
                onTextEdited: form.cfg_downloadFolder = text
            }
            QQC2.Button {
                icon.name: "folder-open"
                text: "Выбрать…"
                onClicked: {
                    destination.currentFolder = form.cfg_downloadFolder.startsWith("/")
                        ? Posts.folderUrl(form.cfg_downloadFolder)
                        : StandardPaths.writableLocation(StandardPaths.DownloadLocation);
                    destination.open();
                }
            }
            QQC2.ToolButton {
                text: "Спрашивать каждый раз"
                icon.name: "edit-clear"
                display: QQC2.AbstractButton.IconOnly
                enabled: form.cfg_downloadFolder.length > 0
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: text
                onClicked: form.cfg_downloadFolder = ""
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: !form.cfg_downloadFolder ? "Выбери папку, чтобы сохранять одним нажатием."
                  : !form.cfg_downloadFolder.startsWith("/") ? "Укажи полный путь от / или выбери папку кнопкой."
                  : "Кнопка «Скачать» и горячая клавиша сохраняют файл сразу. Очисти поле, чтобы выбирать папку каждый раз."
        }

        QQC2.CheckBox {
            id: automatic
            checked: form.cfg_autoRotate
            onToggled: form.cfg_autoRotate = checked

            text: "Менять картинку автоматически"
            enabled: form.cfg_browseMode === 0
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: minutes
            value: form.cfg_refreshMinutes
            onValueModified: form.cfg_refreshMinutes = value

            Kirigami.FormData.label: "Интервал, мин"
            from: 1
            to: 1440
            editable: true
            enabled: automatic.enabled && automatic.checked
        }
    }
}
