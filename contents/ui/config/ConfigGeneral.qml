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
        text: i18n("Enter app names or desktop IDs separated by commas. If the systemd freezer is unavailable, app names are matched against running command lines.")
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        opacity: 0.7
    }
}
