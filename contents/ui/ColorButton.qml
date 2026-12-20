import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts

RowLayout {
    id: control

    property color value: "white"
    spacing: 8

    Rectangle {
        Layout.preferredWidth: 18
        Layout.preferredHeight: 18
        radius: 4
        color: control.value
        border.color: button.palette.mid
    }

    QQC2.Button {
        id: button

        text: String(Qt.alpha(control.value, 1)).toUpperCase()
        Accessible.name: "Выбрать цвет " + text
        onClicked: {
            picker.selectedColor = control.value;
            picker.open();
        }
    }

    Dialogs.ColorDialog {
        id: picker

        title: "Выбрать цвет"
        onAccepted: control.value = selectedColor
    }
}
