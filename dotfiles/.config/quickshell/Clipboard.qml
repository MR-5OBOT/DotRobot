import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "island/components" as Island

// cliphist-backed clipboard history, coloured like the island (black,
// neutral greys, purple accent), 4px corners. Keyboard-driven like the launcher. Toggle: qs ipc call
// clipboard toggle (Super+V). Enter/click copies the entry via wl-copy.
// Backend: `wl-paste --watch cliphist store`, run by the cliphist.service user unit.
PanelWindow {
    id: win

    property bool open: false
    readonly property real drop: open ? card.height : 0  // island drops toasts below the card
    property string query: ""
    property int sel: 0
    property var items: []       // [{ id, raw, image, label, size }]

    readonly property var selected: matches[sel] || null
    // one fixed dir: a per-PID name left every past session's thumbnails in RAM (XDG_RUNTIME_DIR is tmpfs)
    readonly property string cacheDir: (Quickshell.env("XDG_RUNTIME_DIR") || Quickshell.cacheDir) + "/qs-cliphist"
    onSelChanged: list.positionViewAtIndex(sel, ListView.Contain)

    // fresh thumbnail cache each shell session (cliphist ids reset after a wipe)
    Component.onCompleted: Quickshell.execDetached(["sh", "-c", "rm -rf \"$1\" && mkdir -m 700 -p \"$1\"", "_", cacheDir])

    // empty query shows the whole history (a clipboard manager, not a launcher)
    readonly property var matches: {
        const q = query.toLowerCase().trim();
        if (!q)
            return items;
        return items.filter(e => e.label.toLowerCase().includes(q) || e.size.toLowerCase().includes(q));
    }
    onMatchesChanged: if (sel >= matches.length) sel = Math.max(0, matches.length - 1)

    function copy() {
        const e = matches[sel];
        if (!e)
            return;
        // id passed as argv ($1), never interpolated into the shell string
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "_", String(e.id)]);
        win.open = false;
    }

    function remove() {
        const e = matches[sel];
        if (!e)
            return;
        // documented cliphist delete recipe: pipe the exact list line to `delete`
        actor.command = ["sh", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "_", e.raw];
        actor.running = true;
    }

    function wipe() {
        Quickshell.execDetached(["sh", "-c", "rm -f \"$1\"/*", "_", cacheDir]);
        actor.command = ["cliphist", "wipe"];
        actor.running = true;
    }

    onOpenChanged: {
        if (open) {
            query = "";
            sel = 0;
            input.text = "";
            list.positionViewAtBeginning();
            lister.running = true;
            Qt.callLater(() => input.forceActiveFocus());
        }
    }

    visible: open || card.opacity > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: BarState.widgetMask
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    IpcHandler {
        target: "clipboard"
        function toggle(): void { win.open = !win.open; }
    }

    HyprlandFocusGrab {
        active: win.open
        windows: [win].concat(BarState.islandWindows)
        onCleared: win.open = false
    }

    Process {
        id: lister
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                win.items = text.split("\n").filter(l => l.length > 0).map(line => {
                    const tab = line.indexOf("\t");
                    const id = line.slice(0, tab);
                    const preview = line.slice(tab + 1);
                    // [[ binary data 128 KiB png 397x354 ]]
                    const m = preview.match(/^\[\[ binary data ([\d.]+ \w+) (\w+) (\d+x\d+) \]\]$/);
                    if (m)
                        return { id, raw: line, image: true, label: m[2] + " " + m[3].replace("x", "×"), size: m[1] };
                    return { id, raw: line, image: false, label: preview, size: "" };
                });
            }
        }
    }

    // reused for delete + wipe; refresh the list once the mutation exits.
    // ponytail: user-paced clicks won't overlap a running mutation.
    Process {
        id: actor
        onExited: lister.running = true
    }

    MouseArea {  // click-outside catcher
        anchors.fill: parent
        onClicked: win.open = false
    }

    Rectangle {
        id: card
        // top-center notch: hangs flush from the screen edge like the island and
        // slides out of it; NotchEars flare its top corners into the edge
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: Theme.notchRadius
        bottomRightRadius: Theme.notchRadius
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: win.open ? 0 : -height
        width: Math.min(940, win.width - 32)
        height: col.implicitHeight + 2 + Theme.notchEar   // bottom padding clears the rounded corners
        color: Theme.notchBg

        opacity: win.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on anchors.topMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }  // swallow clicks on the card

        Island.NotchEars {
            anchors.top: parent.top
            width: parent.width
        }

        ColumnLayout {
            id: col
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 1 }
            spacing: 0

            RowLayout {  // header: paste icon · search · count · clear
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                Layout.leftMargin: 14
                Layout.rightMargin: 12
                spacing: 10

                Icon { text: "content_paste"; size: 17; color: Theme.dim }

                TextInput {
                    id: input
                    Layout.fillWidth: true
                    focus: true
                    font.family: Theme.font
                    font.pixelSize: 14
                    color: Theme.text
                    clip: true

                    Text {  // placeholder
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text.length === 0
                        text: "Search clipboard"
                        font.family: Theme.font
                        font.pixelSize: 14
                        color: Theme.dim
                    }
                    onTextChanged: { win.query = text; win.sel = 0; list.positionViewAtBeginning(); }
                    Keys.onEscapePressed: win.open = false
                    Keys.onReturnPressed: win.copy()
                    Keys.onEnterPressed: win.copy()
                    Keys.onDownPressed: win.sel = Math.max(0, Math.min(win.sel + 1, win.matches.length - 1))
                    Keys.onUpPressed: win.sel = Math.max(win.sel - 1, 0)
                    Keys.onTabPressed: win.sel = (win.sel + 1) % Math.max(1, win.matches.length)
                    Keys.onBacktabPressed: win.sel = (win.sel - 1 + win.matches.length) % Math.max(1, win.matches.length)
                    Keys.onDeletePressed: win.remove()
                }

                Text {
                    text: sweepMA.containsMouse ? "hold to clear all" : win.matches.length + " / " + win.items.length
                    font.family: Theme.font
                    font.pixelSize: 11
                    color: Theme.dim
                }

                Icon {  // wipe all history: hold to confirm, the island's destructive-gesture rule
                    text: "delete_sweep"
                    size: 18
                    color: sweepMA.containsMouse || sweepHeat.holding ? Theme.notchAccent : Theme.dim
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Rectangle {  // hold progress
                        anchors.left: parent.left
                        anchors.top: parent.bottom
                        anchors.topMargin: 2
                        width: parent.width * sweepHeat.hold
                        height: 2
                        radius: 1
                        color: Theme.notchAccent
                    }

                    Island.HeatHold {
                        id: sweepHeat
                        onConfirmed: win.wipe()
                    }

                    MouseArea {
                        id: sweepMA
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        onPressed: sweepHeat.press()
                        onReleased: sweepHeat.release()
                        onExited: sweepHeat.cancel()
                        onCanceled: sweepHeat.cancel()
                    }
                }
            }

            Rectangle {  // separator
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.border
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(456, win.height - 100)
                spacing: 0

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.preferredWidth: 300
                    Layout.fillHeight: true
                    clip: true
                    // diffed by id so a delete removes one row and keeps the scroll position
                    model: ScriptModel {
                        values: win.matches
                        objectProp: "id"
                        // the view moves its own currentIndex as rows come and go
                        onValuesChanged: list.currentIndex = Qt.binding(() => win.sel)
                    }
                    currentIndex: win.sel
                    ScrollBar.vertical: ScrollBar {}

                    Text {
                        anchors.centerIn: parent
                        visible: win.matches.length === 0
                        text: win.query.trim() ? "No matches" : "Clipboard is empty"
                        font.family: Theme.font
                        font.pixelSize: 13
                        color: Theme.dim
                    }

                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool current: index === win.sel
                        readonly property url imageSource: thumb.source
                        property bool imageFailed: false
                        property string previewText: ""

                        width: list.width
                        height: 46
                        color: current || rowHover.hovered ? Theme.surface : "transparent"

                        Rectangle {
                            width: 3
                            height: parent.height
                            visible: row.current
                            color: Theme.notchAccent
                        }

                        Process {
                            command: ["cliphist", "decode", String(row.modelData.id)]
                            running: win.open && row.current && !row.modelData.image
                            stdout: StdioCollector {
                                onStreamFinished: row.previewText = text
                            }
                        }

                        RowLayout {
                            anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            spacing: 10

                            Rectangle {  // thumbnail and large preview share the decoded image
                                id: thumbBox
                                radius: Theme.radius
                                visible: row.modelData.image
                                implicitWidth: 46
                                implicitHeight: 30
                                color: Theme.surface
                                clip: true

                                readonly property string decodePath: win.cacheDir + "/" + row.modelData.id
                                Image {
                                    id: thumb
                                    anchors.fill: parent
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.height: 60   // downscale; don't load full-res
                                    asynchronous: true
                                    cache: false
                                }
                                // ponytail: decode-on-view; `[ -s ]` skips already-cached ids
                                Process {
                                    id: dec
                                    command: ["sh", "-c", "mkdir -m 700 -p \"$(dirname \"$1\")\"; [ -s \"$1\" ] || cliphist decode \"$2\" > \"$1\"", "_", thumbBox.decodePath, String(row.modelData.id)]
                                    onExited: code => {
                                        row.imageFailed = code !== 0;
                                        if (code === 0) thumb.source = "file://" + thumbBox.decodePath;
                                    }
                                }
                                Component.onCompleted: if (row.modelData.image) dec.running = true;
                            }
                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.label
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: row.current
                                color: row.current ? Theme.bright : Theme.text
                            }
                            Text {  // size, images only
                                visible: row.modelData.size.length > 0
                                text: row.modelData.size
                                font.family: Theme.font
                                font.pixelSize: 11
                                color: row.current ? Theme.bright : Theme.dim
                            }
                            Icon {  // enter hint on the selected row
                                visible: row.current
                                text: "keyboard_return"
                                size: 15
                                color: Theme.bright
                            }
                        }

                        HoverHandler { id: rowHover }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onPositionChanged: win.sel = row.index
                            onClicked: { win.sel = row.index; win.copy(); }
                        }
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    color: Theme.border
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 638
                    Layout.fillHeight: true

                    Image {
                        id: previewImage
                        objectName: "clipboardPreviewImage"
                        anchors { fill: parent; margins: 16 }
                        visible: !!win.selected && win.selected.image
                        source: visible && list.currentItem ? list.currentItem.imageSource : ""
                        fillMode: Image.PreserveAspectFit
                        sourceSize: Qt.size(width * 2, height * 2)
                        asynchronous: true
                        cache: false
                    }

                    Flickable {
                        id: textScroll
                        anchors { fill: parent; margins: 18 }
                        visible: !!win.selected && !win.selected.image
                        contentWidth: width
                        contentHeight: previewText.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar {}

                        Text {
                            id: previewText
                            objectName: "clipboardPreviewText"
                            width: textScroll.width
                            text: textScroll.visible && list.currentItem ? list.currentItem.previewText : ""
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            font.family: Theme.font
                            font.pixelSize: 14
                            color: Theme.text
                            onTextChanged: textScroll.contentY = 0
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !win.selected || (win.selected.image && previewImage.status !== Image.Ready)
                        text: !win.selected ? "Select an entry to preview"
                            : previewImage.status === Image.Error || (list.currentItem && list.currentItem.imageFailed)
                                ? "Preview unavailable" : "Loading image…"
                        font.family: Theme.font
                        font.pixelSize: 13
                        color: Theme.dim
                    }
                }
            }
        }
    }
}
