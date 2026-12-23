import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "island/Singletons" as Island

// Screen recording menu. Super+R stops a running recording, and opens this
// (`qs ipc call record toggle`) when there is none. record.sh does the work,
// detached, so a bar restart does not end the recording.
NotchMenu {
    id: win

    icon: "videocam"
    title: "Record"
    count: 3
    onPicked: pick(sel)
    onKey: e => {
        const i = [Qt.Key_A, Qt.Key_S, Qt.Key_M].indexOf(e.key);
        if (i >= 0)
            pick(i);
    }
    WlrLayershell.namespace: "quickshell-record"

    function pick(i) {
        if (i === 2) {
            Island.Flags.recordMic = !Island.Flags.recordMic;
            return;
        }
        open = false;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/controls/record.sh",
            i === 0 ? "area" : screen.name, String(Island.Flags.recordMic), String(Theme.notchAccent)]);
    }

    IpcHandler {
        target: "record"
        function toggle(): void {
            win.sel = 0;
            win.open = !win.open;
        }
    }

    Repeater {
        model: [
            { icon: "crop", label: "Area", tag: "A" },
            { icon: "desktop_windows", label: "Whole screen", tag: "S" },
            { icon: Island.Flags.recordMic ? "mic" : "mic_off", label: "Microphone", tag: (Island.Flags.recordMic ? "on" : "off") + " · M" }
        ]
        delegate: MenuRow {
            required property var modelData
            required property int index

            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight

            icon: modelData.icon
            label: modelData.label
            tag: modelData.tag
            selected: index === win.sel
            accent: Theme.notchAccent
            onHoveredChanged: if (hovered) win.sel = index
            onClicked: win.pick(index)
        }
    }
}
