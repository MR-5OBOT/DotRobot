pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import "../Singletons"

/**
 * World clock under the calendar: one row per city with its time, how far it is
 * from here, and a bar of its 24 hours with the daylight lit and a dot at now.
 * Dragging a bar moves every clock (and the calendar's big one, through `shown`)
 * to that time; 3 seconds after letting go they return to now.
 *
 * QML has no time zone support, so `date` gives each city's UTC offset on open.
 * shortcut: a drag across a summer-time change keeps today's offset.
 */
Column {
    id: root

    /** The cities, top to bottom. `zone` is a name from /usr/share/zoneinfo. */
    readonly property var cities: [
        { name: "Morocco", zone: "Africa/Casablanca", lat: 33.57, lon: -7.59 },
        { name: "New York", zone: "America/New_York", lat: 40.71, lon: -74.01 },
        { name: "Dubai", zone: "Asia/Dubai", lat: 25.20, lon: 55.27 }
    ]

    property real s: 1
    property bool active: false
    property date now

    /** Minutes the clocks are moved by while a bar is dragged; 0 is now. */
    property int shift: 0
    readonly property date shown: new Date(now.getTime() + shift * 60000)

    /** Minutes ahead of UTC per city, empty until the probe answers. */
    property var offsets: []

    onActiveChanged: if (!active) shift = 0

    Process {
        running: root.active
        command: ["sh", "-c", "for z; do TZ=$z date +%z; done", "_"].concat(root.cities.map(c => c.zone))
        stdout: StdioCollector {
            onStreamFinished: root.offsets = text.trim().split("\n").map(z =>
                (z[0] === "-" ? -1 : 1) * (Number(z.slice(1, 3)) * 60 + Number(z.slice(3, 5))))
        }
    }

    Timer {
        id: back
        interval: 3000
        onTriggered: root.shift = 0
    }

    function span(minutes) {
        const h = Math.floor(minutes / 60), m = minutes % 60;
        return (h ? h + "h" : "") + (h && m ? " " : "") + (m ? m + "m" : "");
    }

    /** Sunrise and sunset in minutes of the city's day, right to a few minutes. `day` is read in UTC. */
    function sun(city, day, offset) {
        const rad = Math.PI / 180;
        const n = (Date.UTC(day.getUTCFullYear(), day.getUTCMonth(), day.getUTCDate()) - Date.UTC(day.getUTCFullYear(), 0, 0)) / 86400000;
        const b = 2 * Math.PI * (n - 81) / 364;
        const noon = 720 - 4 * city.lon + offset - (9.87 * Math.sin(2 * b) - 7.53 * Math.cos(b) - 1.5 * Math.sin(b));
        const tilt = -23.44 * rad * Math.cos(2 * Math.PI * (n + 10) / 365);
        const cosH = (Math.sin(-0.833 * rad) - Math.sin(city.lat * rad) * Math.sin(tilt)) / (Math.cos(city.lat * rad) * Math.cos(tilt));
        const half = 4 * Math.acos(Math.max(-1, Math.min(1, cosH))) / rad;
        return { rise: Math.max(0, noon - half), set: Math.min(1440, noon + half) };
    }

    Repeater {
        model: root.cities

        Item {
            id: row
            required property int index
            required property var modelData

            readonly property bool ready: root.offsets.length > index
            readonly property int offset: ready ? root.offsets[index] : 0
            /** The city's wall clock, read with the UTC getters. */
            readonly property date local: new Date(root.shown.getTime() + offset * 60000)
            readonly property int minute: local.getUTCHours() * 60 + local.getUTCMinutes()
            readonly property int ahead: offset + root.shown.getTimezoneOffset()
            readonly property bool otherDay: local.getUTCDate() !== root.shown.getDate()
            readonly property var light: root.sun(modelData, local, offset)
            readonly property bool day: minute >= light.rise && minute < light.set

            width: root.width
            height: 37 * root.s
            opacity: ready ? 1 : 0

            Text {
                id: name
                y: 6 * root.s
                text: row.modelData.name
                color: Theme.cream
                font.family: Theme.font
                font.pixelSize: 12.5 * root.s
                font.weight: Font.DemiBold
            }
            Text {
                anchors.left: name.right
                anchors.leftMargin: 8 * root.s
                anchors.baseline: name.baseline
                text: (row.ahead === 0 ? "same time" : root.span(Math.abs(row.ahead)) + (row.ahead < 0 ? " behind" : " ahead"))
                    + (row.otherDay ? " · " + Qt.locale("en_US").standaloneDayName(row.local.getUTCDay(), Locale.LongFormat) : "")
                color: row.otherDay ? Theme.vermLit : Theme.dim
                font.family: Theme.font
                font.pixelSize: 9.5 * root.s
                font.weight: Font.Medium
            }
            Text {
                anchors.right: parent.right
                anchors.baseline: name.baseline
                text: Math.floor(row.minute / 60).toString().padStart(2, "0") + ":" + (row.minute % 60).toString().padStart(2, "0")
                color: row.day ? Theme.bright : Theme.subtle
                font.family: Theme.font
                font.pixelSize: 17 * root.s
                font.features: { "tnum": 1 }
            }

            Rectangle {
                id: track
                y: 29 * root.s
                width: parent.width
                height: 3 * root.s
                radius: height / 2
                color: Theme.hair

                Rectangle {
                    x: parent.width * row.light.rise / 1440
                    width: parent.width * (row.light.set - row.light.rise) / 1440
                    height: parent.height
                    radius: height / 2
                    color: Theme.vermLit
                    opacity: row.day ? 0.9 : 0.4
                }
                Rectangle {
                    x: parent.width * row.minute / 1440 - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 11 * root.s
                    height: width
                    radius: width / 2
                    color: row.day ? Theme.bright : Theme.dim
                    border.width: 2 * root.s
                    border.color: Theme.cardTop
                }
            }

            MouseArea {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: track.verticalCenter
                height: 16 * root.s
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                /** Moves the clocks to the pointer's time in this city, in quarter hours, the short way round. */
                function scrub(x) {
                    back.stop();
                    const target = Math.max(0, Math.min(95, Math.round(x / width * 96))) * 15;
                    const d = target - (row.minute - root.shift);
                    root.shift = d - 1440 * Math.round(d / 1440);
                }
                onPressed: m => scrub(m.x)
                onPositionChanged: m => scrub(m.x)
                onReleased: back.restart()
                onCanceled: back.restart()
            }
        }
    }
}
