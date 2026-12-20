import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page
    property alias cfg_gradientStrength: gradientStrength.value
    property int cfg_frameOpacity: -1
    property alias cfg_artworkOpacity: artworkOpacity.value
    property alias cfg_controlsOpacity: controlsOpacity.value
    property alias cfg_controlsOnHover: hoverControls.checked
    property alias cfg_fixedFrame: fixedFrameToggle.checked
    property alias cfg_backgroundColor: backgroundPicker.value
    property alias cfg_backgroundOpacity: opacityControl.value
    property alias cfg_frameColor: frame.value
    property alias cfg_frameWidth: line.value
    property alias cfg_cardRadius: corners.value
    property alias cfg_imageRadius: imageCorners.value
    property alias cfg_imagePadding: paddingControl.value

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: fixedFrameToggle
            text: "Фиксированный размер карточки"
        }

        ColorButton {
            id: backgroundPicker
            Kirigami.FormData.label: "Цвет фона"
            enabled: opacityControl.value > 0
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: opacityControl
            Kirigami.FormData.label: "Непрозрачность фона, %"
            from: 0
            to: 100
            editable: true
        }

        QQC2.SpinBox {
            id: gradientStrength
            wheelEnabled: false
            Kirigami.FormData.label: "Выраженность градиента, %"
            from: 0
            to: 50
            editable: true
            enabled: opacityControl.value > 0
        }

        ColorButton {
            id: frame
            Kirigami.FormData.label: "Цвет рамки"
            enabled: line.value > 0
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: line
            Kirigami.FormData.label: "Толщина рамки, пкс"
            from: 0
            to: 6
            editable: true
        }

        QQC2.SpinBox {
            Kirigami.FormData.label: "Непрозрачность рамки, %"
            wheelEnabled: false
            from: 0
            to: 100
            editable: true
            enabled: line.value > 0
            value: page.cfg_frameOpacity < 0 ? Math.round(frame.value.a * 100) : page.cfg_frameOpacity
            onValueModified: page.cfg_frameOpacity = value
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: corners
            Kirigami.FormData.label: "Закругление карточки, пкс"
            from: 0
            to: 48
            editable: true
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: imageCorners
            Kirigami.FormData.label: "Закругление картинки, пкс"
            from: 0
            to: 48
            editable: true
        }

        QQC2.SpinBox {
            wheelEnabled: false
            id: paddingControl
            Kirigami.FormData.label: "Отступ вокруг картинки, пкс"
            from: 0
            to: 24
            editable: true
        }
        QQC2.SpinBox {
            id: artworkOpacity
            wheelEnabled: false
            Kirigami.FormData.label: "Непрозрачность изображения, %"
            from: 10
            to: 100
            editable: true
        }

        QQC2.SpinBox {
            id: controlsOpacity
            wheelEnabled: false
            Kirigami.FormData.label: "Непрозрачность кнопок, %"
            from: 20
            to: 100
            editable: true
        }

        QQC2.CheckBox {
            id: hoverControls
            text: "Показывать кнопки при наведении"
        }
    }
}
