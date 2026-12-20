import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "Иллюстрации"
        icon: "image-x-generic"
        source: "ConfigGallery.qml"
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
}
