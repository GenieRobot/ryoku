pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Ryoku.Ui
import Ryoku.Ui.Singletons
import "Singletons"

// Containers: the one page for Podman (rootless, no sudo) and Docker (root, asked
// for through the system polkit dialog). Two engine buttons sit top right, each
// with a status dot. The page opens on Podman. Sub-tabs cover containers, images,
// volumes and pods. Settings (registry, credentials) live behind the gear.
Item {
    id: pod

    property bool active: false
    // "podman" or "docker". Opens on Podman.
    property string engine: "podman"
    // containers | images | volumes | pods
    property string tab: "containers"

    PageHead {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right }
        anchors.leftMargin: Tokens.s6; anchors.rightMargin: Tokens.s6; anchors.topMargin: Tokens.s5
        eyebrow: I18n.tr("FLEET")
        title: I18n.tr("Containers")
        blurb: pod.engine === "podman"
            ? I18n.tr("Rootless Podman on this machine. No sudo, no daemon needed to run a container.")
            : I18n.tr("Docker on this machine. Root actions ask for your password in the system dialog.")
    }

    // ---- engine selector, top right: Podman | Docker | settings gear ----------
    Row {
        id: engines
        anchors { top: parent.top; right: parent.right }
        anchors.rightMargin: Tokens.s6; anchors.topMargin: Tokens.s5 + Tokens.s1
        spacing: Tokens.s2

        EngineButton {
            label: I18n.tr("Podman")
            selected: pod.engine === "podman"
            dot: Podman.dotState
            onAct: pod.engine = "podman"
        }
        EngineButton {
            label: I18n.tr("Docker")
            selected: pod.engine === "docker"
            // Docker's dot is set once the root-backed status read lands; until then idle.
            dot: "idle"
            onAct: pod.engine = "docker"
        }
        Btn {
            anchors.verticalCenter: parent.verticalCenter
            text: "\u2699"
            // Settings: registry, credentials, defaults. Wired in a later step.
            onAct: pod.settingsRequested()
        }
    }
    signal settingsRequested()

    // ---- sub-tabs ------------------------------------------------------------
    Row {
        id: tabs
        anchors { top: header.bottom; left: parent.left }
        anchors.leftMargin: Tokens.s6; anchors.topMargin: Tokens.s4
        spacing: Tokens.s1
        Repeater {
            model: [
                { key: "containers", label: I18n.tr("CONTAINERS") },
                { key: "images", label: I18n.tr("IMAGES") },
                { key: "volumes", label: I18n.tr("VOLUMES") },
                { key: "pods", label: I18n.tr("PODS") }
            ]
            delegate: Btn {
                required property var modelData
                text: modelData.label
                primary: pod.tab === modelData.key
                onAct: pod.tab = modelData.key
            }
        }
    }

    // ---- status line, bottom ---------------------------------------------------
    Text {
        id: statusLine
        visible: Podman.status.length > 0
        anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
        anchors.leftMargin: Tokens.s6; anchors.rightMargin: Tokens.s6; anchors.bottomMargin: Tokens.s4
        elide: Text.ElideRight
        text: Podman.status
        color: Podman.statusError ? Tokens.ink : Tokens.inkMuted
        font.family: Tokens.mono; font.pixelSize: 11
    }

    // ---- body: placeholder until the lists and detail pane are wired ---------
    Text {
        anchors { top: tabs.bottom; left: parent.left; right: parent.right; topMargin: Tokens.s6 }
        anchors.leftMargin: Tokens.s6
        visible: pod.engine === "podman" && !Podman.engineOk
        text: I18n.tr("The Podman engine is not reachable. Start its socket with: systemctl --user enable --now podman.socket") + (Podman.engineError.length > 0 ? "\n" + Podman.engineError : "")
        wrapMode: Text.WordWrap
        color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 13
    }

    // The status dot: white circle when idle or off, green dot when running. Same
    // size in both states, as asked.
    component EngineButton: Btn {
        id: eb
        property string label: ""
        property bool selected: false
        property string dot: "off"
        text: label
        primary: selected

        Rectangle {
            anchors { verticalCenter: parent.verticalCenter; left: parent.left; leftMargin: 10 }
            width: 8; height: 8; radius: 4
            color: eb.dot === "running" ? "#3fb950" : eb.dot === "idle" ? Tokens.bone : "transparent"
            border.width: eb.dot === "off" ? 1 : 0
            border.color: Tokens.inkFaint
        }
    }
}
