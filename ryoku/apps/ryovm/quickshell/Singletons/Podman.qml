pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The Podman side of the Containers page: rootless, no sudo. Every read and write
// goes through the `ryopod` helper, which speaks the Podman REST API over the
// user's socket. The page refreshes on the engine's event stream, so nothing here
// polls. Each action has its own Process, so its status and errors stay separate.
Singleton {
    id: root

    property bool engineOk: true
    property string engineError: ""
    property string version: ""
    property bool rootless: true

    property var containers: []
    property var images: []
    property var volumes: []
    property var pods: []
    property int runningCount: 0

    property string selectedName: ""
    property var inspected: ({})

    property bool busy: false
    property string status: ""
    property bool statusError: false
    property var eventLog: []

    readonly property var selected: {
        for (var i = 0; i < containers.length; i++)
            if (containers[i].name === selectedName) return containers[i];
        return null;
    }

    // Green when at least one container runs; white when the engine is up but idle;
    // dark when the engine is not reachable.
    readonly property string dotState: !engineOk ? "off" : runningCount > 0 ? "running" : "idle"

    function setStatus(text, isError) {
        status = text;
        statusError = !!isError;
    }

    function logEvent(text) {
        var next = eventLog.slice();
        next.unshift(new Date().toLocaleTimeString(Qt.locale(), "HH:mm:ss") + "  " + text);
        if (next.length > 200) next.length = 200;
        eventLog = next;
    }

    function refresh() {
        listProc.running = false; listProc.running = true;
        imagesProc.running = false; imagesProc.running = true;
        volumesProc.running = false; volumesProc.running = true;
        podsProc.running = false; podsProc.running = true;
        statusProc.running = false; statusProc.running = true;
    }

    function select(name) {
        selectedName = name || "";
        inspected = ({});
        if (selectedName.length > 0) {
            inspectProc.command = ["ryopod", "inspect", selectedName];
            inspectProc.running = true;
        }
    }

    function act(verb, name) {
        actionProc.verb = verb;
        actionProc.target = name;
        actionProc.command = ["ryopod", verb, name];
        actionProc.running = true;
    }

    function removeContainer(name) {
        deleteProc.target = name;
        deleteProc.command = ["ryopod", "delete", name, "false"];
        deleteProc.running = true;
    }

    // ---- engine status and the event stream -----------------------------
    // The stream is the only trigger for a refresh. When it ends (the socket went
    // away, or the daemon stopped), the page shows the engine as unreachable and
    // retries once after a short wait, so a restart of the socket is picked up.
    Process {
        id: statusProc
        command: ["ryopod", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var d = JSON.parse(this.text);
                    root.version = d.version || "";
                    root.rootless = d.rootless !== false;
                    root.engineOk = true;
                    root.engineError = "";
                } catch (e) { root.engineOk = false; }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.trim().length > 0) { root.engineOk = false; root.engineError = root.errorMessage(this.text); }
            }
        }
    }

    Process {
        id: eventsProc
        command: ["ryopod", "events"]
        running: true
        stdout: SplitParser {
            onRead: (line) => {
                var ev = null;
                try { ev = JSON.parse(line); } catch (e) { return; }
                if (!ev || !ev.Action) return;
                var who = ev.Actor && ev.Actor.Attributes && ev.Actor.Attributes.name
                    ? ev.Actor.Attributes.name : (ev.Type || "engine");
                root.logEvent(who + " " + ev.Action);
                root.refresh();
                if (root.selectedName.length > 0 && who === root.selectedName) root.select(root.selectedName);
            }
        }
        onExited: (code) => { root.engineOk = false; reconnect.restart(); }
    }

    // One retry after the stream drops. A fixed wait, not a poll: it only runs after
    // the engine has already gone away.
    Timer {
        id: reconnect
        interval: 5000
        onTriggered: { eventsProc.running = true; root.refresh(); }
    }

    // ---- readers ---------------------------------------------------------
    Process {
        id: listProc
        command: ["ryopod", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.containers = JSON.parse(this.text) || [];
                    var n = 0;
                    for (var i = 0; i < root.containers.length; i++)
                        if (root.containers[i].state === "running") n++;
                    root.runningCount = n;
                } catch (e) { root.containers = []; root.runningCount = 0; }
            }
        }
    }

    Process {
        id: imagesProc
        command: ["ryopod", "images"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.images = JSON.parse(this.text) || []; } catch (e) { root.images = []; } }
        }
    }

    Process {
        id: volumesProc
        command: ["ryopod", "volumes"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.volumes = JSON.parse(this.text) || []; } catch (e) { root.volumes = []; } }
        }
    }

    Process {
        id: podsProc
        command: ["ryopod", "pods"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.pods = JSON.parse(this.text) || []; } catch (e) { root.pods = []; } }
        }
    }

    Process {
        id: inspectProc
        stdout: StdioCollector {
            onStreamFinished: { try { root.inspected = JSON.parse(this.text) || ({}); } catch (e) { root.inspected = ({}); } }
        }
    }

    // ---- writers: one Process per verb, each with its own status ----------
    Process {
        id: actionProc
        property string verb: ""
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus(verb + " " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? verb + " " + target + " done"
                : verb + " " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent(verb + " " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector {
            onStreamFinished: { actionProc.errorText = root.errorMessage(this.text); }
        }
    }

    Process {
        id: deleteProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("deleting " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            if (code === 0 && root.selectedName === target) root.selectedName = "";
            root.setStatus(code === 0 ? "deleted " + target : "delete " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("delete " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector {
            onStreamFinished: { deleteProc.errorText = root.errorMessage(this.text); }
        }
    }

    // The helper reports failures as {"error": "..."} on stderr. Show only the message.
    function errorMessage(raw) {
        var text = String(raw || "").trim();
        try {
            var obj = JSON.parse(text);
            if (obj && obj.error) return String(obj.error);
        } catch (e) {}
        return text;
    }

    Component.onCompleted: refresh()
}
