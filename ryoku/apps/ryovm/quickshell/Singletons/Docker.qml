pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The Docker side of the Containers page. Docker needs root, so every call goes
// through `pkexec /usr/bin/ryodocker`: the system polkit dialog asks for the
// password, and this app never sees it. Reads here run as the same pkexec call.
// Until the polkit policy is installed, pkexec fails and the page says Docker is
// not set up, instead of showing a broken daemon.
Singleton {
    id: root

    // "unknown" until the first status read, then "active" | "inactive" | "unset".
    property string daemon: "unknown"
    property bool setUp: true
    property var containers: []
    property var images: []
    property var volumes: []
    property string selectedName: ""
    property bool busy: false
    property string status: ""
    property bool statusError: false

    // Green while the daemon runs; idle (white circle) when it is down or unread.
    readonly property string dotState: daemon === "active" ? "running" : "idle"

    readonly property int runningCount: {
        var n = 0;
        for (var i = 0; i < containers.length; i++)
            if (String(containers[i].State || "").toLowerCase() === "running") n++;
        return n;
    }

    function setStatus(text, isError) { status = text; statusError = !!isError; }

    function refresh() {
        statusProc.running = false; statusProc.running = true;
        listProc.running = false; listProc.running = true;
        imagesProc.running = false; imagesProc.running = true;
        volumesProc.running = false; volumesProc.running = true;
    }

    function rootCmd(verb, args) {
        return ["pkexec", "/usr/bin/ryodocker", verb].concat(args || []);
    }

    function daemonAction(action) {
        actionProc.verb = "daemon " + action;
        actionProc.target = "";
        actionProc.command = rootCmd("daemon", [action]);
        actionProc.running = true;
    }

    function act(verb, name) {
        actionProc.verb = verb;
        actionProc.target = name;
        actionProc.command = rootCmd("container-action", [name, verb]);
        actionProc.running = true;
    }

    function removeContainer(name) {
        actionProc.verb = "delete";
        actionProc.target = name;
        actionProc.command = rootCmd("container-delete", [name]);
        actionProc.running = true;
    }

    function errorMessage(raw) {
        var text = String(raw || "").trim();
        try { var obj = JSON.parse(text); if (obj && obj.error) return String(obj.error); } catch (e) {}
        return text;
    }

    Process {
        id: statusProc
        command: rootCmd("status")
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.daemon = JSON.parse(this.text).daemon || "unknown"; root.setUp = true; }
                catch (e) { root.daemon = "unknown"; }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                // pkexec exits non-zero when the policy is missing or the prompt is dismissed.
                if (this.text.trim().length > 0) { root.setUp = false; root.daemon = "unknown"; }
            }
        }
    }

    Process {
        id: listProc
        command: rootCmd("containers")
        stdout: StdioCollector {
            onStreamFinished: { try { root.containers = JSON.parse(this.text) || []; } catch (e) { root.containers = []; } }
        }
    }

    Process {
        id: imagesProc
        command: rootCmd("images")
        stdout: StdioCollector {
            onStreamFinished: { try { root.images = JSON.parse(this.text) || []; } catch (e) { root.images = []; } }
        }
    }

    Process {
        id: volumesProc
        command: rootCmd("volumes")
        stdout: StdioCollector {
            onStreamFinished: { try { root.volumes = JSON.parse(this.text) || []; } catch (e) { root.volumes = []; } }
        }
    }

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
            root.refresh();
        }
        stderr: StdioCollector {
            onStreamFinished: { actionProc.errorText = root.errorMessage(this.text); }
        }
    }
}
