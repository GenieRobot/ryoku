pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The Containers page's defaults. Plain values (registry, namespace, user) are kept
// in the app's config directory as a small JSON file. The password is never kept
// here; it goes to ryosecret, and only when the tick is on.
Singleton {
    id: root

    property string registry: "docker.io"
    property string namespace: ""
    property string user: ""
    property bool saveEncrypted: false

    // Password handed to ryosecret over stdin. Nothing else holds it.
    function login(password) {
        if (!root.saveEncrypted) {
            // Use once for the engine login, then drop it.
            loginProc.command = ["sh", "-c", "exec podman login --password-stdin \"$1\"", "ryovm-login", root.registry];
            loginProc.pending = password + "\n";
            loginProc.running = true;
            return;
        }
        storeProc.pending = password + "\n";
        storeProc.command = ["ryosecret", "store", root.registry, root.user];
        storeProc.running = true;
    }

    Process {
        id: storeProc
        property string pending: ""
        onStarted: { write(pending); pending = ""; }
        onExited: (code) => { root.saved(code === 0); }
    }

    Process {
        id: loginProc
        property string pending: ""
        onStarted: { write(pending); pending = ""; }
        onExited: (code) => { root.saved(code === 0); }
    }

    signal saved(bool ok)
}
