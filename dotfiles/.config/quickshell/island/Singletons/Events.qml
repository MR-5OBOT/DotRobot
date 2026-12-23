pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Timed calendar reminders, persisted as a plain JSON array beside the session
 * flags (~/.local/state/island/events.json). The in-memory `events` is the
 * source of truth: add/remove mutate it and write the file, which is read back
 * only at startup. The file is deliberately NOT watched — re-reading our own
 * write races the FileView's cached text and dropped the just-added event (it
 * flashed in, then vanished until the next write). The file holds an array
 * of { id, date, time, text } with date as "YYYY-MM-DD" and time as "HH:MM".
 *
 * A bare array is simpler than a JsonAdapter for a growing list: read the text,
 * JSON.parse, mutate the array, JSON.stringify back through setText.
 * shortcut: a corrupt events file resets the list and the next save can overwrite
 * it; preserve unreadable files if the calendar becomes important for regular use.
 *
 * Ids come from a monotonic counter seeded past the highest id already on disk,
 * so every add is uniquely addressable for remove() even within the same minute.
 */
Singleton {
    id: root

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/island"

    property var events: []
    property int nextId: 1

    /**
     * Re-read the file text into `events` and advance the id counter past every
     * id present, so a freshly added event can never collide with one loaded
     * from disk. A FileNotFound or malformed body is treated as an empty list.
     */
    function reloadEvents() {
        var arr = [];
        try {
            var t = file.text();
            if (t && t.trim().length > 0) {
                var parsed = JSON.parse(t);
                if (Array.isArray(parsed))
                    arr = parsed;
            }
        } catch (e) {
            arr = [];
        }
        var maxId = 0;
        for (var i = 0; i < arr.length; i++) {
            var n = Number(arr[i].id);
            if (n > maxId)
                maxId = n;
        }
        root.nextId = maxId + 1;
        root.events = arr;
    }

    function persist() {
        file.setText(JSON.stringify(root.events));
    }

    /** Reminders on `dateStr`, earliest first. */
    function forDate(dateStr) {
        return root.events.filter(function (e) { return e.date === dateStr; })
            // by minutes, not string: the editor accepts "9:30", which sorts after "10:00" as text
            .sort(function (a, b) { return root.minutesOf(a.time) - root.minutesOf(b.time); });
    }

    function hasEvents(dateStr) {
        return root.events.some(function (e) { return e.date === dateStr; });
    }

    /** Append a reminder and persist; reassigns `events` so bindings refresh. */
    function add(dateStr, time, text) {
        root.events = root.events.concat([{ id: root.nextId, date: dateStr, time: time, text: text }]);
        root.nextId += 1;
        root.persist();
    }

    function remove(id) {
        root.events = root.events.filter(function (e) { return e.id !== id; });
        root.persist();
    }

    /**
     * Reminders: when one's time arrives it pops a critical notification, which
     * the island keeps on screen until clicked, and beeps for up to 5s (Notifs
     * cuts the beep via stopBeep() once the toast is dismissed). Fired keys
     * persist in reminded.json, so a restart never repeats one (the key holds the
     * time too: a deleted reminder's id can be used again). One missed while the
     * laptop slept or was off shows late, as "14:50 · 35 min late".
     * shortcut: looks back to yesterday only; widen `days` if older ones matter.
     */
    property var reminded: ({ date: "", keys: [] })

    function minutesOf(hhmm) {
        var p = String(hhmm).split(":");
        return p.length >= 2 ? Number(p[0]) * 60 + Number(p[1]) : -1;
    }

    function checkReminders() {
        var now = new Date();
        var today = Qt.formatDateTime(now, "yyyy-MM-dd");
        var days = [Qt.formatDateTime(new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1), "yyyy-MM-dd"), today];
        var keys = root.reminded.keys.filter(function (k) { return days.some(function (d) { return k.indexOf("@" + d + "T") > 0; }); });
        var changed = root.reminded.date !== today;
        var list = root.forDate(days[0]).concat(root.forDate(today));
        for (var i = 0; i < list.length; i++) {
            var e = list[i];
            var key = e.id + "@" + e.date + "T" + e.time;
            var start = root.minutesOf(e.time);
            if (start < 0 || keys.indexOf(key) >= 0)
                continue;
            var p = e.date.split("-");
            var late = Math.floor((now - new Date(p[0], p[1] - 1, p[2], 0, start)) / 60000);
            if (late < 0)
                continue;
            keys.push(key);
            changed = true;
            // checked every 30s, so up to a minute late is on time
            var note = late < 2 ? "" : " · " + (late < 60 ? late + " min late" : Math.floor(late / 60) + " h late");
            Quickshell.execDetached(["notify-send", "-a", "Reminder", "-u", "critical", "-i", "x-office-calendar",
                "--", e.text, e.time + note]);
            beep.running = true;
        }
        if (changed) {
            root.reminded = { date: today, keys: keys };
            remindedFile.setText(JSON.stringify(root.reminded));
        }
    }

    function stopBeep() {
        beep.running = false;
    }

    Process {
        id: beep
        command: ["timeout", "5", "pw-play", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]
    }

    Component.onCompleted: {
        reloadEvents();
        try {
            var r = JSON.parse(remindedFile.text());
            if (r && typeof r.date === "string" && Array.isArray(r.keys))
                root.reminded = r;
        } catch (e) {}
        checkReminders();
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.checkReminders()
    }

    FileView {
        id: file
        path: root.stateDir + "/events.json"
        blockLoading: true
        printErrors: false

        onLoadFailed: function (error) {
            if (error === FileViewError.FileNotFound)
                file.setText("[]");
        }
    }

    FileView {
        id: remindedFile
        path: root.stateDir + "/reminded.json"
        blockLoading: true
        printErrors: false
    }
}
