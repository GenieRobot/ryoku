pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Ryoku.Ui
import Ryoku.Ui.Singletons
import "Singletons"

// Settings for the Containers page, behind the gear: the registry to push to, the
// default namespace, and the registry login. The password is typed into one field,
// sent once to ryosecret over stdin, and cleared. It is stored in the desktop
// keyring only when "save encrypted" is ticked; otherwise it is used once for the
// login and never written.
Rectangle {
    id: sheet

    property bool open: false
    signal closed()

    anchors.fill: parent
    visible: open
    color: Qt.rgba(0, 0, 0, 0.55)

    MouseArea { anchors.fill: parent; onClicked: sheet.closed() }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(520, parent.width - Tokens.s8)
        height: col.implicitHeight + Tokens.s6 * 2
        radius: Tokens.radius
        color: Tokens.paper
        border.width: Tokens.border
        border.color: Tokens.line

        Column {
            id: col
            anchors { left: parent.left; right: parent.right; top: parent.top }
            anchors.margins: Tokens.s6
            spacing: Tokens.s4

            Text {
                text: I18n.tr("Containers settings")
                color: Tokens.ink; font.family: Tokens.display; font.pixelSize: 20
            }

            Text { text: I18n.tr("Registry to push to"); color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 11 }
            Field { id: registry; width: parent.width; text: ContainerSettings.registry; placeholder: "docker.io" }

            Text { text: I18n.tr("Default namespace (for commit and push names)"); color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 11 }
            Field { id: namespace; width: parent.width; text: ContainerSettings.namespace; placeholder: "your-user" }

            Text { text: I18n.tr("Registry user"); color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 11 }
            Field { id: regUser; width: parent.width; text: ContainerSettings.user; placeholder: "user" }

            Text { text: I18n.tr("Registry password (sent once, never shown again)"); color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 11 }
            Field { id: regPass; width: parent.width; secret: true; placeholder: I18n.tr("password or access token") }

            Row {
                spacing: Tokens.s2
                Btn {
                    id: saveEnc
                    text: ContainerSettings.saveEncrypted ? "[x] " + I18n.tr("save encrypted in keyring") : "[ ] " + I18n.tr("save encrypted in keyring")
                    onAct: ContainerSettings.saveEncrypted = !ContainerSettings.saveEncrypted
                }
            }
            Text {
                width: parent.width; wrapMode: Text.WordWrap
                text: ContainerSettings.saveEncrypted
                    ? I18n.tr("The password is kept in the desktop keyring (encrypted, unlocked with your login).")
                    : I18n.tr("Off: the password is used for this login only and is not written anywhere.")
                color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 11
            }

            Row {
                spacing: Tokens.s2
                Btn {
                    text: I18n.tr("SAVE")
                    primary: true
                    armed: regUser.text.length > 0
                    onAct: {
                        ContainerSettings.registry = registry.text.length > 0 ? registry.text : "docker.io";
                        ContainerSettings.namespace = namespace.text;
                        ContainerSettings.user = regUser.text;
                        if (regPass.text.length > 0) ContainerSettings.login(regPass.text);
                        regPass.text = "";
                        sheet.closed();
                    }
                }
                Btn { text: I18n.tr("CANCEL"); onAct: sheet.closed() }
            }
        }
    }
}
