import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "island/Singletons" as Island

// New reminder: `qs ipc call reminder toggle` (SUPER+ALT+R). A small box in the middle
// of the screen that asks what, then when, one line each. Saved in the calendar
// (Super+T); the island announces it (Singletons/Events.qml).
PanelWindow {
    id: win

    property bool open: false
    property string what: ""     // the first answer; empty while it is being typed
    property bool bad: false     // the time could not be read

    onOpenChanged: if (open) {
        what = "";
        bad = false;
        input.text = "";
        Qt.callLater(() => input.forceActiveFocus());
    }

    // "20" = in 20 minutes; "14:30" = today, or tomorrow once that has passed. Null if neither.
    function parseTime(text) {
        const now = new Date();
        if (/^[1-9]\d{0,3}$/.test(text))
            return { at: new Date(now.getTime() + text * 60000 + 30000), note: "in " + text + " min" }; // to the nearest minute
        const m = /^([01]?\d|2[0-3]):([0-5]\d)$/.exec(text);
        if (!m)
            return null;
        const at = new Date(now.getFullYear(), now.getMonth(), now.getDate(), m[1], m[2]);
        const passed = at <= now;
        if (passed)
            at.setDate(at.getDate() + 1);
        return { at: at, note: passed ? "tomorrow" : "today" };
    }

    function submit() {
        const text = input.text.trim();
        if (!text)
            return;
        if (!what) {
            what = text;
            input.text = "";
            return;
        }
        const when = parseTime(text);
        if (!when) {
            bad = true;
            input.selectAll();
            return;
        }
        const time = Qt.formatDateTime(when.at, "HH:mm");
        Island.Events.add(Qt.formatDateTime(when.at, "yyyy-MM-dd"), time, what);
        Quickshell.execDetached(["notify-send", "-a", "Reminder", "-i", "x-office-calendar", "--", what, time + " · " + when.note]);
        open = false;
    }

    IpcHandler {
        target: "reminder"
        function toggle(): void { win.open = !win.open; }
    }

    visible: open || card.opacity > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: BarState.widgetMask
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-reminder"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        active: win.open
        windows: [win].concat(BarState.islandWindows)
        onCleared: win.open = false
    }

    MouseArea { anchors.fill: parent; onClicked: win.open = false }  // click-outside

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 340
        height: 56
        radius: 8
        color: Theme.notchBg
        border.width: 1
        border.color: win.bad ? Theme.notchAccent : Theme.border

        opacity: win.open ? 1 : 0
        scale: win.open ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }  // swallow clicks on the card

        RowLayout {
            anchors { fill: parent; leftMargin: 18; rightMargin: 18 }
            spacing: 14

            Icon { text: win.what ? "schedule" : "alarm"; size: 20; color: Theme.notchAccent }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {  // the first answer, while the second is typed
                    Layout.fillWidth: true
                    visible: win.what !== ""
                    text: win.what
                    textFormat: Text.PlainText
                    font.family: Theme.font
                    font.pixelSize: 11
                    color: Theme.dim
                    elide: Text.ElideRight
                }

                TextInput {
                    id: input
                    Layout.fillWidth: true
                    focus: true
                    clip: true
                    font.family: Theme.font
                    font.pixelSize: 15
                    color: Theme.text
                    selectionColor: Theme.notchAccent
                    selectedTextColor: Theme.notchBg
                    onTextEdited: win.bad = false

                    Text {  // placeholder
                        anchors.verticalCenter: parent.verticalCenter
                        visible: input.text.length === 0
                        text: win.what ? "When? 20 (minutes) or 14:30" : "Remember what?"
                        font: input.font
                        color: Theme.dim
                    }

                    Keys.onEscapePressed: win.open = false
                    Keys.onReturnPressed: win.submit()
                    Keys.onEnterPressed: win.submit()
                }
            }
        }
    }
}
