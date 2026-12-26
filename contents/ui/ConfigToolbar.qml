import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "Panel.js" as Panel

Kirigami.ScrollablePage {
    id: page
    property string cfg_toolbarItems: Panel.defaultButtons
    property string cfg_toolbarOverflow: Panel.defaultOverflow
    property string cfg_toolbarTabs: Panel.defaultPages

    component Choices: ColumnLayout {
        id: list
        required property var options
        required property string selection
        property bool movable: false
        property bool secondary: false
        signal edited(string value)
        signal relocated(string key)

        readonly property bool keepMenu: movable && !secondary && page.cfg_toolbarOverflow.length > 0
        readonly property var active: keepMenu ? Panel.toolbar(selection, true) : Panel.order(selection, options)
        readonly property var items: active.concat(options.filter(item => !active.includes(item)))

        function move(index, delta) {
            const keys = active.map(item => item.key);
            keys.splice(index + delta, 0, keys.splice(index, 1)[0]);
            edited(keys.join(","));
        }

        Repeater {
            model: list.items
            delegate: RowLayout {
                required property int index
                required property var modelData
                Layout.fillWidth: true
                QQC2.CheckBox {
                    Layout.fillWidth: true
                    text: modelData.title
                    icon.name: modelData.icon
                    checked: index < list.active.length
                    enabled: modelData.key !== "menu" || !list.keepMenu
                    onToggled: {
                        const keys = list.active.map(item => item.key);
                        if (checked)
                            keys.push(modelData.key);
                        else
                            keys.splice(index, 1);
                        list.edited(keys.join(","));
                    }
                }
                QQC2.ToolButton {
                    visible: list.movable && modelData.key !== "menu"
                    enabled: index < list.active.length
                    text: list.secondary ? "Вернуть на нижнюю панель" : "Перенести в меню"
                    icon.name: list.secondary ? "go-previous" : "go-next"
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.text: text
                    onClicked: list.relocated(modelData.key)
                }
                QQC2.ToolButton {
                    text: "Выше"
                    icon.name: "go-up"
                    display: QQC2.AbstractButton.IconOnly
                    enabled: index > 0 && index < list.active.length
                    onClicked: list.move(index, -1)
                }
                QQC2.ToolButton {
                    text: "Ниже"
                    icon.name: "go-down"
                    display: QQC2.AbstractButton.IconOnly
                    enabled: index + 1 < list.active.length
                    onClicked: list.move(index, 1)
                }
            }
        }
    }

    function transfer(keys, toMenu) {
        const moving = keys.filter(key => key !== "menu");
        const from = (toMenu ? cfg_toolbarItems : cfg_toolbarOverflow).split(",").filter(Boolean);
        const to = (toMenu ? cfg_toolbarOverflow : cfg_toolbarItems).split(",").filter(Boolean);
        const remaining = from.filter(key => !moving.includes(key));
        const combined = Array.from(new Set(to.concat(moving)));
        if (toMenu) {
            cfg_toolbarOverflow = combined.join(",");
            cfg_toolbarItems = remaining.includes("menu") ? remaining.join(",") : remaining.concat("menu").join(",");
        } else {
            cfg_toolbarItems = combined.join(",");
            cfg_toolbarOverflow = remaining.join(",");
        }
    }

    ColumnLayout {
        Kirigami.Heading { text: "Кнопки нижней панели"; level: 2 }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Выбери кнопки и расставь их стрелками. Звук появляется у видео с аудио, стрелки — при листании."
        }
        Choices {
            Layout.fillWidth: true
            movable: true
            onRelocated: key => page.transfer([key], true)
            options: Panel.buttons
            selection: page.cfg_toolbarItems
            onEdited: value => page.cfg_toolbarItems = value
        }
        QQC2.Button {
            text: "Перенести все кнопки в меню"
            icon.name: "go-next"
            enabled: page.cfg_toolbarItems.split(",").some(key => key && key !== "menu")
            onClicked: page.transfer(page.cfg_toolbarItems.split(",").filter(Boolean), true)
        }
        Kirigami.Heading { text: "Кнопки выдвижной панели"; level: 2 }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Стрелка вбок переносит кнопку. Галочки позволяют показывать её сразу в двух местах. Пока в меню есть действия, кнопка открытия остаётся внизу."
        }
        Choices {
            Layout.fillWidth: true
            options: Panel.overflowOptions
            selection: page.cfg_toolbarOverflow
            movable: true
            secondary: true
            onEdited: value => page.cfg_toolbarOverflow = value
            onRelocated: key => page.transfer([key], false)
        }
        QQC2.Button {
            text: "Вернуть все кнопки вниз"
            icon.name: "go-previous"
            enabled: page.cfg_toolbarOverflow !== ""
            onClicked: page.transfer(page.cfg_toolbarOverflow.split(","), false)
        }
        Kirigami.Heading { text: "Вкладки меню"; level: 2 }
        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: "Если в меню нет кнопок, открывается первая выбранная вкладка. Скрытые разделы можно открыть отдельной кнопкой или горячей клавишей."
        }
        Choices {
            Layout.fillWidth: true
            options: Panel.pages
            selection: page.cfg_toolbarTabs
            onEdited: value => page.cfg_toolbarTabs = value
        }
        QQC2.Button {
            text: "Вернуть стандартную панель"
            icon.name: "edit-undo"
            onClicked: {
                page.cfg_toolbarItems = Panel.defaultButtons;
                page.cfg_toolbarTabs = Panel.defaultPages;
                page.cfg_toolbarOverflow = Panel.defaultOverflow;
            }
        }
    }
}
