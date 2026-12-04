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
            // Green while at least one container runs; idle when the engine is up and none run.
            dot: Podman.dotState
            onAct: pod.engine = "podman"
        }
        EngineButton {
            label: I18n.tr("Docker")
            selected: pod.engine === "docker"
            // Green while the Docker daemon runs (no containers needed). Idle when the
            // daemon is down, or when its status is not read yet.
            dot: Docker.dotState
            onAct: pod.engine = "docker"
        }
        Btn {
            anchors.verticalCenter: parent.verticalCenter
            text: "\u2699"
            // Settings: registry, credentials, defaults. Wired in a later step.
            onAct: pod.settingsOpen = true
        }
    }
    signal settingsRequested()
    property bool settingsOpen: false
    ContainersSettings {
        open: pod.settingsOpen
        onClosed: pod.settingsOpen = false
    }

    // ---- daemon control: start or stop the Podman socket (a user unit) --------
    Row {
        id: daemonRow
        anchors { top: header.bottom; right: parent.right }
        anchors.rightMargin: Tokens.s6; anchors.topMargin: Tokens.s4
        spacing: Tokens.s2
        visible: pod.engine === "podman"
        Btn { text: I18n.tr("START SOCKET"); visible: !Podman.engineOk; onAct: Podman.daemonAction("start") }
        Btn { text: I18n.tr("STOP SOCKET"); visible: Podman.engineOk; onAct: Podman.daemonAction("stop") }
    }

    // ---- sub-tabs ------------------------------------------------------------
    Row {
        id: tabs
        anchors { top: header.bottom; left: parent.left }
        anchors.leftMargin: Tokens.s6; anchors.topMargin: Tokens.s4
        spacing: Tokens.s1
        Repeater {
            model: [
                { key: "status", label: I18n.tr("STATUS") },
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

    // ---- status dashboard: the counts and live meters -----------------------
    DashboardContainers {
        id: statusView
        anchors { top: tabs.bottom; left: parent.left; right: parent.right; bottom: statusLine.top }
        anchors.leftMargin: Tokens.s6; anchors.rightMargin: Tokens.s6
        anchors.topMargin: Tokens.s4; anchors.bottomMargin: Tokens.s4
        visible: pod.tab === "status" && pod.engine === "podman"
        active: pod.active
    }

    // ---- body: list left, detail right -------------------------------------
    // Podman's lists come from the singleton; Docker's from its root-backed reads.
    // pg-dev stays listed like any container, with its own state.
    // Pod infra containers are the pods' internal pause containers, not user containers.
    readonly property var podmanContainers: {
        var out = [];
        for (var i = 0; i < Podman.containers.length; i++) {
            var c = Podman.containers[i];
            if (String(c.name || "").endsWith("-infra")) continue;
            out.push(c);
        }
        return out;
    }
    readonly property var rows: pod.engine === "podman"
        ? (pod.tab === "containers" ? podmanContainers : pod.tab === "images" ? Podman.images
            : pod.tab === "volumes" ? Podman.volumes : Podman.pods)
        : (pod.tab === "containers" ? Docker.containers : pod.tab === "images" ? Docker.images
            : pod.tab === "volumes" ? Docker.volumes : [])

    Item {
        id: body
        anchors { top: tabs.bottom; left: parent.left; right: parent.right; bottom: statusLine.top }
        anchors.leftMargin: Tokens.s6; anchors.rightMargin: Tokens.s6
        anchors.topMargin: Tokens.s4; anchors.bottomMargin: Tokens.s4
        visible: pod.tab !== "status" && (pod.engine === "podman" ? Podman.engineOk : true)

        // Images: a registry search field. Results replace the list while a term is set.
        Field {
            id: regSearch
            visible: pod.tab === "images" && pod.engine === "podman"
            anchors { left: parent.left; right: list.right; top: parent.top }
            placeholder: I18n.tr("search the registry, press enter")
            onAccepted: Podman.search(regSearch.text)
        }

        // list
        ListView {
            id: list
            anchors.top: regSearch.visible ? regSearch.bottom : parent.top
            anchors.topMargin: regSearch.visible ? Tokens.s3 : 0
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: Math.min(360, parent.width * 0.42)
            clip: true
            spacing: Tokens.s1
            model: pod.tab === "images" && pod.engine === "podman" && Podman.searchTerm.length > 0 ? Podman.searchResults : pod.rows
            ScrollBar.vertical: ScrollRail { policy: ScrollBar.AsNeeded }
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property string nm: pod.rowName(modelData)
                readonly property bool sel: pod.engine === "podman" ? Podman.selectedName === nm : Docker.selectedName === nm
                readonly property bool running: pod.rowRunning(modelData)
                width: list.width
                height: 52
                radius: Tokens.radius
                color: row.sel ? Tokens.tint10 : "transparent"
                border.width: Tokens.border
                border.color: row.sel ? Tokens.lineStrong : Tokens.line

                // a small dot: green when running, white circle otherwise
                Rectangle {
                    id: rdot
                    anchors { left: parent.left; leftMargin: Tokens.s4; verticalCenter: parent.verticalCenter }
                    width: 8; height: 8; radius: 4
                    color: row.running ? Tokens.ok : Tokens.bone
                }
                Column {
                    anchors { left: rdot.right; leftMargin: Tokens.s3; right: parent.right; rightMargin: Tokens.s4; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: row.nm
                        color: Tokens.ink; font.family: Tokens.ui; font.pixelSize: 13; font.weight: Font.Medium
                    }
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: pod.rowSub(row.modelData)
                        color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 10
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (pod.engine !== "podman") { Docker.selectedName = row.nm; return; }
                        if (pod.tab === "containers") Podman.select(row.nm);
                        else if (pod.tab === "images") Podman.selectImage(row.nm);
                        else if (pod.tab === "volumes") Podman.selectVolume(row.nm);
                        else if (pod.tab === "pods") Podman.selectPod(row.nm);
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: list.count === 0
                text: pod.engine === "docker" && !Docker.setUp
                    ? I18n.tr("Docker is not set up yet. Its actions run through the system password prompt.")
                    : I18n.tr("Nothing here yet.")
                color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 13
                wrapMode: Text.WordWrap; width: list.width - Tokens.s6
                horizontalAlignment: Text.AlignHCenter
            }
        }

        // detail
        Item {
            id: detail
            anchors { left: list.right; leftMargin: Tokens.s5; right: parent.right; top: parent.top; bottom: parent.bottom }
            Column {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                spacing: Tokens.s4
                visible: pod.engine === "podman" && Podman.selected !== null && pod.tab === "containers"

                Text {
                    text: Podman.selectedName
                    color: Tokens.ink; font.family: Tokens.ui; font.pixelSize: 20; font.weight: Font.Medium
                }
                Flow {
                    width: parent.width
                    spacing: Tokens.s2
                    Btn { text: I18n.tr("START"); visible: Podman.selected && Podman.selected.state !== "running"; onAct: Podman.act("start", Podman.selectedName) }
                    Btn { text: I18n.tr("STOP"); visible: Podman.selected && Podman.selected.state === "running"; onAct: Podman.act("stop", Podman.selectedName) }
                    Btn { text: I18n.tr("RESTART"); visible: Podman.selected && Podman.selected.state === "running"; onAct: Podman.act("restart", Podman.selectedName) }
                    Btn { text: I18n.tr("LOGS"); onAct: Podman.openLogs(Podman.selectedName) }
                    Btn { text: I18n.tr("SHELL"); visible: Podman.selected && Podman.selected.state === "running"; onAct: Podman.openShell(Podman.selectedName) }
                    Btn { text: I18n.tr("COMMIT"); onAct: commitBox.open = !commitBox.open }
                    HoldDelete {
                        idleText: I18n.tr("DELETE")
                        confirmText: I18n.tr("HOLD TO DELETE")
                        onConfirmed: Podman.removeContainer(Podman.selectedName)
                    }
                }
                Row {
                    id: commitBox
                    property bool open: false
                    visible: open
                    width: parent.width
                    spacing: Tokens.s2
                    Field { id: commitRef; width: parent.width - commitGo.width - Tokens.s2; placeholder: I18n.tr("image name to save as, e.g. registry/name:tag") }
                    Btn { id: commitGo; text: I18n.tr("COMMIT"); armed: commitRef.text.length > 0 && !Podman.busy; onAct: Podman.commitContainer(Podman.selectedName, commitRef.text) }
                }
                Row {
                    id: copyBox
                    property bool open: false
                    width: parent.width
                    spacing: Tokens.s2
                    visible: Podman.selected !== null
                    Btn { text: copyBox.open ? I18n.tr("CLOSE COPY") : I18n.tr("COPY FILE IN"); onAct: copyBox.open = !copyBox.open }
                }
                Row {
                    width: parent.width
                    spacing: Tokens.s2
                    visible: copyBox.open && Podman.selected !== null
                    Field { id: copySrc; width: (parent.width - copyDest.width - copyGo.width - Tokens.s4) / 2; placeholder: I18n.tr("file on this computer") }
                    Field { id: copyDest; width: (parent.width - copyGo.width - Tokens.s4) / 2; placeholder: I18n.tr("absolute path inside the container") }
                    Btn { id: copyGo; text: I18n.tr("COPY"); armed: copySrc.text.length > 0 && copyDest.text.length > 0 && !Podman.busy; onAct: Podman.copyIn(Podman.selectedName, copySrc.text, copyDest.text) }
                }
                Row {
                    width: parent.width
                    spacing: Tokens.s2
                    visible: Podman.selected && Podman.selected.state === "running"
                    Field { id: cmdField; width: parent.width - cmdGo.width - Tokens.s2; placeholder: I18n.tr("send a command to this container, e.g. ls /") }
                    Btn { id: cmdGo; text: I18n.tr("RUN"); armed: cmdField.text.length > 0 && !Podman.busy; onAct: Podman.runCommand(Podman.selectedName, cmdField.text) }
                }
                Text {
                    width: parent.width
                    visible: Podman.lastOutput.length > 0
                    wrapMode: Text.WrapAnywhere
                    text: Podman.lastOutput
                    color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 11
                }
                Text {
                    width: parent.width; wrapMode: Text.WordWrap
                    text: (Podman.selected ? Podman.selected.image + "  ·  " + Podman.selected.state + "  ·  " + Podman.selected.status : "")
                    color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 11
                }
            }
        }
    }

    // ---- image, volume and pod detail panes -------------------------------
    // Shown for the selected row in those tabs. Push and pull go through ryopod.
    Column {
        id: otherDetail
        anchors { left: list.right; leftMargin: Tokens.s5; right: parent.right; top: parent.top; bottom: parent.bottom }
        spacing: Tokens.s4
        visible: pod.engine === "podman" && pod.tab !== "containers" && pod.selectedKey.length > 0

        Text {
            width: parent.width; wrapMode: Text.WrapAnywhere
            text: pod.selectedKey
            color: Tokens.ink; font.family: Tokens.ui; font.pixelSize: 18; font.weight: Font.Medium
        }
        Row {
            id: loadBox
            property bool open: false
            visible: open && pod.tab === "images"
            width: parent.width
            spacing: Tokens.s2
            Field { id: loadPath; width: parent.width - loadGo.width - Tokens.s2; placeholder: I18n.tr("path to a .tar, .tar.gz or .tgz file") }
            Btn { id: loadGo; text: I18n.tr("LOAD"); armed: loadPath.text.length > 0 && !Podman.busy; onAct: Podman.loadArchive(loadPath.text) }
        }
        Flow {
            width: parent.width
            spacing: Tokens.s2
            Btn { visible: pod.tab === "images"; text: I18n.tr("PULL"); onAct: Podman.pullImage(pod.selectedKey) }
            Btn { visible: pod.tab === "images"; text: I18n.tr("PUSH"); onAct: Podman.pushImage(pod.selectedKey) }
            Btn { visible: pod.tab === "images"; text: I18n.tr("REMOVE"); onAct: Podman.removeImage(pod.selectedKey) }
            Btn { visible: pod.tab === "images"; text: I18n.tr("LOAD FROM TAR"); onAct: loadBox.open = !loadBox.open }
            Btn { visible: pod.tab === "pods"; text: I18n.tr("START"); onAct: Podman.podAction("start", pod.selectedKey) }
            Btn { visible: pod.tab === "pods"; text: I18n.tr("STOP"); onAct: Podman.podAction("stop", pod.selectedKey) }
            Btn { visible: pod.tab === "pods"; text: I18n.tr("RESTART"); onAct: Podman.podAction("restart", pod.selectedKey) }
            Btn { visible: pod.tab === "pods"; text: I18n.tr("PAUSE"); onAct: Podman.podAction("pause", pod.selectedKey) }
            Btn { visible: pod.tab === "pods"; text: I18n.tr("UNPAUSE"); onAct: Podman.podAction("unpause", pod.selectedKey) }
            HoldDelete { visible: pod.tab === "pods" || pod.tab === "volumes"; idleText: I18n.tr("DELETE"); confirmText: I18n.tr("HOLD TO DELETE")
                onConfirmed: pod.tab === "pods" ? Podman.removePod(pod.selectedKey) : Podman.removeVolume(pod.selectedKey) }
        }
    }

    // the key of the selected row on the image, volume and pod tabs
    readonly property string selectedKey: {
        if (pod.tab === "images") return Podman.selectedImage;
        if (pod.tab === "volumes") return Podman.selectedVolume;
        if (pod.tab === "pods") return Podman.selectedPod;
        return "";
    }

    function rowName(m) {
        if (!m) return "";
        if (pod.tab === "containers") return m.name || "";
        if (pod.tab === "images") return (m.tags && m.tags.length ? m.tags[0] : m.id || "");
        if (pod.tab === "volumes") return m.name || "";
        return m.name || "";
    }
    function rowRunning(m) {
        if (pod.engine === "podman" && pod.tab === "containers") return m.state === "running";
        if (pod.engine === "docker" && pod.tab === "containers") return String(m.State || "").toLowerCase() === "running";
        return false;
    }
    function rowSub(m) {
        if (pod.tab === "containers") return pod.engine === "podman" ? (m.image || "") : (m.Image || "");
        if (pod.tab === "images") return m.size !== undefined ? pod.human(m.size) : "";
        if (pod.tab === "pods") return (m.containers || 0) + " containers  ·  " + (m.status || "");
        return m.driver || "";
    }
    function human(bytes) {
        var v = Number(bytes) || 0;
        var units = ["B", "KB", "MB", "GB", "TB"];
        var i = 0;
        while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
        return (v >= 100 ? v.toFixed(0) : v.toFixed(1)) + " " + units[i];
    }

    // Hold to confirm: press and hold for 3 seconds. The fill grows across the button
    // while held and drains on early release, like the control window's power buttons.
    // The fill lives on the button itself, so a Flow reflow does not reset it.
    component HoldDelete: Btn {
        id: hd
        property string idleText: ""
        property string confirmText: ""
        property real holdProgress: 0
        signal confirmed()
        text: holdProgress > 0 ? confirmText : idleText
        primary: holdProgress > 0

        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; margins: 1 }
            width: Math.max(0, (parent.width - 2) * hd.holdProgress)
            color: Tokens.tint16
            radius: Tokens.radius
            z: -1
        }
        TapHandler {
            enabled: hd.armed
            onPressedChanged: {
                if (pressed) { drain.stop(); fill.restart(); }
                else if (hd.holdProgress < 1) { fill.stop(); drain.restart(); }
            }
        }
        NumberAnimation {
            id: fill
            target: hd; property: "holdProgress"; to: 1; duration: 3000
            easing.type: Easing.Linear
            onFinished: { hd.holdProgress = 0; hd.confirmed(); }
        }
        NumberAnimation {
            id: drain
            target: hd; property: "holdProgress"; to: 0; duration: Tokens.move
            easing.type: Tokens.ease
        }
    }

    // The status dot: white circle when idle or off, green dot when running. Same
    // size in both states, as asked.
    component EngineButton: Btn {
        id: eb
        property string label: ""
        property bool selected: false
        property string dot: "off"
        text: ""
        primary: selected
        // The dot is a separate item beside the label, not drawn over it. The button
        // widens to fit it, so the label is never covered.
        compact: false
        implicitWidth: dotItem.width + Tokens.s3 + implicitLabelWidth + Tokens.s5 * 2

        // width of the label as the Btn lays it out, for sizing
        readonly property real implicitLabelWidth: lab2.implicitWidth

        Row {
            id: content
            anchors.centerIn: parent
            spacing: Tokens.s3
            Rectangle {
                id: dotItem
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: eb.dot === "running" ? Tokens.ok : eb.dot === "idle" ? Tokens.bone : "transparent"
                border.width: eb.dot === "off" ? 1 : 0
                border.color: Tokens.inkFaint
            }
            Text {
                id: lab2
                text: eb.label
                color: eb.primary && eb.armed ? Tokens.inkOnBone : Tokens.ink
                font.family: Tokens.ui; font.pixelSize: 11; font.weight: Font.Medium
                font.letterSpacing: Tokens.trackLabel
            }
        }
    }
}
