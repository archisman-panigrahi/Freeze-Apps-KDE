import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_apps: appsField.text

    QQC2.TextField {
        id: appsField
        Kirigami.FormData.label: i18n("Apps to freeze (comma-separated):")
        placeholderText: i18n("firefox,chromium,chrome")
        Layout.fillWidth: true
    }

    QQC2.Label {
        text: i18n("Comma-separated application names matched against full command line (pkill -f). Default: firefox,chromium,chrome.")
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        opacity: 0.7
    }
}
