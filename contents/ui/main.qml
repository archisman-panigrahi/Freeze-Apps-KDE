import QtQuick
import QtQuick.Layouts
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Compact by default.
    // Current size after manual resize: 272 x 128 px (`ItemGeometries...Applet-42:x,y,272,128,0`).
    width: 272
    height: 128
    Layout.minimumWidth: Kirigami.Units.gridUnit * 4
    Layout.minimumHeight: Kirigami.Units.gridUnit * 2

    Plasmoid.icon: Qt.resolvedUrl("../images/com.github.archisman-panigrahi.freezetoggle.svg").toString()
    Plasmoid.title: i18n("Freeze certain apps to save battery")
    toolTipMainText: i18n("Freeze certain apps to save battery")

    // KDE executable engine runs a command string via `sh -c`.
    // `-A` (--ignore-ancestors) keeps pkill from matching its own wrapper shell.
    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            exec.disconnectSource(sourceName);
        }
    }

    function run(cmd) {
        exec.connectSource(cmd);
    }

    // Comma-separated app names from app settings -> pkill POSIX-ERE alternation.
    function escapeRegExp(s) {
        return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    }

    function appsPattern() {
        var raw = (Plasmoid.configuration.apps || "firefox,chromium,chrome");
        var parts = raw.split(",").map(function(s) { return s.trim(); })
                        .filter(function(s) { return s.length > 0; });
        if (parts.length === 0) {
            parts = ["firefox", "chromium", "chrome"];
        }
        return parts.map(root.escapeRegExp).join("|");
    }

    function pkillCmd(sig) {
        // `pkill -A -STOP|-CONT -u "$USER" -f '<pattern>'`
        return "pkill -A -" + sig + " -u \"$USER\" -f '" + root.appsPattern() + "'";
    }

    component CenteredButton: PlasmaComponents.Button {
        id: button

        contentItem: Item {
            implicitWidth: buttonContents.implicitWidth
            implicitHeight: buttonContents.implicitHeight

            RowLayout {
                id: buttonContents
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width)
                spacing: button.spacing

                Kirigami.Icon {
                    source: button.icon.name
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: Kirigami.Units.iconSizes.small
                }

                PlasmaComponents.Label {
                    text: button.text
                    font: button.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        // Always show the widget title, bold.
        PlasmaComponents.Label {
            text: Plasmoid.title
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.bold: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            CenteredButton {
                text: i18n("Freeze")
                icon.name: "media-playback-pause"
                Layout.fillWidth: true
                onClicked: root.run(root.pkillCmd("STOP"))
            }

            CenteredButton {
                text: i18n("Unfreeze")
                icon.name: "media-playback-start"
                Layout.fillWidth: true
                onClicked: root.run(root.pkillCmd("CONT"))
            }
        }
    }
}
