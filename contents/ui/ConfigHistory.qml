import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "Posts.js" as Posts

Kirigami.Page {
    id: page
    readonly property var history: Posts.recentPosts(Plasmoid.configuration.randomHistory)
    readonly property var sites: Posts.sourceList(Plasmoid.configuration.sourceRecords, false)
    readonly property bool pinned: Plasmoid.configuration.lockedPost !== ""

    ColumnLayout {
        anchors.fill: parent
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: page.pinned ? "Разблокируй иллюстрацию в виджете, чтобы открыть другую из истории."
                              : "Нажми на запись, чтобы снова показать иллюстрацию в виджете."
        }
        HistoryList {
            Layout.fillWidth: true
            Layout.fillHeight: true
            posts: page.history
            sources: page.sites
            canOpen: !page.pinned
            onChosen: post => Plasmoid.configuration.historyRequest = post.site + ":" + post.id
        }
    }
}
