import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import "Posts.js" as Posts
import "Panel.js" as Panel
import org.kde.plasma.plasmoid

QQC2.Popup {
    id: panel

    required property var controller
    readonly property var post: controller.mediaVisible ? controller.candidate : null
    readonly property var source: controller.postSource || null
    readonly property var tags: post && Array.isArray(post.tags) ? post.tags : []
    readonly property var pages: Panel.order(Plasmoid.configuration.toolbarTabs, Panel.pages)
    readonly property var extraItems: Panel.order(Plasmoid.configuration.toolbarOverflow, Panel.overflowOptions)
    readonly property var menuActions: extraItems.filter(item => controller.activeButton(item.key))
    readonly property bool compact: tabs.currentIndex < 0
    readonly property var visibleTags: Posts.groupedTags(tags, post && post.categories || {}, filter.text)
    property var tagRequest: null
    readonly property string noTagsText: {
        if (tagRequest)
            return "Загружаю теги…";
        if (!post)
            return "Открой иллюстрацию, чтобы увидеть её теги.";
        if (post.direct)
            return "У прямой ссылки нет данных о тегах. Открой иллюстрацию из поиска по booru.";
        return "Источник не передал теги этой иллюстрации.";
    }
    readonly property var selected: Posts.parseTags(query.text, source)
    readonly property bool canSearch: !!source && !controller.loading && !controller.downloadTarget && selected !== null
    readonly property bool floating: "popupType" in panel
    width: floating ? 378 : Math.min(378, parent.width)
    readonly property int preferredHeight: compact ? Math.ceil(contentItem.implicitHeight) + padding * 2 : 492
    height: floating ? preferredHeight : Math.min(preferredHeight, parent.height)
    padding: 10
    focus: true
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
    Component.onCompleted: {
        if (floating)
            panel.popupType = QQC2.Popup.Window;
    }

    // Older pinned posts and favorites may predate the saved tag list.
    function loadMissingTags() {
        if (!post || !source || tagRequest || tabs.currentIndex !== 0)
            return;
        if (tags.length && (source.engine !== "danbooru" || Object.keys(post.categories || {}).length))
            return;
        const current = post;
        const site = source;
        const terms = ["id:" + current.id];
        const url = site.engine === "philomena" ? Posts.philomenaUrl(site, terms, 1, 1, "created_at")
            : Posts.apiUrl(site, terms, 1, 1, "", false);
        const xhr = controller.postRequest(url, site);
        tagRequest = xhr;
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || panel.tagRequest !== xhr)
                return;
            panel.tagRequest = null;
            tagTimeout.stop();
            if (xhr.status !== 200 || panel.post !== current)
                return;
            try {
                const data = JSON.parse(xhr.responseText);
                const result = (Posts.postList(data) || [data]).find(item => Number(item.id) === current.id);
                const tags = Posts.postTags(Posts.normalizePost(result, site), site);
                if (tags.length)
                    panel.controller.candidate = Object.assign({}, current, { tags: tags, categories: Posts.postCategories(result, site) });
            } catch (error) {
                return;
            }
        };
        tagTimeout.start();
        xhr.send();
    }

    function cancelTagRequest() {
        const xhr = tagRequest;
        tagRequest = null;
        tagTimeout.stop();
        if (xhr)
            xhr.abort();
    }

    Timer {
        id: tagTimeout
        interval: 10000
        onTriggered: panel.cancelTagRequest()
    }

    onClosed: cancelTagRequest()
    onOpened: loadMissingTags()

    function showPage(page, pasteUrl) {
        tabs.currentIndex = page;
        filter.clear();
        tagList.positionViewAtBeginning();
        query.text = !post || (!post.direct && source && source.key === controller.site.key) ? controller.searchTags : "";
        link.clear();
        if (!visible)
            open();
        if (page < 0)
            contentItem.forceActiveFocus();
        else if (page === 2) {
            link.forceActiveFocus();
            if (pasteUrl)
                link.paste();
        } else {
            filter.forceActiveFocus();
        }
    }

    function openLink() {
        const value = link.text.trim();
        if (!controller.canChange || !Posts.directUrl(value))
            return;
        close();
        controller.showSaved({site: "url", id: Date.now(), direct: true, file: value}, false);
    }

    contentItem: ColumnLayout {
        spacing: 5
        RowLayout {
            id: tabs
            property int currentIndex: 0
            Layout.fillWidth: true
            visible: panel.pages.length > 1 || (panel.pages.length === 1
                      && (panel.compact || panel.pages[0].key !== Panel.pages[currentIndex].key))
            onCurrentIndexChanged: {
                filter.clear();
                if (panel.visible)
                    panel.loadMissingTags();
            }
            Repeater {
                model: panel.pages
                QQC2.Button {
                    required property var modelData
                    readonly property int pageIndex: Panel.pages.findIndex(page => page.key === modelData.key)
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    highlighted: tabs.currentIndex === pageIndex
                    text: modelData.key === "history" ? "История"
                        : modelData.key === "favorites" ? "Избранное · " + panel.controller.favorites.length
                        : modelData.key === "url" ? "URL" : "Теги · " + panel.tags.length
                    onClicked: panel.showPage(pageIndex)
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            visible: panel.controller.pinned && !panel.compact
            wrapMode: Text.WordWrap
            text: tabs.currentIndex === 0 ? "Поиск обновится после разблокировки картинки."
                                          : "Разблокируй иллюстрацию, чтобы сменить её."
        }
        QQC2.TextField {
            id: filter
            Layout.fillWidth: true
            visible: tabs.currentIndex === 1 || (tabs.currentIndex === 0 && panel.tags.length > 0)
            placeholderText: tabs.currentIndex === 0 ? "Найти тег на картинке" : "Источник, номер или тег"
        }
        GridLayout {
            id: extraGrid
            visible: panel.compact
            Layout.fillWidth: true
            columns: panel.width < 300 ? 1 : 2
            columnSpacing: 4
            rowSpacing: 3
            Repeater {
                model: panel.menuActions
                delegate: GalleryAction {
                    controller: panel.controller
                    inMenu: true
                    Layout.columnSpan: extraGrid.columns === 2 && panel.menuActions.length === 1 ? 2 : 1
                }
            }
            QQC2.Label {
                visible: !panel.menuActions.length
                Layout.columnSpan: extraGrid.columns
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "Сейчас нет доступных действий"
            }
        }
        StackLayout {
            visible: !panel.compact
            Layout.fillHeight: true
            Layout.fillWidth: true
            currentIndex: tabs.currentIndex

            ColumnLayout {
                QQC2.Label {
                    visible: !!panel.source
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: panel.source ? "В поиске · " + panel.source.name : ""
                    textFormat: Text.PlainText
                }
                RowLayout {
                    visible: !!panel.source
                    Layout.fillWidth: true
                    QQC2.TextField {
                        id: query
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        placeholderText: "Выбери теги ниже"
                        selectByMouse: true
                        onAccepted: if (panel.canSearch) apply.click()
                    }
                    QQC2.ToolButton {
                        text: "Очистить поиск"
                        icon.name: "edit-clear"
                        display: QQC2.AbstractButton.IconOnly
                        enabled: query.text.length > 0
                        onClicked: query.clear()
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.text: text
                    }
                }
                ListView {
                    id: activeTags
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    visible: !!panel.source && count > 0
                    orientation: ListView.Horizontal
                    clip: true
                    spacing: 4
                    model: panel.selected || []
                    QQC2.ScrollBar.horizontal: QQC2.ScrollBar {}
                    delegate: QQC2.Button {
                        required property string modelData
                        height: 29
                        text: modelData
                        icon.name: "window-close"
                        icon.width: 14
                        icon.height: 14
                        onClicked: query.text = Posts.removeSearchTag(query.text, modelData, panel.source)
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.text: "Убрать из поиска · " + modelData
                    }
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    visible: panel.tags.length > 0
                    text: "Теги · " + tagList.count + " из " + panel.tags.length + "     − исключить из поиска"
                    font.bold: true
                }
                ListView {
                    id: tagList
                    Layout.minimumHeight: 84
                    Layout.preferredHeight: 204
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: panel.visibleTags
                    QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                    delegate: Column {
                        id: tagRow
                        required property var modelData
                        required property int index
                        readonly property string tag: modelData.tag.toLowerCase()
                        readonly property bool included: !!panel.selected && panel.selected.includes(tag)
                        readonly property bool excluded: !!panel.selected && panel.selected.includes("-" + tag)
                        readonly property color tint: panel.palette.window.hslLightness < 0.5 ? modelData.darkColor : modelData.lightColor
                        width: ListView.view.width - 12

                        QQC2.Label {
                            visible: tagRow.index === 0 || panel.visibleTags[tagRow.index - 1].category !== tagRow.modelData.category
                            text: tagRow.modelData.category
                            font.bold: true
                            topPadding: 8
                            bottomPadding: 3
                        }
                        RowLayout {
                            width: parent.width
                            spacing: 2
                            QQC2.CheckDelegate {
                                id: tagOption
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                readonly property var nextQuery: panel.source
                                    ? Posts.tagSelection(query.text, tagRow.tag, panel.source) : null
                                text: tagRow.modelData.tag
                                enabled: nextQuery !== null
                                checked: tagRow.included
                                highlighted: checked
                                onClicked: query.text = nextQuery
                                QQC2.ToolTip.visible: hovered
                                QQC2.ToolTip.text: (checked ? "Убрать из поиска · " : "Добавить в поиск · ") + text
                                contentItem: QQC2.Label {
                                    text: tagOption.text.replace(/_/g, " ")
                                    color: tagRow.tint
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    rightPadding: 32
                                    font.strikeout: tagRow.excluded
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                            QQC2.ToolButton {
                                id: excludeTag
                                text: tagRow.excluded ? "Убрать исключение" : "Исключить из поиска"
                                icon.name: tagRow.excluded ? "edit-undo" : "list-remove"
                                display: QQC2.AbstractButton.IconOnly
                                enabled: tagOption.enabled
                                highlighted: tagRow.excluded
                                onClicked: query.text = Posts.tagSelection(query.text, tagRow.tag, panel.source, true)
                                QQC2.ToolTip.visible: hovered
                                QQC2.ToolTip.text: text
                            }
                        }
                    }
                    QQC2.Label {
                        anchors.centerIn: parent
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        visible: !tagList.count
                        text: panel.tags.length ? "Совпадений нет" : panel.noTagsText
                    }
                }
                QQC2.Button {
                    id: apply
                    Layout.fillWidth: true
                    text: !panel.selected ? "Проверь теги" : panel.controller.pinned ? "Сохранить поиск"
                          : panel.selected.length ? "Искать по выбранным тегам" : "Искать без тегов"
                    icon.name: "search"
                    visible: !!panel.source
                    enabled: panel.canSearch
                    onClicked: {
                        panel.controller.setTags(query.text);
                        panel.close();
                    }
                }
            }

            ListView {
                id: liked
                clip: true
                model: panel.controller.favorites.filter(item =>
                    (item.site + " " + item.id + " " + (item.tags || []).join(" ") + (item.direct ? item.file : ""))
                    .toLowerCase().includes(filter.text.toLowerCase().trim()))
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
                delegate: RowLayout {
                    required property var modelData
                    width: liked.width - 10
                    QQC2.ItemDelegate {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        enabled: panel.controller.canChange
                        highlighted: !!panel.post && Posts.samePost(modelData, Posts.savedPost(panel.post))
                        text: modelData.direct ? modelData.file.split("?")[0]
                            : modelData.site + "  #" + modelData.id + "  " + (modelData.tags || []).slice(0, 3).join(", ")
                        contentItem: QQC2.Label {
                            text: parent.text
                            elide: Text.ElideMiddle
                            textFormat: Text.PlainText
                        }
                        onClicked: {
                            panel.close();
                            panel.controller.showSaved(modelData, true);
                        }
                    }
                    QQC2.ToolButton {
                        icon.name: "edit-delete"
                        text: "Убрать из избранного"
                        display: QQC2.AbstractButton.IconOnly
                        QQC2.ToolTip.visible: hovered
                        QQC2.ToolTip.text: text
                        onClicked: panel.controller.removeFavorite(modelData)
                    }
                }
                QQC2.Label {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    visible: !liked.count
                    text: panel.controller.favorites.length ? "Совпадений нет" : "Нажми сердечко, чтобы добавить иллюстрацию"
                }
            }

            ColumnLayout {
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Прямая ссылка на изображение, GIF или видео"
                }
                QQC2.TextField {
                    id: link
                    Layout.fillWidth: true
                    placeholderText: "https://example.org/image.png"
                    selectByMouse: true
                    onAccepted: panel.openLink()
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    visible: link.text !== "" && !Posts.directUrl(link.text.trim())
                    text: "Вставь ссылку с http:// или https://"
                    wrapMode: Text.WordWrap
                }
                RowLayout {
                    QQC2.Button {
                        text: "Вставить"
                        icon.name: "edit-paste"
                        onClicked: { link.selectAll(); link.paste(); }
                    }
                    QQC2.Button {
                        Layout.fillWidth: true
                        text: "Открыть"
                        enabled: panel.controller.canChange && Posts.directUrl(link.text.trim())
                        onClicked: panel.openLink()
                    }
                }
                Item { Layout.fillHeight: true }
            }

            HistoryList {
                posts: panel.controller.history
                sources: panel.controller.sourcesForHistory
                currentPost: panel.post
                canOpen: panel.controller.canChange
                onChosen: item => {
                    panel.close();
                    panel.controller.showSaved(item, false, true);
                }
            }
        }
        QQC2.Button {
            visible: panel.controller.historyView || panel.controller.favoritesView || !!(panel.post && panel.post.direct)
            Layout.fillWidth: true
            text: "Вернуться к поиску"
            enabled: panel.controller.canChange
            onClicked: { panel.close(); panel.controller.applySearch(); }
        }
    }
}
