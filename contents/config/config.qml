import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.configuration

// KDE Plasma applet configuration model.
// `config.qml` defines *categories* (panes); each `source` page holds controls.
ConfigModel {
    ConfigCategory {
        name: i18n("Apps to freeze")
        icon: "preferences-other"
        source: "ConfigGeneral.qml"
    }
}
