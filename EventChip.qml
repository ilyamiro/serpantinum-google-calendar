import QtQuick
import "Dates.js" as Dates

Rectangle {
    id: root

    property var main: null
    property var event: null
    property bool plain: false
    property bool tall: false
    property bool lifted: false
    property bool still: false
    property color hoverFill: plugin.theme.surface1
    property bool cutStart: false
    property bool cutEnd: false
    readonly property var plugin: main.plugin
    readonly property bool past: (event.allDay ? event.last < main.today : event.end <= main.now) && !lifted
    readonly property string answer: main.answer(event)
    readonly property bool open: answer === "needsAction" || answer === "tentative" || answer === "declined"
    readonly property color tone: past ? main.mix(main.tone(event), plugin.theme.surface0, 0.45) : main.tone(event)
    readonly property color fill: plain || open ? (area.containsMouse || !plain ? hoverFill : "transparent") : tone
    readonly property color ink: plain || open ? (past || answer === "declined" ? plugin.theme.subtext0 : plugin.theme.text) : main.ink(tone)
    readonly property string when: event.band ? "" : Dates.time(event.start, main.locale, main.twelve)
    readonly property bool oneLine: !tall || height < plugin.s(34)
    readonly property alias pressed: area.pressed

    signal clicked()
    signal menu(var mouse)
    signal grabbed(var mouse)
    signal dragged(var mouse)
    signal dropped(bool moved)

    radius: Math.min(root.plugin.theme.borderRadius, plugin.s(6))
    topLeftRadius: (root.plugin.shell.rtl ? cutEnd : cutStart) ? 0 : radius
    bottomLeftRadius: topLeftRadius
    topRightRadius: (root.plugin.shell.rtl ? cutStart : cutEnd) ? 0 : radius
    bottomRightRadius: topRightRadius
    color: area.containsMouse && !plain ? Qt.lighter(fill, 1.08) : fill
    clip: true
    Behavior on color { ColorAnimation { duration: 150 } }

    Rectangle {
        id: strip

        readonly property bool shown: root.plain || root.open

        visible: shown
        x: root.plugin.shell.rtl ? parent.width - width - anchorGap : anchorGap
        readonly property real anchorGap: root.plugin.s(5)
        y: root.oneLine ? (parent.height - height) / 2 : root.plugin.s(5)
        width: root.plugin.s(root.plain ? 7 : 3)
        height: root.plain ? width : (root.oneLine ? Math.min(parent.height - root.plugin.s(4), root.plugin.s(14)) : parent.height - root.plugin.s(10))
        radius: width / 2
        color: root.tone
    }

    Column {
        readonly property real inset: strip.shown ? strip.width + root.plugin.s(10) : root.plugin.s(7)

        x: root.plugin.shell.rtl ? root.plugin.s(5) : inset
        y: root.oneLine ? (parent.height - height) / 2 : root.plugin.s(4)
        width: Math.max(0, parent.width - inset - root.plugin.s(5))

        Caption {
            plugin: root.plugin
            width: parent.width
            text: (root.plain && root.when !== "" ? root.when + "  " : "") + root.main.title(root.event) + (root.tall && root.oneLine ? ", " + root.when : "")
            font.pixelSize: root.plugin.s(root.tall && root.height < root.plugin.s(16) ? 9 : 11)
            font.bold: !root.plain
            font.strikeout: root.answer === "declined"
            color: root.ink
            wrapMode: root.oneLine ? Text.NoWrap : Text.Wrap
            maximumLineCount: root.oneLine ? 1 : Math.max(1, Math.floor((root.height - root.plugin.s(24)) / root.plugin.s(15)))
        }

        Caption {
            plugin: root.plugin
            width: parent.width
            visible: !root.oneLine
            text: root.when + " – " + Dates.time(root.event.end, root.main.locale, root.main.twelve)
            font.pixelSize: root.plugin.s(10)
            color: root.ink
        }

        Caption {
            plugin: root.plugin
            width: parent.width
            visible: !root.oneLine && root.event.place !== "" && root.height > root.plugin.s(62)
            text: root.event.place
            font.pixelSize: root.plugin.s(10)
            color: root.ink
        }
    }

    MouseArea {
        id: area

        property point origin
        property bool moved: false

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        preventStealing: true
        cursorShape: moved ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.menu(mouse);
                mouse.accepted = false;
                return;
            }
            origin = Qt.point(mouse.x, mouse.y);
            moved = false;
            root.grabbed(mouse);
        }
        onPositionChanged: mouse => {
            if (!pressed || root.still || !root.main.canEdit(root.event)) return;
            if (Math.abs(mouse.x - origin.x) + Math.abs(mouse.y - origin.y) > 8) moved = true;
            if (moved) root.dragged(mouse);
        }
        onReleased: {
            if (moved) root.dropped(true);
            else root.clicked();
            moved = false;
        }
        onCanceled: {
            if (moved) root.dropped(false);
            moved = false;
        }
    }
}
