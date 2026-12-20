import QtQuick
import org.kde.plasma.components as PlasmaComponents

PlasmaComponents.ToolButton {
    id: control

    property bool overlayMode: false

    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        z: -0.5
        radius: 5
        color: "#508ccaff"
        border.width: 1
        border.color: "#90a9e3ff"
        opacity: control.overlayMode && control.enabled && control.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 100 } }
    }
}
