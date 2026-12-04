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

    property var stats: []

    function refresh() {
        statsProc.running = false; statsProc.running = true;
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

    // Live stats for running containers, read on each refresh (an engine event),
    // not on a timer.
    Process {
        id: statsProc
        command: ["ryopod", "stats"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.stats = JSON.parse(this.text) || []; } catch (e) { root.stats = []; } }
        }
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

    // ---- registry search: results on the Images tab ------------------------
    property var searchResults: []
    property string searchTerm: ""

    function search(term) {
        searchTerm = term || "";
        if (searchTerm.length === 0) { searchResults = []; return; }
        searchProc.command = ["ryopod", "search", searchTerm];
        searchProc.running = true;
    }

    // Load a local image archive from a path the user picked (validated by ryopod).
    function loadArchive(path) {
        loadProc.target = path;
        loadProc.command = ["ryopod", "load", path];
        loadProc.running = true;
    }

    // Copy one host file into the selected container at an absolute path.
    function copyIn(name, hostPath, dest) {
        cpProc.target = name;
        cpProc.command = ["ryopod", "cp-in", name, hostPath, dest];
        cpProc.running = true;
    }

    Process {
        id: searchProc
        stdout: StdioCollector {
            onStreamFinished: { try { root.searchResults = JSON.parse(this.text) || []; } catch (e) { root.searchResults = []; } }
        }
        stderr: StdioCollector { onStreamFinished: { if (this.text.trim().length > 0) root.setStatus("search failed: " + root.errorMessage(this.text), true); } }
    }
    Process {
        id: loadProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("loading " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "loaded " + target : "load failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("load " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { loadProc.errorText = root.errorMessage(this.text); } }
    }
    Process {
        id: cpProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("copying into " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "copied into " + target : "copy into " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("copy into " + target + (code === 0 ? " ok" : " failed"));
        }
        stderr: StdioCollector { onStreamFinished: { cpProc.errorText = root.errorMessage(this.text); } }
    }

    // ---- images, volumes, pods: selection and actions -----------------------
    property string selectedImage: ""
    property string selectedVolume: ""
    property string selectedPod: ""

    function selectImage(ref) { selectedImage = ref || ""; }
    function selectVolume(name) { selectedVolume = name || ""; }
    function selectPod(name) { selectedPod = name || ""; }

    function pullImage(ref) {
        pullProc.target = ref;
        pullProc.command = ["ryopod", "pull", ref];
        pullProc.running = true;
    }

    function removeImage(ref) {
        imageRemoveProc.target = ref;
        imageRemoveProc.command = ["ryopod", "image-remove", ref];
        imageRemoveProc.running = true;
    }

    function removeVolume(name) {
        volumeRemoveProc.target = name;
        volumeRemoveProc.command = ["ryopod", "volume-remove", name];
        volumeRemoveProc.running = true;
    }

    function removePod(name) {
        podRemoveProc.target = name;
        podRemoveProc.command = ["ryopod", "pod-remove", name];
        podRemoveProc.running = true;
    }

    function podAction(verb, name) {
        podActionProc.target = name;
        podActionProc.command = ["ryopod", "pod-action", name, verb];
        podActionProc.running = true;
    }

    // One Process per write, each with its own status. They share one pattern.
    Process {
        id: pullProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("pulling " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "pulled " + target : "pull " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("pull " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { pullProc.errorText = root.errorMessage(this.text); } }
    }
    Process {
        id: imageRemoveProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("removing " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            if (code === 0 && root.selectedImage === target) root.selectedImage = "";
            root.setStatus(code === 0 ? "removed " + target : "remove " + target + " refused" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("remove image " + target + (code === 0 ? " ok" : " refused"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { imageRemoveProc.errorText = root.errorMessage(this.text); } }
    }
    Process {
        id: volumeRemoveProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("removing volume " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            if (code === 0 && root.selectedVolume === target) root.selectedVolume = "";
            root.setStatus(code === 0 ? "removed volume " + target : "volume " + target + " refused" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("remove volume " + target + (code === 0 ? " ok" : " refused"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { volumeRemoveProc.errorText = root.errorMessage(this.text); } }
    }
    Process {
        id: podRemoveProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("removing pod " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            if (code === 0 && root.selectedPod === target) root.selectedPod = "";
            root.setStatus(code === 0 ? "removed pod " + target : "pod " + target + " remove failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("remove pod " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { podRemoveProc.errorText = root.errorMessage(this.text); } }
    }
    Process {
        id: podActionProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("pod " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "pod " + target + " done" : "pod " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("pod " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { podActionProc.errorText = root.errorMessage(this.text); } }
    }

    // ---- terminal tools: fixed commands, names passed as arguments, never spliced ----
    // Same pattern as Remotes.qml: a fixed sh -c string that reads its arguments from $1.
    function openLogs(name) {
        openTerminal.command = ["sh", "-c",
            "exec \"${TERMINAL:-kitty}\" --class=dev.ryoku.ryovm_logs -e sh -c 'podman logs -f --tail 200 \"$1\"; printf \"\\n-- press enter to close --\"; read _' ryovm-logs \"$1\"",
            "ryovm-logs", name];
        openTerminal.running = true;
    }

    function openShell(name) {
        openTerminal.command = ["sh", "-c",
            "exec \"${TERMINAL:-kitty}\" --class=dev.ryoku.ryovm_shell -e sh -c 'podman exec -it \"$1\" sh; printf \"\\n-- press enter to close --\"; read _' ryovm-shell \"$1\"",
            "ryovm-shell", name];
        openTerminal.running = true;
    }

    // Send one command to a running container. The user's text is an argument, so the
    // container's own shell runs it, and nothing here builds a host shell string from it.
    function runCommand(name, text) {
        var argv = JSON.stringify(["sh", "-c", String(text || "")]);
        execProc.target = name;
        execProc.command = ["ryopod", "exec", name, argv];
        execProc.running = true;
    }

    function pushImage(ref) {
        pushProc.target = ref;
        pushProc.command = ["ryopod", "push", ref];
        pushProc.running = true;
    }

    function commitContainer(name, ref) {
        commitProc.target = name;
        commitProc.command = ["ryopod", "commit", name, ref];
        commitProc.running = true;
    }

    // Start or stop the rootless Podman socket for this user. No root: it is a user unit.
    function daemonAction(action) {
        if (action !== "start" && action !== "stop") return;
        daemonProc.command = ["systemctl", "--user", action, "podman.socket"];
        daemonProc.running = true;
    }

    Process { id: openTerminal; onExited: (code) => root.logEvent("terminal opened" + (code === 0 ? "" : " (failed)")) }

    Process {
        id: execProc
        property string target: ""
        property string errorText: ""
        stdout: StdioCollector {
            onStreamFinished: { root.lastOutput = this.text; }
        }
        onStarted: { root.busy = true; root.setStatus("running in " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "ran in " + target : "command failed in " + target + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("exec " + target + (code === 0 ? " ok" : " failed"));
        }
        stderr: StdioCollector { onStreamFinished: { execProc.errorText = root.errorMessage(this.text); } }
    }

    Process {
        id: pushProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("pushing " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "pushed " + target : "push " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("push " + target + (code === 0 ? " ok" : " failed"));
        }
        stderr: StdioCollector { onStreamFinished: { pushProc.errorText = root.errorMessage(this.text); } }
    }

    Process {
        id: commitProc
        property string target: ""
        property string errorText: ""
        onStarted: { root.busy = true; root.setStatus("committing " + target + "...", false); errorText = ""; }
        onExited: (code) => {
            root.busy = false;
            root.setStatus(code === 0 ? "committed " + target : "commit " + target + " failed" + (errorText ? ": " + errorText : ""), code !== 0);
            root.logEvent("commit " + target + (code === 0 ? " ok" : " failed"));
            root.refresh();
        }
        stderr: StdioCollector { onStreamFinished: { commitProc.errorText = root.errorMessage(this.text); } }
    }

    Process {
        id: daemonProc
        onExited: (code) => {
            root.setStatus(code === 0 ? "podman socket updated" : "podman socket change failed", code !== 0);
            root.logEvent("podman socket " + (code === 0 ? "changed" : "change failed"));
            root.refresh();
        }
    }

    property string lastOutput: ""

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
