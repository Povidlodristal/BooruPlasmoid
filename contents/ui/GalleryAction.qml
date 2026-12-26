import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

ToolbarButton {
    required property var controller
    property bool inMenu: false
    required property var modelData
    readonly property string actionKey: modelData.key
    readonly property bool active: controller.buttonChecked(actionKey)
    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: inMenu ? 160 : 30
    Layout.preferredHeight: 32
    Layout.maximumHeight: 34
    display: inMenu ? QQC2.AbstractButton.TextBesideIcon : QQC2.AbstractButton.IconOnly
    enabled: controller.buttonEnabled(actionKey)
    checked: active
    icon.width: 18
    icon.height: 18
    text: {
        switch (actionKey) {
        case "like": return active ? "Убрать из избранного" : "В избранное";
        case "pin": return active ? "Разблокировать иллюстрацию" : "Зафиксировать иллюстрацию";
        case "crop": return active ? "Показывать картинку целиком" : "Кадрировать картинку";
        case "audio": return active ? "Выключить звук" : "Включить звук";
        case "tags": return "Теги иллюстрации и поиск";
        case "refresh": return controller.historyView ? "Вернуться к поиску" : modelData.title;
        case "save": return controller.downloadNotice || modelData.title;
        case "next": return controller.statusText || modelData.title;
        default: return modelData.title;
        }
    }
    icon.name: {
        if (active && actionKey === "like") return "favorite-favorited";
        if (active && actionKey === "audio") return "audio-volume-high";
        if (active && actionKey === "pin") return "object-locked";
        return modelData.icon;
    }
    icon.color: actionKey === "like" && active ? "#ff6387" : palette.buttonText
    onClicked: controller.runButton(actionKey, inMenu)
    QQC2.ToolTip.visible: hovered || (actionKey === "save" && controller.downloadNotice !== "")
    QQC2.ToolTip.text: text
}
