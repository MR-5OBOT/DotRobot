import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "widgets"
import "island/components" as IslandUi

// A small menu hanging from the top edge in the island's style: a header, then
// whatever rows (MenuRow.qml) are put inside. Arrows, Tab and J/K move `sel`,
// Enter emits picked(), Esc or a click outside closes; other keys go to key().
// Shared by PowerProfileMenu and RecordMenu so the two stay identical.
PanelWindow {
    id: win

    property bool open: false
    readonly property real drop: open ? card.height : 0  // island drops toasts below the card
    property string icon: ""
    property string title: ""
    property int count: 0
    property int sel: -1
    default property alias rows: col.data

    signal picked()
    signal key(var event)

    function move(d) {
        if (count > 0)
            sel = (sel + d + count) % count;
    }

    visible: open || card.opacity > 0.01
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    mask: BarState.widgetMask
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    onOpenChanged: if (open) Qt.callLater(() => keySink.forceActiveFocus())

    HyprlandFocusGrab {
        active: win.open
        windows: [win].concat(BarState.islandWindows)
        onCleared: win.open = false
    }

    MouseArea { anchors.fill: parent; onClicked: win.open = false }  // click-outside

    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: win.open ? 0 : -height   // hangs flush from the top edge and slides out of it
        width: 260
        height: col.implicitHeight + 16
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: Theme.notchRadius
        bottomRightRadius: Theme.notchRadius
        color: Theme.notchBg

        opacity: win.open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on anchors.topMargin { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }  // swallow clicks on the card

        IslandUi.NotchEars {
            anchors.top: parent.top
            width: parent.width
        }

        Item {  // key sink — no text input in this menu
            id: keySink
            focus: true
            Keys.onEscapePressed: win.open = false
            Keys.onReturnPressed: win.picked()
            Keys.onEnterPressed: win.picked()
            Keys.onDownPressed: win.move(1)
            Keys.onUpPressed: win.move(-1)
            Keys.onTabPressed: win.move(1)
            Keys.onBacktabPressed: win.move(-1)
            Keys.onPressed: e => {
                if (e.key === Qt.Key_J)
                    win.move(1);
                else if (e.key === Qt.Key_K)
                    win.move(-1);
                else
                    win.key(e);
            }
        }

        ColumnLayout {
            id: col
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 8 }
            spacing: 4

            RowLayout {  // header
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.bottomMargin: 2
                spacing: 8
                Icon { text: win.icon; size: 14; color: ThemeBackend.overlay1 }
                Text {
                    Layout.fillWidth: true
                    text: win.title
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: 11
                    color: ThemeBackend.overlay1
                }
            }

            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.bottomMargin: 4; color: ThemeBackend.surface0 }
        }
    }
}
