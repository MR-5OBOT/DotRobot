import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Wayland
import "island/Singletons" as Island

// Power-profile picker: `qs ipc call powerprofile cycle` (SUPER+ALT+P) opens
// the card on the active profile, and each further
// press moves the highlight on. Nothing switches until you pick — Enter or a
// click applies, Esc cancels. The card is NotchMenu.qml, also opened from the
// island's battery panel.
NotchMenu {
    id: win

    icon: "speed"
    title: "Power profile"
    count: profiles.length
    onPicked: apply()
    WlrLayershell.namespace: "quickshell-powerprofile"

    readonly property var meta: ({
        "power-saver": { icon: "eco", label: "Power saver" },
        "balanced": { icon: "balance", label: "Balanced" },
        "performance": { icon: "bolt", label: "Performance" }
    })

    readonly property var profiles: Island.Battery.profiles     // ids this machine offers, saver -> performance
    readonly property string active: Island.Battery.profile
    readonly property string degraded: Island.Battery.degraded  // why ppd holds performance back, "" if it doesn't

    function cycle() {
        if (!open) {
            sel = Math.max(0, profiles.indexOf(active));   // the first press only opens, on the active profile
            open = true;
        } else {
            move(1);
        }
    }

    function apply() {
        const p = profiles[sel];
        if (p && p !== active)
            Island.Battery.setProfile(p);
        open = false;
    }

    IpcHandler {
        target: "powerprofile"
        function cycle(): void { win.cycle(); }
    }

    Repeater {
        model: win.profiles
        delegate: MenuRow {
            id: row
            required property string modelData
            required property int index

            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight

            icon: win.meta[modelData].icon
            label: win.meta[modelData].label
            // a degraded reason matters more than the active marker
            tag: modelData === "performance" && win.degraded !== "" ? win.degraded : modelData === win.active ? "active" : ""
            selected: index === win.sel
            accent: Theme.notchAccent
            onHoveredChanged: if (hovered) win.sel = row.index
            onClicked: { win.sel = row.index; win.apply(); }
        }
    }
}
