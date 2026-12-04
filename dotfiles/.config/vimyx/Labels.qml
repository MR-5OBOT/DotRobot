import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Click labels over the focused screen, loaded by the Quickshell config.
// vimyx.lua forwards 2 (double click) and letters (a = left click, A = right click, ^a = hover).
Scope {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/vimyx"
    readonly property string letters: "fjdkslaghrueiwoqptyvbnmcxz"
    property ShellScreen screen: null
    property var labels: []
    property string typed: ""
    property int times: 1
    property int button: 272
    property Process scan: null

    function open() {
        if (scan)
            return;
        const monitor = Hyprland.focusedMonitor;
        screen = Quickshell.screens.find(s => s.name === monitor?.name) ?? null;
        if (!screen) {
            close();
            return;
        }
        typed = "";
        times = 1;
        scan = scanner.createObject(root, {output: screen.name, scale: monitor.scale});
        scan.running = true;
    }

    function clear() {
        if (!scan)
            return;
        scan.destroy();
        scan = null;
        labels = [];
    }

    function close() {
        clear();
        Hyprland.dispatch('function() if hl.get_current_submap() == "vimyx" then hl.dispatch(hl.dsp.submap("reset")) end end');
    }

    function show(boxes) {
        // shortcut: two letters make 676 labels, the smallest things after that get none; add a third letter if that bites.
        labels = boxes.trim().split("\n").filter(Boolean).slice(0, letters.length ** 2).map((line, i) => {
            const [x, y, w, h] = line.split(" ").map(n => n / scan.scale);
            return {
                text: letters[i % 26] + letters[Math.floor(i / 26)],
                top: y,
                x: x + Math.min(w / 2, 12),
                y: y + h / 2
            };
        });
        if (!labels.length)
            close();
        else if (typed)
            selectLabel();
    }

    function type(key) {
        if (!scan || typed.length === 2)
            return;
        if (key === "2") {
            times = 2;
            return;
        }
        typed += key.slice(-1).toLowerCase();
        button = key[0] === "^" ? 0 : key === key.toLowerCase() ? 272 : 273;
        if (labels.length)
            selectLabel();
    }

    function selectLabel() {
        if (typed.length < 2 && labels.some(l => l.text.startsWith(typed)))
            return;
        const label = labels.find(l => l.text === typed);
        close();
        if (!label)
            return;
        const all = Quickshell.screens;
        const left = Math.min(...all.map(s => s.x)), top = Math.min(...all.map(s => s.y));
        const right = Math.max(...all.map(s => s.x + s.width)), bottom = Math.max(...all.map(s => s.y + s.height));
        const numbers = [screen.x + label.x - left, screen.y + label.y - top, right - left, bottom - top, button, times];
        Quickshell.execDetached([dir + "/click", ...numbers.map(n => String(Math.round(n)))]);
    }

    IpcHandler {
        target: "vimyx"
        function open(): void { Hyprland.dispatch('hl.dsp.submap("vimyx")'); }
        function close(): void { root.close(); }
    }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() { if (root.scan) root.close(); }
        function onFocusedMonitorChanged() { if (root.scan) root.close(); }
        function onFocusedWorkspaceChanged() { if (root.scan) root.close(); }
        function onRawEvent(event) {
            if (event.name === "submap") {
                if (event.data === "vimyx")
                    root.open();
                else
                    root.clear();
                return;
            }
            if (root.scan && ["monitorremoved", "configreloaded", "fullscreen", "activespecial"].includes(event.name)) {
                root.close();
                return;
            }
            if (event.name !== "custom")
                return;
            const [app, key] = event.data.split(" ");
            if (app !== "vimyx")
                return;
            if (key === "open")
                Hyprland.dispatch('hl.dsp.submap("vimyx")'); // older launcher configs
            else if (key === "2" || /^([a-zA-Z]|\^[a-z])$/.test(key ?? ""))
                root.type(key);
        }
    }

    Component {
        id: scanner
        Process {
            id: job
            required property string output
            required property real scale
            command: ["sh", "-c", 'grim -s "$2" -t ppm -o "$0" - | "$1/detect" "$2"', output, root.dir, scale]
            stdout: StdioCollector {
                onStreamFinished: if (root.scan === job) root.show(text)
            }
        }
    }

    PanelWindow {
        visible: root.labels.length > 0
        screen: root.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "vimyx"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None // taking the keyboard would close an open menu

        Repeater {
            model: root.labels
            Rectangle { // Brovim's link hints, a bit smaller so they don't cover each other in dense text
                required property var modelData
                visible: modelData.text.startsWith(root.typed)
                x: Math.max(0, Math.min(root.screen.width - width, modelData.x - width / 2))
                y: Math.max(0, modelData.top - 8)
                width: label.implicitWidth + 4
                height: 15
                radius: 3
                color: "#68039b"
                Text {
                    id: label
                    anchors.centerIn: parent
                    textFormat: Text.StyledText
                    text: `<font color="#d4ac3a">${root.typed}</font>${parent.modelData.text.slice(root.typed.length)}`
                    color: "white"
                    font { family: "Helvetica"; pixelSize: 10; bold: true; capitalization: Font.AllUppercase }
                }
            }
        }
    }
}
