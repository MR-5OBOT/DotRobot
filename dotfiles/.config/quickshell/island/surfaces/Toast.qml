pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import "../Singletons"
import "../components"

/**
 * Toast content for the morphing pill body: icon tile, app eyebrow, summary
 * with critical ember dot, optional body text and action pills. Draws no
 * background of its own; the pill body behind it provides the washi material.
 * Clicking anywhere dismisses the toast (the notification stays in the inbox);
 * action pills consume their own clicks. Auto-expires via Notifs.expireAt
 * unless the notification is critical.
 *
 * A calendar reminder (app "Reminder", body "14:50" or "14:50 · 35 min late")
 * is laid out as alarm tile, title, and the time on the right.
 */
Item {
    id: root

    property real s: 1
    property bool live: true
    required property var notif

    readonly property bool critical: Notifs.isCritical(notif)
    readonly property bool reminder: notif.appName === "Reminder"
    readonly property var when: notif.body.split(" · ")   // [time, how late]
    readonly property var acts: notif ? notif.actions.filter(function(a) { return a.text.length > 0; }) : []

    implicitHeight: Math.max(iconTile.height, col.implicitHeight)

    /**
     * Arms the expiry timer from Notifs.expireAt without binding directly to
     * that map (so unrelated notifications never drift this toast's lifetime).
     * Re-syncs on toast swap, visibility/criticality changes, or early timer
     * wakeup so a one-shot timer can never leave a toast stuck on screen.
     */
    Timer {
        id: expiryTimer
        onTriggered: {
            // Capture before expirePopups(): clearing the last popup tears down
            // this Toast synchronously via toastLoader, so only re-arm if still queued.
            var n = root.notif;
            Notifs.expirePopups();
            if (n && Notifs.popups.indexOf(n) >= 0)
                root.syncTimer();
        }
    }

    function syncTimer() {
        if (!root.notif || !root.live || root.critical || Notifs.popups.indexOf(root.notif) < 0) {
            expiryTimer.stop();
            return;
        }
        var exp = Notifs.expireAt[root.notif.id] || (Date.now() + 3000);
        expiryTimer.interval = Math.max(300, exp - Date.now());
        expiryTimer.restart();
    }

    Component.onCompleted: syncTimer()
    onNotifChanged: syncTimer()
    onLiveChanged: syncTimer()
    onCriticalChanged: syncTimer()

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifs.removePopup(root.notif)
    }

    Rectangle {
        id: iconTile
        anchors.left: parent.left
        y: root.reminder ? (parent.height - height) / 2 : 0
        width: (root.reminder ? 36 : 28) * root.s
        height: width
        radius: (root.reminder ? 11 : 9) * root.s
        color: root.reminder ? Qt.alpha(Theme.vermLit, 0.13) : Theme.tileBg
        border.width: 1
        border.color: root.reminder ? Qt.alpha(Theme.vermLit, 0.35) : Theme.border

        GlyphIcon {
            anchors.centerIn: parent
            visible: root.reminder
            width: 21 * root.s
            height: 21 * root.s
            name: "alarm"
            color: Theme.vermLit
            stroke: 1.9
        }

        Image {
            id: toastImg
            /** The notification whose own image failed to load; it shows its app icon instead. */
            property var failedFor: null
            readonly property bool fallback: failedFor === root.notif
            anchors.fill: parent
            anchors.margins: root.notif.image && !fallback ? 0 : 6 * root.s
            source: fallback ? Notifs.appIconFor(root.notif) : Notifs.iconFor(root.notif)
            // deferred: a missing local file errors inside the source update, and switching it there is a binding loop
            onStatusChanged: if (status === Image.Error) { const n = root.notif; Qt.callLater(() => toastImg.failedFor = n); }
            sourceSize.width: 56
            sourceSize.height: 56
            fillMode: Image.PreserveAspectCrop
            smooth: true
            visible: status === Image.Ready && !root.reminder
        }

        Rectangle {
            anchors.centerIn: parent
            visible: !toastImg.visible && !root.reminder
            width: 7 * root.s
            height: 7 * root.s
            radius: 2 * root.s
            rotation: 45
            color: root.critical ? Theme.vermLit : Theme.verm
        }
    }

    Column {
        id: col
        anchors.left: iconTile.right
        anchors.leftMargin: (root.reminder ? 12 : 10) * root.s
        anchors.right: root.reminder ? timeCol.left : closeButton.left
        anchors.rightMargin: 10 * root.s
        y: root.reminder ? (parent.height - height) / 2 : 0
        spacing: 3 * root.s

        Text {
            width: parent.width
            text: (root.notif.appName && root.notif.appName.length) ? root.notif.appName : "System"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 8.5 * root.s
            font.weight: Font.DemiBold
            font.capitalization: Font.AllUppercase
            font.letterSpacing: 1.4 * root.s
            elide: Text.ElideRight
        }

        Row {
            width: parent.width
            spacing: 5 * root.s

            Item {
                visible: root.critical && !root.reminder
                anchors.verticalCenter: parent.verticalCenter
                width: 8 * root.s
                height: 8 * root.s

                Rectangle {
                    anchors.centerIn: parent
                    width: 8 * root.s
                    height: 8 * root.s
                    radius: 999
                    color: Theme.flameGlow
                    opacity: 0.3
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 4 * root.s
                    height: 4 * root.s
                    radius: 999
                    color: Theme.flameGlow
                }
            }

            Text {
                width: parent.width - (root.critical && !root.reminder ? 13 * root.s : 0)
                text: root.notif.summary
                textFormat: Text.PlainText // titles come from other apps and websites: never parse them as HTML
                color: Theme.cream
                font.family: Theme.font
                font.pixelSize: (root.reminder ? 13.5 : 11.5) * root.s
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        Text {
            width: parent.width
            visible: root.notif.body.length > 0 && !root.reminder
            text: root.notif.body
            color: Theme.subtle
            font.family: Theme.font
            font.pixelSize: 10.5 * root.s
            lineHeight: 1.1
            wrapMode: Text.Wrap
            maximumLineCount: 5
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }

        Row {
            visible: root.acts.length > 0
            spacing: 6 * root.s
            topPadding: 4 * root.s

            Repeater {
                model: root.acts

                Rectangle {
                    id: actPill
                    required property var modelData
                    required property int index

                    height: 20 * root.s
                    width: actText.implicitWidth + 18 * root.s
                    radius: 999
                    color: Theme.tileBg
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: actText
                        anchors.centerIn: parent
                        text: actPill.modelData.text
                        color: actPill.index === 0 ? Theme.vermLit : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 9.5 * root.s
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var n = root.notif;
                            var act = actPill.modelData;
                            var isDefault = act.identifier === "default";
                            act.invoke();
                            if (isDefault)
                                Notifs.raiseWindow(n);
                            Notifs.removePopup(n);
                        }
                    }
                }
            }
        }
    }

    Column {
        id: timeCol
        visible: root.reminder
        anchors.right: closeButton.left
        anchors.rightMargin: 16 * root.s
        anchors.verticalCenter: parent.verticalCenter

        Text {
            anchors.right: parent.right
            text: root.when[0]
            color: Theme.cream
            font.family: Theme.font
            font.pixelSize: 17 * root.s
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Text {
            anchors.right: parent.right
            text: root.when[1] ?? Notifs.ageLabel(root.notif)
            color: root.when[1] ? Theme.vermLit : Theme.dim
            font.family: Theme.font
            font.pixelSize: 9.5 * root.s
            font.weight: Font.Medium
        }
    }

    GlyphIcon {
        id: closeButton
        anchors.right: parent.right
        anchors.rightMargin: 2 * root.s
        anchors.verticalCenter: parent.verticalCenter
        width: 12 * root.s
        height: 12 * root.s
        name: "close"
        color: closeArea.containsMouse ? Theme.cream : Theme.dim
        stroke: 1.9

        MouseArea {
            id: closeArea
            anchors.fill: parent
            anchors.margins: -6 * root.s
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Notifs.removePopup(root.notif)
        }
    }
}
