import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "Иллюстрации"
        icon: "image-x-generic"
        source: "ConfigGallery.qml"
    }
    ConfigCategory {
        name: "История"
        icon: "view-history"
        source: "ConfigHistory.qml"
    }
    ConfigCategory {
        name: "Источники"
        icon: "network-server"
        source: "ConfigSources.qml"
    }
    ConfigCategory {
        name: "Внешний вид"
        icon: "preferences-desktop-theme"
        source: "ConfigAppearance.qml"
    }
    ConfigCategory {
        name: "Панель"
        icon: "configure-toolbars"
        source: "ConfigToolbar.qml"
    }
    ConfigCategory {
        name: "Горячие клавиши"
        icon: "preferences-desktop-keyboard"
        source: "ConfigShortcuts.qml"
    }
}
