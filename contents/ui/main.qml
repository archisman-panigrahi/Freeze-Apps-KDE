import QtQuick
import QtQuick.Controls as QQC2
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
    toolTipSubText: statusDetails

    property bool busy: false
    property string statusText: ""
    property string statusDetails: ""

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            exec.disconnectSource(sourceName);
            const output = String(data["stdout"] || "").trim();
            const errors = String(data["stderr"] || "").trim();
            if (data["exit code"] === 0 && data["exit status"] === 0) {
                root.statusText = output.split("\n").join(" · ");
            } else {
                root.statusText = output ? i18n("Some apps could not be changed") :
                                           errors.split("\n")[0] || i18n("Could not run the app freezer");
            }
            root.statusDetails = [output, errors].filter(Boolean).join("\n") || root.statusText;
            root.busy = false;
        }
    }

    // The executable engine takes a shell command. Quote each argument separately.
    function shellQuote(value) {
        return "'" + value.replace(/'/g, "'\\''") + "'";
    }

    function run(action) {
        const url = Qt.resolvedUrl("freezer.py").toString();
        const script = decodeURIComponent(url.replace(/^file:\/\//, ""));
        const args = [script, action];
        if (action === "freeze") {
            const configured = (Plasmoid.configuration.apps || "").split(",")
                                 .map(name => name.trim()).filter(Boolean);
            args.push(...(configured.length ? configured : ["firefox", "chromium", "chrome"]));
        }
        busy = true;
        statusText = action === "freeze" ? i18n("Freezing…") : i18n("Unfreezing…");
        statusDetails = statusText;
        exec.connectSource("python3 " + args.map(root.shellQuote).join(" "));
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
                enabled: !root.busy
                onClicked: root.run("freeze")
            }

            CenteredButton {
                text: i18n("Unfreeze")
                icon.name: "media-playback-start"
                Layout.fillWidth: true
                enabled: !root.busy
                onClicked: root.run("thaw")
            }
        }

        PlasmaComponents.Label {
            text: root.statusText
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            visible: text.length > 0
            Layout.fillWidth: true

            HoverHandler {
                id: statusHover
            }
            QQC2.ToolTip.visible: statusHover.hovered && root.statusDetails.length > 0
            QQC2.ToolTip.text: root.statusDetails
        }
    }
}
