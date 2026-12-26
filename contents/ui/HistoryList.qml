import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import "Posts.js" as Posts

ColumnLayout {
    id: historyList

    required property var posts
    required property var sources
    property var currentPost: null
    required property bool canOpen
    signal chosen(var post)

    property bool confirming: false
    onVisibleChanged: if (!visible) confirming = false
    onPostsChanged: if (!posts.length) confirming = false

    RowLayout {
        Layout.fillWidth: true
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: historyList.confirming ? "Очистить историю?" : "Случайные посты · " + historyList.posts.length + " / 10"
            font.bold: true
        }
        QQC2.Button {
            visible: historyList.confirming
            text: "Отмена"
            onClicked: historyList.confirming = false
        }
        QQC2.Button {
            text: historyList.confirming ? "Удалить все" : "Очистить"
            icon.name: historyList.confirming ? "edit-delete" : "edit-clear-history"
            enabled: historyList.posts.length > 0
            onClicked: {
                if (!historyList.confirming) {
                    historyList.confirming = true;
                    return;
                }
                Plasmoid.configuration.randomHistory = "[]";
                Plasmoid.configuration.writeConfig();
            }
        }
    }

    ListView {
        id: recent
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredHeight: 268
        clip: true
        model: historyList.posts
        QQC2.ScrollBar.vertical: QQC2.ScrollBar {}
        delegate: QQC2.ItemDelegate {
            id: entry
            required property var modelData
            width: recent.width - 12
            height: 74
            enabled: historyList.canOpen
            highlighted: !!historyList.currentPost && Posts.samePost(modelData, Posts.savedPost(historyList.currentPost))
            readonly property var site: historyList.sources.find(item => item.key === modelData.site)
            readonly property string title: (site ? site.name : modelData.site) + "  #" + modelData.id
            Accessible.name: title
            contentItem: RowLayout {
                spacing: 10
                Image {
                    Layout.preferredWidth: 62
                    Layout.preferredHeight: 62
                    Layout.maximumWidth: 62
                    Layout.maximumHeight: 62
                    fillMode: Image.PreserveAspectFit
                    source: (entry.modelData.preview || "").startsWith("data:image/jpeg;base64,")
                            ? entry.modelData.preview : ""
                    QQC2.Label {
                        anchors.centerIn: parent
                        visible: parent.status !== Image.Ready
                        text: entry.modelData.kind.toUpperCase()
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: entry.title
                        font.bold: true
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: (entry.modelData.tags || []).slice(0, 4).join(", ")
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        opacity: 0.8
                    }
                    QQC2.Label {
                        visible: !!entry.modelData.viewedAt
                        text: Qt.formatDateTime(new Date(entry.modelData.viewedAt), "dd.MM  hh:mm")
                        font.pixelSize: 11
                        opacity: 0.7
                    }
                }
            }
            onClicked: historyList.chosen(modelData)
        }
        QQC2.Label {
            anchors.centerIn: parent
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: !recent.count
            text: "Здесь появятся последние 10 иллюстраций из случайного поиска."
        }
    }
}
