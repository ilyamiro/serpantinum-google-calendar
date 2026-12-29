import QtQuick
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

Item {
    id: root

    property var main: null
    readonly property var plugin: main.plugin
    readonly property int month: Dates.month(main.day)
    readonly property int first: Dates.weekStart(Dates.monthStart(month), main.firstDay)
    readonly property int weeks: Math.ceil((Dates.monthStart(month + 1) - first) / 7)
    readonly property var events: main.between(first, first + weeks * 7 - 1)
    readonly property real headHeight: plugin.s(30)
    readonly property real cellWidth: width / 7
    readonly property real cellHeight: (height - headHeight) / weeks
    readonly property real laneHeight: plugin.s(21)
    readonly property real numberHeight: plugin.s(28)
    readonly property int room: Math.max(1, Math.floor((cellHeight - numberHeight - plugin.s(2)) / laneHeight))
    property int target: -1
    property int from: -1
    property int to: -1

    signal chosen(var event, var item)
    signal menu(var event, var item, var mouse)
    signal spotted(real x, real y, real width)
    signal listed(int day, var item)

    function dayAt(point) {
        const column = Math.max(0, Math.min(6, Math.floor(point.x / cellWidth)));
        const row = Math.max(0, Math.min(weeks - 1, Math.floor((point.y - headHeight) / cellHeight)));
        return first + row * 7 + (root.plugin.shell.rtl ? 6 - column : column);
    }

    onFirstChanged: main.want(first, first + weeks * 7 - 1)
    Component.onCompleted: main.want(first, first + weeks * 7 - 1)

    Connections {
        target: root.main

        function onDraftChanged() {
            if (root.main.draft === null) root.from = root.to = -1;
        }
    }

    WheelStepper {
        id: wheel

        onStepped: delta => root.main.step(-delta)
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => wheel.feed(event.angleDelta.y)
    }

    Repeater {
        model: 7

        delegate: PluginText {
            required property int index

            x: (root.plugin.shell.rtl ? 6 - index : index) * root.cellWidth
            width: root.cellWidth
            height: root.headHeight
            text: Dates.dayName((root.main.firstDay + index) % 7, root.main.locale, Locale.ShortFormat)
            font.pixelSize: root.plugin.s(11)
            font.bold: true
            color: root.plugin.theme.subtext0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Repeater {
        model: root.weeks

        delegate: Item {
            id: week

            required property int index
            readonly property int start: root.first + index * 7
            readonly property var items: Dates.lanes(root.events.filter(event => event.first <= start + 6 && (event.band ? event.last : event.first) >= start).map(event => event.band ? event : Object.assign({}, event, { "last": event.first })), start, 7)
            readonly property int limit: items.some(item => item.lane >= root.room) ? root.room - 1 : root.room

            y: root.headHeight + index * root.cellHeight
            width: root.width
            height: root.cellHeight

            Repeater {
                model: 7

                delegate: Item {
                    id: cell

                    required property int index
                    readonly property int day: week.start + index
                    readonly property bool isToday: day === root.main.today
                    readonly property bool own: Dates.month(day) === root.month
                    readonly property int hidden: week.items.filter(item => item.lane >= week.limit && item.first <= index && item.last >= index).length

                    x: (root.plugin.shell.rtl ? 6 - index : index) * root.cellWidth
                    width: root.cellWidth
                    height: week.height

                    Rectangle {
                        anchors.fill: parent
                        color: root.plugin.theme.surface1
                        readonly property bool marked: root.target === cell.day || (root.from >= 0 && cell.day >= Math.min(root.from, root.to) && cell.day <= Math.max(root.from, root.to))

                        opacity: marked ? 1 : (paper.containsMouse ? 0.35 : 0)
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: root.main.line
                    }

                    Rectangle {
                        visible: cell.index > 0
                        x: root.plugin.shell.rtl ? parent.width - 1 : 0
                        width: 1
                        height: parent.height
                        color: root.main.line
                    }

                    MouseArea {
                        id: paper

                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        onPressed: root.from = root.to = cell.day
                        onPositionChanged: mouse => { if (pressed) root.to = root.dayAt(mapToItem(root, mouse.x, mouse.y)); }
                        onReleased: {
                            const start = Math.min(root.from, root.to);
                            const end = Math.max(root.from, root.to);
                            const columns = [Math.max(0, start - week.start), Math.min(6, end - week.start)].map(index => root.plugin.shell.rtl ? 6 - index : index).sort();
                            root.spotted(columns[0] * root.cellWidth, week.y + root.plugin.s(4), (columns[1] - columns[0] + 1) * root.cellWidth);
                            root.main.create(start, 540, 600, true, end);
                            if (root.main.draft === null) root.from = root.to = -1;
                        }
                        onCanceled: root.from = root.to = -1
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.plugin.s(3)
                        width: Math.max(height, number.implicitWidth + root.plugin.s(12))
                        height: root.plugin.s(23)
                        radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(5))
                        color: cell.isToday ? root.plugin.theme.mauve : (numberArea.containsMouse ? root.plugin.theme.surface2 : "transparent")

                        PluginText {
                            id: number

                            readonly property date value: Dates.date(cell.day)

                            anchors.centerIn: parent
                            text: value.getDate() === 1 ? Dates.shortDay(cell.day, root.main.locale) : value.getDate()
                            font.pixelSize: root.plugin.s(12)
                            font.bold: true
                            color: cell.isToday ? root.plugin.theme.base : (cell.own ? root.plugin.theme.text : root.main.faint)
                        }

                        MouseArea {
                            id: numberArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.main.day = cell.day;
                                root.main.setView("day");
                            }
                        }
                    }

                    PluginText {
                        visible: root.plugin.setting("weekNumbers") && cell.index === 0
                        x: root.plugin.shell.rtl ? parent.width - width - root.plugin.s(7) : root.plugin.s(7)
                        y: root.plugin.s(8)
                        text: Dates.week(week.start + (7 - root.main.firstDay) % 7)
                        font.pixelSize: root.plugin.s(10)
                        color: root.plugin.theme.subtext0
                    }

                    Rectangle {
                        id: more

                        visible: cell.hidden > 0
                        x: root.plugin.s(3)
                        y: root.numberHeight + week.limit * root.laneHeight
                        width: parent.width - root.plugin.s(6)
                        height: root.laneHeight - root.plugin.s(2)
                        radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(6))
                        color: moreArea.containsMouse ? root.plugin.theme.surface1 : "transparent"

                        Caption {
                            plugin: root.plugin
                            anchors.fill: parent
                            anchors.leftMargin: root.plugin.s(6)
                            anchors.rightMargin: root.plugin.s(6)
                            verticalAlignment: Text.AlignVCenter
                            text: root.plugin.t("more", "{n} more").replace("{n}", cell.hidden)
                            font.pixelSize: root.plugin.s(11)
                            font.bold: true
                            color: root.plugin.theme.subtext0
                        }

                        MouseArea {
                            id: moreArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.listed(cell.day, more)
                        }
                    }
                }
            }

            Repeater {
                model: week.items.filter(item => item.lane < week.limit)

                delegate: EventChip {
                    id: chip

                    required property var modelData
                    readonly property int cells: modelData.last - modelData.first + 1
                    property int start: 0

                    main: root.main
                    event: modelData.event
                    plain: !event.band
                    opacity: root.target >= 0 && pressed ? 0.5 : 1
                    x: (root.plugin.shell.rtl ? 6 - modelData.last : modelData.first) * root.cellWidth + root.plugin.s(3)
                    y: root.numberHeight + modelData.lane * root.laneHeight
                    width: cells * root.cellWidth - root.plugin.s(6)
                    height: root.laneHeight - root.plugin.s(2)
                    cutStart: modelData.before
                    cutEnd: modelData.after
                    onClicked: root.chosen(event, chip)
                    onMenu: mouse => root.menu(event, chip, mouse)
                    onGrabbed: mouse => start = root.dayAt(chip.mapToItem(root, mouse.x, mouse.y))
                    onDragged: mouse => root.target = root.dayAt(chip.mapToItem(root, mouse.x, mouse.y))
                    onDropped: moved => {
                        const days = root.target - start;
                        root.target = -1;
                        if (moved && days !== 0) root.main.shift(root.main.originalOf(event), days);
                    }
                }
            }
        }
    }
}
