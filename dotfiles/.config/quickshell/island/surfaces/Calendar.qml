pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import "../Singletons"
import "../components"

/**
 * Calendar surface: the month grid and a reminder editor that grows out to the
 * right when a day is picked.
 *
 * A clock header (time, weekday, date, quarter) sits on top; Super+T opens here.
 * The world clock sits under the grid; dragging one of its bars moves the header too.
 * The centre is the month grid (header with month/year and prev/next nav, weekday
 * row, day cells sized to exactly the rows the month needs). Today keeps its warm
 * frame and the Ame ring; a day that holds a stored event marks its number warm
 * with a small ember dot. To the right, selecting a day slides open an editor
 * listing that day's reminders with a delete tap and an add form (title, time).
 *
 * The date math (offset/monthLen/rows/today/shiftMonth/resetToday) is unchanged;
 * the grid is wrapped, not rewritten. implicitWidth sums the visible panels so the
 * pill morphs wider as the editor opens; implicitHeight still drives the height
 * down to the live row count. View date resets to the real today on every open,
 * and Ame keeps targeting today via ameForm/amePoint.
 */
PillSurface {
    id: root

    mTop: 16
    mLeft: 18
    mRight: 18
    mBottom: 16

    readonly property var loc: Qt.locale("en_US")

    /** Set by the pill from its clock, which also re-reads the time on wake. */
    property date today
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()

    readonly property int offset: firstWeekdayOffset(viewYear, viewMonth)
    readonly property int monthLen: daysInMonth(viewYear, viewMonth)
    readonly property int rows: Math.ceil((offset + monthLen) / 7)

    readonly property real cellH: 24 * s
    readonly property real rowGap: 2 * s

    readonly property real gridW: 340 * s
    readonly property real editorW: 196 * s
    readonly property real gutter: 16 * s

    readonly property bool editorShown: selectedDate.length > 0

    /** The picked day as zero-padded "YYYY-MM-DD", "" for none. */
    property string selectedDate: ""

    /** "ddd d MMM" for a day key. */
    function fmtDay(key) {
        var p = key.split("-");
        return loc.toString(new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2])), "ddd d MMM");
    }

    readonly property real gridHeight: grid.y + rows * cellH + (rows - 1) * rowGap

    /** The editor adds its column plus a divider gutter only when visible. */
    implicitWidth: gridW + gutter
        + (editorShown ? editorW + gutter : 0)

    readonly property real paneHeight: worldClock.y + worldClock.implicitHeight
    implicitHeight: editorShown ? Math.max(paneHeight, edCol.implicitHeight) : paneHeight

    readonly property bool todayVisible: viewMonth === today.getMonth()
        && viewYear === today.getFullYear()

    /**
     * Ame is the focus cursor: it rings the picked day, or today when this month
     * is in view with nothing picked. Browsing another month with nothing picked
     * leaves no focus, so the bead parks as a soul ember at the month label
     * (mirroring Sysmon) rather than floating over a
     * random date cell — which is what read as Ame jumping somewhere random.
     */
    readonly property bool selectedInView: selectedDate.length > 0
        && Number(selectedDate.split("-")[1]) === viewMonth + 1
        && Number(selectedDate.split("-")[0]) === viewYear
    readonly property int focusDay: selectedInView
        ? Number(selectedDate.split("-")[2])
        : (todayVisible ? today.getDate() : 0)
    readonly property bool focused: focusDay > 0
    readonly property int focusIndex: offset + focusDay - 1
    readonly property real cellW: grid.width / 7
    readonly property real focusX: gridPane.x + grid.x + (focusIndex % 7 + 0.5) * cellW
    readonly property real focusY: gridPane.y + grid.y + (Math.floor(focusIndex / 7) + 0.5) * (cellH + rowGap) - rowGap / 2

    readonly property point soulPoint: {
        void width;
        void height;
        return monthLabel.mapToItem(root, -8 * s, monthLabel.height / 2);
    }

    ameForm: focused ? "ring" : "soul"
    amePoint: focused ? Qt.point(focusX, focusY) : soulPoint

    function firstWeekdayOffset(year, month) {
        var d = new Date(year, month, 1).getDay();
        return (d + 6) % 7;
    }

    function daysInMonth(year, month) {
        return new Date(year, month + 1, 0).getDate();
    }

    function isToday(day) {
        return day === today.getDate()
            && viewMonth === today.getMonth()
            && viewYear === today.getFullYear();
    }

    /** "YYYY-MM-DD" for a day number in the viewed month, zero-padded for keys. */
    function dateKey(day) {
        var m = viewMonth + 1;
        var mm = m < 10 ? "0" + m : "" + m;
        var dd = day < 10 ? "0" + day : "" + day;
        return viewYear + "-" + mm + "-" + dd;
    }

    function shiftMonth(delta) {
        var m = viewMonth + delta;
        var y = viewYear;
        while (m < 0) { m += 12; y -= 1; }
        while (m > 11) { m -= 12; y += 1; }
        viewMonth = m;
        viewYear = y;
        selectedDate = "";
    }

    function resetToday() {
        viewYear = today.getFullYear();
        viewMonth = today.getMonth();
        selectedDate = "";
    }

    /** Picks a day; clicking the picked day again closes the editor. */
    function selectDay(day) {
        var key = dateKey(day);
        selectedDate = selectedDate === key ? "" : key;
    }

    onActiveChanged: if (active) resetToday()

    Item {
        id: gridPane
        anchors.left: parent.left
        anchors.leftMargin: root.gutter / 2
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.gridW

        // Clock header: time left, weekday / date / quarter right.
        Item {
            id: clock
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.max(timeLabel.height, dateCol.height)

            Text {
                id: timeLabel
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                text: root.loc.toString(worldClock.shown, "HH:mm")
                color: worldClock.shift ? Theme.vermLit : Theme.bright
                font.family: Theme.font
                font.pixelSize: 43 * root.s
                font.weight: Font.Light
            }

            Column {
                id: dateCol
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3 * root.s
                spacing: 2 * root.s

                Text {
                    anchors.right: parent.right
                    text: root.loc.toString(worldClock.shown, "dddd")
                    color: Theme.vermLit
                    font.family: Theme.font
                    font.pixelSize: 9 * root.s
                    font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 1.0 * root.s
                }
                Text {
                    anchors.right: parent.right
                    text: root.loc.toString(worldClock.shown, "d MMMM yyyy")
                    color: Theme.cream
                    font.family: Theme.font
                    font.pixelSize: 12 * root.s
                    font.weight: Font.Medium
                }
                Text {
                    anchors.right: parent.right
                    text: worldClock.shift ? (worldClock.shift < 0 ? "−" : "+") + worldClock.span(Math.abs(worldClock.shift))
                        : "Q" + (Math.floor(root.today.getMonth() / 3) + 1)
                    color: worldClock.shift ? Theme.vermLit : Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 9 * root.s
                }
            }
        }

        Rectangle {
            id: clockDivider
            anchors.top: clock.bottom
            anchors.topMargin: 12 * root.s
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.hair
        }

        Item {
            id: header
            anchors.top: clockDivider.bottom
            anchors.topMargin: 10 * root.s
            anchors.left: parent.left
            anchors.right: parent.right
            height: 24 * root.s

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8 * root.s

                Text {
                    id: monthLabel
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.loc.standaloneMonthName(root.viewMonth, Locale.LongFormat)
                        + " " + root.viewYear
                    color: Theme.subtle
                    font.family: Theme.font
                    font.pixelSize: 11 * root.s
                    font.weight: Font.DemiBold
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: 1.0 * root.s
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2 * root.s

                Repeater {
                    model: [-1, 1]

                    Rectangle {
                        id: nav
                        required property int modelData
                        width: 22 * root.s
                        height: 22 * root.s
                        radius: Motion.rSmall * root.s
                        color: navArea.containsMouse ? Theme.frameBg : "transparent"
                        border.width: navArea.containsMouse ? 1 : 0
                        border.color: Theme.frameBorder

                        GlyphIcon {
                            anchors.centerIn: parent
                            width: 16 * root.s
                            height: 16 * root.s
                            name: nav.modelData < 0 ? "chevron-left" : "chevron-right"
                            color: navArea.containsMouse ? Theme.cream : Theme.iconDim
                            stroke: 1.8
                        }

                        MouseArea {
                            id: navArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.shiftMonth(nav.modelData)
                        }
                    }
                }
            }
        }

        Rectangle {
            id: divider
            anchors.top: header.bottom
            anchors.topMargin: 9 * root.s
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Theme.hair
        }

        Row {
            id: weekdays
            anchors.top: divider.bottom
            anchors.topMargin: 8 * root.s
            anchors.left: parent.left
            anchors.right: parent.right

            Repeater {
                model: 7

                Item {
                    id: wd
                    required property int index
                    readonly property bool weekend: index >= 5
                    width: weekdays.width / 7
                    height: 16 * root.s

                    Text {
                        anchors.centerIn: parent
                        text: root.loc.standaloneDayName((wd.index + 1) % 7, Locale.NarrowFormat)
                        color: wd.weekend ? Theme.faint : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9 * root.s
                        font.weight: Font.Medium
                        font.letterSpacing: 0.5 * root.s
                    }
                }
            }
        }

        Grid {
            id: grid
            y: weekdays.y + weekdays.height + 4 * root.s
            anchors.left: parent.left
            anchors.right: parent.right
            columns: 7
            rowSpacing: root.rowGap
            columnSpacing: 0

            Repeater {
                model: root.rows * 7

                Item {
                    id: cell
                    required property int index
                    readonly property int weekday: index % 7
                    readonly property bool weekend: weekday >= 5
                    width: grid.width / 7
                    height: root.cellH

                    readonly property int dayNum: index - root.offset + 1
                    readonly property bool inMonth: dayNum >= 1 && dayNum <= root.monthLen
                    readonly property bool current: inMonth && root.isToday(dayNum)
                    readonly property string dayKey: inMonth ? root.dateKey(dayNum) : ""
                    readonly property bool hasEvent: inMonth && Events.hasEvents(cell.dayKey)
                    readonly property bool sel: inMonth && cell.dayKey === root.selectedDate
                    readonly property int ghostNum: dayNum < 1
                        ? root.daysInMonth(root.viewYear, root.viewMonth - 1) + dayNum
                        : dayNum - root.monthLen

                    Rectangle {
                        anchors.centerIn: parent
                        width: 22 * root.s
                        height: 22 * root.s
                        radius: Motion.rSmall * root.s
                        color: cellArea.containsMouse && cell.inMonth && !cell.current
                            ? Qt.rgba(0.94, 0.88, 0.84, 0.04) : "transparent"
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 24 * root.s
                        height: 24 * root.s
                        radius: Motion.rSmall * root.s
                        visible: cell.current || cell.sel
                        color: cell.sel && !cell.current ? Qt.alpha(Theme.vermLit, 0.12) : Theme.frameBg
                        border.width: 1
                        border.color: cell.sel ? Qt.alpha(Theme.vermLit, 0.55) : Theme.frameBorder
                    }

                    Text {
                        anchors.centerIn: parent
                        text: cell.inMonth ? cell.dayNum : cell.ghostNum
                        color: cell.inMonth
                            ? (cell.current ? Theme.todayWarm
                                : (cell.hasEvent ? Theme.flameGlow
                                    : (cell.weekend ? Theme.subtle : Theme.cream)))
                            : Theme.ghost
                        opacity: cell.inMonth && !cell.current && !cell.weekend && !cell.hasEvent ? 0.85 : 1.0
                        font.family: Theme.font
                        font.pixelSize: 11 * root.s
                        font.weight: cell.current || cell.hasEvent ? Font.DemiBold : Font.Normal
                        font.features: { "tnum": 1 }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.verticalCenter
                        anchors.topMargin: 9 * root.s
                        visible: cell.hasEvent && !cell.current
                        width: 3 * root.s
                        height: 3 * root.s
                        radius: width / 2
                        color: Theme.flameGlow
                    }

                    MouseArea {
                        id: cellArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: cell.inMonth
                        cursorShape: cell.inMonth ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: if (cell.inMonth) root.selectDay(cell.dayNum)
                    }
                }
            }
        }

        MouseArea {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: grid.bottom
            anchors.bottom: parent.bottom
            enabled: root.editorShown
            onClicked: root.selectedDate = ""
        }

        Rectangle {
            y: root.gridHeight + 8 * root.s
            width: parent.width
            height: 1
            color: Theme.hair
        }

        WorldClock {
            id: worldClock
            y: root.gridHeight + 12 * root.s
            width: parent.width
            s: root.s
            now: root.today
            active: root.active
        }
    }

    Rectangle {
        id: editorSeam
        anchors.left: gridPane.right
        anchors.leftMargin: root.gutter / 2
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.hair
        visible: root.editorShown
        opacity: editor.opacity
    }

    Item {
        id: editor
        anchors.left: gridPane.right
        anchors.leftMargin: root.gutter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.editorShown ? root.editorW : 0
        clip: true
        visible: width > 1
        opacity: root.editorShown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.standard; easing.type: Motion.easeStandard } }

        /** Reminders on the picked day, empty until a day is picked. */
        readonly property var dayEvents: root.editorShown ? Events.forDate(root.selectedDate) : []

        function clearForm() {
            titleField.text = "";
            timeField.text = "";
        }

        /** Adds the reminder; without a title and a real time it marks what is missing or wrong. */
        function commit() {
            if (!addBtn.armed) {
                var bad = titleField.text.trim().length > 0 ? timeField : titleField;
                bad.forceActiveFocus();
                bad.selectAll();
                return;
            }
            Events.add(root.selectedDate, timeField.text.trim(), titleField.text.trim());
            clearForm();
            titleField.forceActiveFocus();
        }

        onWidthChanged: if (width < 1) clearForm()

        Column {
            id: edCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 8 * root.s

            Text {
                width: parent.width
                text: root.editorShown ? root.fmtDay(root.selectedDate) : ""
                color: Theme.cream
                font.family: Theme.font
                font.pixelSize: 12 * root.s
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 0.8 * root.s
                elide: Text.ElideRight
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hair
            }

            /** Capped so a day stacked with events scrolls instead of growing the surface. */
            Item {
                width: parent.width
                height: edFlick.height

                Flickable {
                    id: edFlick
                    width: parent.width
                    height: Math.min(edList.implicitHeight, 230 * root.s)
                    contentHeight: edList.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    onContentHeightChanged: returnToBounds()

                    Column {
                        id: edList
                        width: edFlick.width
                        spacing: 4 * root.s

                        Text {
                            visible: editor.dayEvents.length === 0
                            text: "Nothing yet"
                            color: Theme.faint
                            font.family: Theme.font
                            font.pixelSize: 11 * root.s
                            font.weight: Font.Medium
                            font.italic: true
                        }

                        Repeater {
                            model: editor.dayEvents

                            Rectangle {
                                id: evRow
                                required property var modelData
                                width: edList.width
                                height: evBody.implicitHeight + 12 * root.s
                                radius: Motion.rSmall * root.s
                                color: evArea.hovered ? Theme.frameBg : "transparent"

                                HoverHandler { id: evArea }

                                Column {
                                    id: evBody
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8 * root.s
                                    anchors.right: evDel.left
                                    anchors.rightMargin: 6 * root.s
                                    anchors.top: parent.top
                                    anchors.topMargin: 6 * root.s
                                    spacing: 2 * root.s

                                    Text {
                                        text: evRow.modelData.text
                                        width: parent.width
                                        color: Theme.cream
                                        font.family: Theme.font
                                        font.pixelSize: 11 * root.s
                                        font.weight: Font.Medium
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 4
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: evRow.modelData.time
                                        width: parent.width
                                        color: Theme.flameGlow
                                        font.family: Theme.font
                                        font.pixelSize: 9 * root.s
                                        font.weight: Font.DemiBold
                                        font.features: { "tnum": 1 }
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideRight
                                    }
                                }

                                Item {
                                    id: evDel
                                    anchors.right: parent.right
                                    anchors.rightMargin: 7 * root.s
                                    anchors.top: parent.top
                                    anchors.topMargin: 7 * root.s
                                    width: 16 * root.s
                                    height: 16 * root.s
                                    opacity: evArea.hovered ? 1 : 0.32
                                    Behavior on opacity { NumberAnimation { duration: Motion.fast } }

                                    GlyphIcon {
                                        anchors.fill: parent
                                        name: "close"
                                        color: delArea.containsMouse ? Theme.vermLit : Theme.iconDim
                                        stroke: 1.6
                                    }

                                    MouseArea {
                                        id: delArea
                                        anchors.fill: parent
                                        anchors.margins: -5 * root.s
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Events.remove(evRow.modelData.id)
                                    }
                                }
                            }
                        }
                    }
                }

                WheelScroller {
                    anchors.fill: parent
                    s: root.s
                    flick: edFlick
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.hair
            }

            Row {
                width: parent.width
                spacing: 8 * root.s

                Item {
                    width: parent.width - timeBox.width - addBtn.width - 16 * root.s
                    height: 28 * root.s

                    TextField {
                        id: titleField
                        anchors.fill: parent
                        background: null
                        padding: 0
                        leftPadding: 2 * root.s
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.cream
                        font.family: Theme.font
                        font.pixelSize: 13 * root.s
                        placeholderText: "what's on"
                        placeholderTextColor: Theme.faint
                        selectByMouse: true
                        selectionColor: Theme.verm
                        onAccepted: editor.commit()
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Theme.faint
                        opacity: titleField.activeFocus ? 0.7 : 0.2
                        Behavior on opacity { NumberAnimation { duration: Motion.standard; easing.type: Motion.easeStandard } }
                    }
                }

                Item {
                    id: timeBox
                    width: 44 * root.s
                    height: 28 * root.s

                    TextField {
                        id: timeField
                        // No validator: it would drop the 4 of "24:00" while typing and leave a valid "2:00".
                        readonly property bool ok: /^([01]?\d|2[0-3]):[0-5]\d$/.test(text.trim())
                        anchors.fill: parent
                        background: null
                        padding: 0
                        leftPadding: 2 * root.s
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.cream
                        font.family: Theme.font
                        font.pixelSize: 13 * root.s
                        font.features: { "tnum": 1 }
                        placeholderText: "09:00"
                        placeholderTextColor: Theme.faint
                        inputMethodHints: Qt.ImhPreferNumbers
                        selectByMouse: true
                        selectionColor: Theme.verm
                        onAccepted: editor.commit()
                    }
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Theme.faint
                        opacity: timeField.activeFocus ? 0.7 : 0.2
                        Behavior on opacity { NumberAnimation { duration: Motion.standard; easing.type: Motion.easeStandard } }
                    }
                }

                Rectangle {
                    id: addBtn
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28 * root.s
                    height: 28 * root.s
                    radius: Motion.rSmall * root.s
                    readonly property bool armed: titleField.text.trim().length > 0 && timeField.ok
                    color: addArea.containsMouse && armed ? Qt.alpha(Theme.vermLit, 0.22)
                        : (armed ? Qt.alpha(Theme.vermLit, 0.12) : Theme.frameBg)
                    border.width: 1
                    border.color: armed ? Qt.alpha(Theme.vermLit, 0.5) : Theme.frameBorder
                    Behavior on color { ColorAnimation { duration: Motion.fast } }

                    Text {
                        anchors.centerIn: parent
                        text: "+"
                        color: addBtn.armed ? Theme.vermLit : Theme.iconDim
                        font.family: Theme.font
                        font.pixelSize: 18 * root.s
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: addArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: editor.commit()
                    }
                }
            }
        }
    }
}
