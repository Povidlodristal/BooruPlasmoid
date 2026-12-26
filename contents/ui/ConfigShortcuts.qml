import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kquickcontrols as KQuickControls

Kirigami.ScrollablePage {
    id: page
    property string cfg_nextKey: "Right"
    property string cfg_previousKey: "Left"
    property string cfg_likeKey: "F"
    property string cfg_tagsKey: "T"
    property string cfg_historyKey: "Ctrl+H"
    property string cfg_favoritesKey: "Ctrl+F"
    property string cfg_urlKey: "Ctrl+V"
    property string cfg_downloadKey: "Ctrl+S"
    property string cfg_pinKey: "P"

    readonly property var actions: [
        ["nextKey", "Следующая / случайная"],
        ["previousKey", "Предыдущая"],
        ["likeKey", "Поставить / снять лайк"],
        ["historyKey", "История случайных постов"],
        ["favoritesKey", "Избранное"],
        ["tagsKey", "Теги"],
        ["urlKey", "Вставить URL"],
        ["downloadKey", "Скачать"],
        ["pinKey", "Зафиксировать / разблокировать"]
    ]

    Kirigami.FormLayout {
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Сочетания работают при наведении на виджет. Очисти поле, чтобы отключить действие."
        }
        Repeater {
            model: page.actions
            KQuickControls.KeySequenceItem {
                required property var modelData
                Kirigami.FormData.label: modelData[1]
                keySequence: page["cfg_" + modelData[0]]
                modifierlessAllowed: true
                multiKeyShortcutsAllowed: false
                checkForConflictsAgainst: 0
                onKeySequenceModified: {
                    const value = keySequence.toString();
                    for (const action of page.actions) {
                        if (value && action[0] !== modelData[0] && page["cfg_" + action[0]] === value)
                            page["cfg_" + action[0]] = "";
                    }
                    page["cfg_" + modelData[0]] = value;
                }
            }
        }
    }
}
