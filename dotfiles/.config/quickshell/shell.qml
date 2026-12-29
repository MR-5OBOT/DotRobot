//@ pragma UseQApplication
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "island" as IslandShell
import "island/Singletons" as Island

// The whole desktop shell in one qs process. Run with:  qs
ShellRoot {
    id: root
    settings.watchFiles: true

    // Top-edge island bar: notch, panels, notifications, OSD (island/).
    // Toasts and OSD flashes drop below whichever notch card is open; the big
    // wallpaper panel sits on a lower layer and gets them on top instead.
    // Wi-Fi is nm-applet's tray icon (Home's tray); the radio panel is gone.
    IslandShell.Island {
        id: island
        onRequestNotifications: monitor => notifications.toggle(monitor)
        onRequestPowerProfile: powerProfile.cycle()
        widgetDrops: {
            const drops = {};
            for (const widget of [launcher, clipboard, calc, powerProfile, keymaps, record]) {
                if (widget.drop > 0 && widget.screen)
                    drops[widget.screen.name] = Math.max(drops[widget.screen.name] || 0, widget.drop);
            }
            return drops;
        }
    }
    Binding { target: BarState; property: "islandWindows"; value: island.windows }
    Binding { target: BarState; property: "toastHole"; value: island.toastHole }
    NotificationCenter { id: notifications }

    // Widgets the island opens, drawn as top-edge notches in the same style.
    Launcher { id: launcher }                  // qs ipc call launcher toggle
    Clipboard { id: clipboard }                // qs ipc call clipboard toggle
    WallpaperPanel { id: wallpicker }          // qs ipc call wallpicker toggle
    Calculator { id: calc }                    // qs ipc call calc toggle
    PowerProfileMenu { id: powerProfile }      // qs ipc call powerprofile cycle
    Keymaps { id: keymaps }                    // qs ipc call keymaps toggle
    Reminder { id: reminder }                  // qs ipc call reminder toggle
    RecordMenu { id: record }                  // qs ipc call record toggle
    LazyLoader { source: Quickshell.env("HOME") + "/.config/vimyx/Labels.qml"; active: true } // Receives vimyx commands and draws hints

    // One panel at a time: opening any widget closes the island's open surface
    // (the dashboard etc.) and every other widget; opening an island surface
    // closes the widgets.
    readonly property var widgets: [notifications, launcher, clipboard, wallpicker, calc, powerProfile, keymaps, reminder, record]

    function closeWidget(w) {
        if (!w.open)
            return;
        if (w === launcher)
            BarState.launcherOpen = false;   // these two keep their state in BarState
        else if (w === calc)
            BarState.calcOpen = false;
        else
            w.open = false;
    }

    function closeWidgets(except) {
        for (const w of widgets) {
            if (w !== except)
                closeWidget(w);
        }
    }

    Instantiator {
        model: root.widgets
        delegate: Connections {
            required property var modelData
            target: modelData
            function onOpenChanged() {
                if (!modelData.open)
                    return;
                if (modelData !== notifications)
                    modelData.screen = Island.Monitors.focusedScreen;
                island.close();
                root.closeWidgets(modelData);
            }
        }
    }

    Connections {
        target: island
        function onOpenSurfaceChanged() {
            if (island.openSurface.length > 0)
                root.closeWidgets(null);
        }
    }

    // Switching workspace (or moving focus to another monitor's workspace) closes
    // any open widget or island panel so it does not linger over the new workspace.
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "workspace" || event.name === "workspacev2"
                || event.name === "activespecial" || event.name === "activespecialv2") {
                island.close();
                root.closeWidgets(null);
            } else if (event.name === "focusedmon" || event.name === "focusedmonv2") {
                const mon = event.data.split(",")[0];
                if (island.openMon && island.openMon !== mon)
                    island.close();
                if (island.peekMon && island.peekMon !== mon)
                    island.peekMon = "";
                for (const w of root.widgets) {
                    if (w.open && (!w.screen || w.screen.name !== mon))
                        root.closeWidget(w);
                }
            }
        }
    }
}
