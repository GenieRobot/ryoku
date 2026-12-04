pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Ryoku.Ui
import Ryoku.Ui.Singletons
import "Singletons"

// The Containers dashboard (Ctrl+1 is the desktop dashboard; this is the
// containers status view, reached from the Containers page): counts for each kind
// on the left, and live CPU and memory bars for the running containers on the right.
// Numbers come from ryopod stats, refreshed on engine events.
Item {
    id: dash

    property bool active: false

    readonly property int stopped: {
        var n = 0;
        for (var i = 0; i < Podman.containers.length; i++)
            if (Podman.containers[i].state !== "running") n++;
        return n;
    }

    Column {
        id: counts
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        anchors.leftMargin: Tokens.s6; anchors.topMargin: Tokens.s5
        width: Math.min(280, parent.width * 0.32)
        spacing: Tokens.s4

        Text { text: I18n.tr("STATUS"); color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 10; font.letterSpacing: 1.2 }
        Repeater {
            model: [
                { label: I18n.tr("Running"), value: Podman.runningCount },
                { label: I18n.tr("Stopped"), value: dash.stopped },
                { label: I18n.tr("Images"), value: Podman.images.length },
                { label: I18n.tr("Volumes"), value: Podman.volumes.length },
                { label: I18n.tr("Pods"), value: Podman.pods.length }
            ]
            delegate: Row {
                required property var modelData
                width: counts.width
                Text { width: parent.width * 0.6; text: modelData.label; color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 13 }
                Text { width: parent.width * 0.4; horizontalAlignment: Text.AlignRight; text: String(modelData.value); color: Tokens.ink; font.family: Tokens.mono; font.pixelSize: 13 }
            }
        }
    }

    Flickable {
        id: meters
        anchors { left: counts.right; leftMargin: Tokens.s5; right: parent.right; top: parent.top; bottom: parent.bottom }
        anchors.rightMargin: Tokens.s6; anchors.topMargin: Tokens.s5
        contentWidth: width
        contentHeight: meterCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollRail { policy: ScrollBar.AsNeeded }

        Column {
            id: meterCol
            width: meters.width
            spacing: Tokens.s4

            Text { text: I18n.tr("RUNNING CONTAINERS"); color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 10; font.letterSpacing: 1.2 }
            Text {
                visible: Podman.stats.length === 0
                text: I18n.tr("No container is running.")
                color: Tokens.inkMuted; font.family: Tokens.ui; font.pixelSize: 13
            }
            Repeater {
                model: Podman.stats
                delegate: Column {
                    id: meter
                    required property var modelData
                    width: meterCol.width
                    spacing: Tokens.s2

                    Text { text: meter.modelData.name; color: Tokens.ink; font.family: Tokens.ui; font.pixelSize: 13; font.weight: Font.Medium }
                    Text {
                        text: "CPU " + meter.modelData.cpu.toFixed(1) + " %"
                        color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 11
                    }
                    Rectangle {
                        width: parent.width; height: 4
                        color: "transparent"; border.width: Tokens.border; border.color: Tokens.line
                        Rectangle { width: parent.width * Math.min(1, meter.modelData.cpu / 100); height: parent.height; color: Tokens.ink }
                    }
                    Text {
                        text: "MEM " + dash.human(meter.modelData.mem_used) + " / " + dash.human(meter.modelData.mem_limit)
                        color: Tokens.inkMuted; font.family: Tokens.mono; font.pixelSize: 11
                    }
                    Rectangle {
                        width: parent.width; height: 4
                        color: "transparent"; border.width: Tokens.border; border.color: Tokens.line
                        Rectangle { width: parent.width * Math.min(1, meter.modelData.mem_percent / 100); height: parent.height; color: Tokens.ink }
                    }
                }
            }
        }
    }

    function human(bytes) {
        var v = Number(bytes) || 0;
        var units = ["B", "KB", "MB", "GB", "TB"];
        var i = 0;
        while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
        return (v >= 100 ? v.toFixed(0) : v.toFixed(1)) + " " + units[i];
    }
}
