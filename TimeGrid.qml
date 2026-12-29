import QtQuick
import QtQuick.Controls
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

Item {
    id: root

    property var main: null
    property int count: 7
    readonly property var plugin: main.plugin
    readonly property int first: count === 1 ? main.day : Dates.weekStart(main.day, main.firstDay)
    readonly property var events: main.between(first, first + count - 1)
    readonly property var bands: Dates.lanes(events.filter(event => event.band), first, count)
    readonly property int laneCount: bands.reduce((most, item) => Math.max(most, item.lane + 1), 0)
    readonly property int laneLimit: expanded ? laneCount : Math.min(3, laneCount)
    readonly property real laneHeight: plugin.s(23)
    readonly property real gutter: plugin.s(62)
    readonly property real columnWidth: (width - gutter) / count
    readonly property real hourHeight: plugin.s(52)

    property bool expanded: false
    property var ghost: null
    property var fresh: null

    signal chosen(var event, var item)
    signal menu(var event, var item, var mouse)
    signal spotted(real x, real y, real width)

    function make(column, from, to, allDay, endColumn, y) {
        const left = Math.min(columnX(column), columnX(endColumn));
        spotted(left, y, (endColumn - column + 1) * columnWidth);
        main.create(first + column, from, to, allDay, allDay ? first + endColumn : undefined);
    }

    function columnX(index) {
        return root.plugin.shell.rtl ? width - gutter - (index + 1) * columnWidth : gutter + index * columnWidth;
    }

    function columnAt(x) {
        const index = Math.floor((root.plugin.shell.rtl ? width - gutter - x : x - gutter) / columnWidth);
        return Math.max(0, Math.min(count - 1, index));
    }

    function minuteAt(y, step) {
        return Math.round(y / hourHeight * 60 / step) * step;
    }

    onFirstChanged: main.want(first, first + count - 1)
    Component.onCompleted: {
        main.want(first, first + count - 1);
        const showsToday = main.today >= first && main.today < first + count;
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, (showsToday ? Math.min(18, new Date(main.now).getHours()) - 2 : 7.5) * hourHeight));
    }

    Repeater {
        model: root.count

        delegate: Item {
            id: head

            required property int index
            readonly property int day: root.first + index
            readonly property bool isToday: day === root.main.today

            x: root.columnX(index)
            width: root.columnWidth
            height: root.plugin.s(58)
            z: 1

            Column {
                anchors.centerIn: parent
                spacing: root.plugin.s(2)

                PluginText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Dates.dayName(Dates.weekday(head.day), root.main.locale, root.count === 1 ? Locale.LongFormat : Locale.ShortFormat)
                    font.pixelSize: root.plugin.s(11)
                    font.bold: true
                    color: head.isToday ? root.plugin.theme.mauve : root.plugin.theme.subtext0
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.plugin.s(30)
                    height: width
                    radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(5))
                    color: head.isToday ? root.plugin.theme.mauve : (headArea.containsMouse ? root.plugin.theme.surface1 : "transparent")

                    PluginText {
                        anchors.centerIn: parent
                        text: Dates.date(head.day).getDate()
                        font.pixelSize: root.plugin.s(16)
                        font.bold: true
                        color: head.isToday ? root.plugin.theme.base : root.plugin.theme.text
                    }
                }
            }

            MouseArea {
                id: headArea

                anchors.fill: parent
                enabled: root.count > 1
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.main.day = head.day;
                    root.main.setView("day");
                }
            }
        }
    }

    Item {
        id: band

        y: root.plugin.s(60)
        width: root.width
        height: Math.max(1, root.laneLimit) * root.laneHeight + root.plugin.s(8)
        clip: true
        Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

        MouseArea {
            id: bandArea

            property int from: -1
            property int to: -1

            anchors.fill: parent
            onPressed: mouse => from = to = root.columnAt(mouse.x)
            onPositionChanged: mouse => { if (pressed) to = root.columnAt(mouse.x); }
            onReleased: {
                root.make(Math.min(from, to), 540, 600, true, Math.max(from, to), band.y + band.height);
                from = to = -1;
            }
            onCanceled: from = to = -1

            Rectangle {
                readonly property int low: Math.min(bandArea.from, bandArea.to)
                readonly property int high: Math.max(bandArea.from, bandArea.to)

                visible: bandArea.from >= 0
                x: root.columnX(root.plugin.shell.rtl ? high : low) + root.plugin.s(2)
                y: root.plugin.s(1)
                width: (high - low + 1) * root.columnWidth - root.plugin.s(4)
                height: parent.height - root.plugin.s(4)
                radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(6))
                color: root.plugin.theme.surface1
            }
        }

        PluginText {
            x: root.plugin.shell.rtl ? parent.width - root.gutter : 0
            y: root.plugin.s(3)
            width: root.gutter
            visible: root.laneCount <= 3
            text: Dates.zone(root.main.now)
            font.pixelSize: root.plugin.s(9)
            color: root.plugin.theme.subtext0
            horizontalAlignment: Text.AlignHCenter
        }

        PluginButton {
            x: root.plugin.shell.rtl ? parent.width - root.gutter + root.plugin.s(8) : root.plugin.s(8)
            y: root.plugin.s(1)
            width: root.gutter - root.plugin.s(16)
            height: root.plugin.s(22)
            horizontalPadding: root.plugin.s(2)
            visible: root.laneCount > 3
            icon: root.expanded ? "󰅃" : "󰅀"
            onClicked: root.expanded = !root.expanded
        }

        Repeater {
            model: root.bands

            delegate: EventChip {
                id: strip

                required property var modelData
                property int shift: 0
                readonly property int from: Math.max(0, modelData.first + shift)
                readonly property int to: Math.min(root.count - 1, modelData.last + shift)

                main: root.main
                event: modelData.event
                visible: modelData.lane < root.laneLimit
                x: root.columnX(root.plugin.shell.rtl ? to : from) + root.plugin.s(2)
                y: modelData.lane * root.laneHeight + root.plugin.s(1)
                z: shift !== 0 ? 5 : 0
                width: (to - from + 1) * root.columnWidth - root.plugin.s(4)
                height: root.laneHeight - root.plugin.s(3)
                cutStart: modelData.before
                cutEnd: modelData.after
                onClicked: root.chosen(event, strip)
                onMenu: mouse => root.menu(event, strip, mouse)
                onDragged: mouse => {
                    const at = root.columnAt(strip.mapToItem(root, mouse.x, 0).x);
                    shift = Math.max(-modelData.last, Math.min(root.count - 1 - modelData.first, at - start));
                }
                onGrabbed: mouse => start = root.columnAt(strip.mapToItem(root, mouse.x, 0).x)
                onDropped: moved => {
                    const days = shift;
                    shift = 0;
                    if (moved && days !== 0) root.main.shift(event, days);
                }
                property int start: 0
            }
        }
    }

    WheelStepper {
        id: sideways

        threshold: 600
        onStepped: delta => root.main.step(root.plugin.shell.rtl ? delta : -delta)
    }

    Rectangle {
        y: band.y + band.height
        width: parent.width
        height: 1
        color: root.main.line
    }

    Flickable {
        id: flick

        anchors.top: band.bottom
        anchors.topMargin: 1
        anchors.bottom: parent.bottom
        width: parent.width
        contentHeight: root.hourHeight * 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ScrollBar.vertical: StyledScrollBar {
            hoveredActive: true
        }

        WheelHandler {
            acceptedDevices: PointerDevice.TouchPad
            orientation: Qt.Horizontal
            onWheel: event => sideways.feed(event.angleDelta.x)
        }

        Item {
            id: sheet

            width: flick.width
            height: flick.contentHeight

            Repeater {
                model: 23

                delegate: Item {
                    required property int index

                    y: (index + 1) * root.hourHeight
                    width: sheet.width

                    Rectangle {
                        x: root.plugin.shell.rtl ? 0 : root.gutter
                        width: parent.width - root.gutter
                        height: 1
                        color: root.main.line
                    }

                    PluginText {
                        x: root.plugin.shell.rtl ? parent.width - root.gutter : 0
                        width: root.gutter
                        height: 1
                        text: Dates.time(new Date(2024, 0, 1, parent.index + 1).getTime(), root.main.locale, root.main.twelve)
                        font.pixelSize: root.plugin.s(10)
                        color: root.plugin.theme.subtext0
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            Repeater {
                model: root.count

                delegate: Rectangle {
                    required property int index

                    x: root.columnX(index)
                    width: 1
                    height: sheet.height
                    color: root.main.line
                }
            }

            MouseArea {
                id: paper

                property int column: 0
                property int anchor: 0

                anchors.fill: parent
                preventStealing: true
                onPressed: mouse => {
                    column = root.columnAt(mouse.x);
                    anchor = Math.min(1410, Math.floor(mouse.y / root.hourHeight * 2) * 30);
                    root.fresh = { "column": column, "from": anchor, "to": Math.min(1440, anchor + 60), "drawn": false };
                }
                onPositionChanged: mouse => {
                    if (!pressed) return;
                    const at = Math.max(0, Math.min(1440, root.minuteAt(mouse.y, 15)));
                    if (!root.fresh.drawn && Math.abs(at - anchor) < 45) return;
                    root.fresh = { "column": column, "from": Math.min(anchor, at), "to": Math.max(anchor + 15, at), "drawn": true };
                }
                onReleased: {
                    const made = root.fresh;
                    root.make(made.column, made.from, made.to, false, made.column, flick.y + Math.max(0, made.from / 60 * root.hourHeight - flick.contentY));
                    if (root.main.draft === null) root.fresh = null;
                }
                onCanceled: root.fresh = null
            }

            Connections {
                target: root.main

                function onDraftChanged() {
                    if (root.main.draft === null) root.fresh = null;
                }
            }

            Repeater {
                model: root.count

                delegate: Item {
                    id: column

                    required property int index
                    readonly property int day: root.first + index

                    x: root.columnX(index)
                    width: root.columnWidth
                    height: sheet.height

                    Repeater {
                        model: Dates.columns(root.events.filter(event => !event.band && event.first <= column.day && event.last >= column.day), column.day)

                        delegate: EventChip {
                            id: chip

                            required property var modelData
                            readonly property real slot: (column.width - root.plugin.s(8)) / modelData.columns
                            readonly property int place: root.plugin.shell.rtl ? modelData.columns - modelData.column - modelData.span : modelData.column
                            property point start

                            main: root.main
                            event: modelData.event
                            tall: true
                            cutStart: false
                            opacity: root.ghost !== null && root.ghost.key === event.key ? 0.4 : 1
                            x: root.plugin.s(3) + place * slot
                            y: modelData.from / 60 * root.hourHeight + 1
                            width: slot * modelData.span - root.plugin.s(2)
                            height: Math.max(root.plugin.s(14), (modelData.to - modelData.from) / 60 * root.hourHeight - 2)
                            onClicked: root.chosen(event, chip)
                            onMenu: mouse => root.menu(event, chip, mouse)
                            onGrabbed: mouse => start = chip.mapToItem(sheet, mouse.x, mouse.y)
                            onDragged: mouse => {
                                const at = chip.mapToItem(sheet, mouse.x, mouse.y);
                                const days = root.columnAt(at.x) - root.columnAt(start.x);
                                const minutes = Math.max(-1425, Math.min(1425, root.minuteAt(at.y - start.y, 15)));
                                const begin = Dates.at(event.first + days, Dates.minutes(event.start) + minutes);
                                root.ghost = root.main.decorate(Object.assign({}, event, { "start": begin, "end": begin + event.end - event.start }));
                            }
                            onDropped: moved => root.drop(event, moved)

                            MouseArea {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.min(root.plugin.s(7), parent.height / 4)
                                visible: root.main.canEdit(chip.event) && chip.event.last === column.day
                                cursorShape: Qt.SizeVerCursor
                                preventStealing: true
                                onPositionChanged: mouse => {
                                    if (!pressed) return;
                                    const at = Math.max(chip.modelData.from + 15, Math.min(1440, root.minuteAt(mapToItem(sheet, 0, mouse.y).y, 15)));
                                    root.ghost = root.main.decorate(Object.assign({}, chip.event, { "end": Dates.at(column.day, at) }));
                                }
                                onReleased: root.drop(chip.event, true)
                                onCanceled: root.drop(chip.event, false)
                            }
                        }
                    }

                    Repeater {
                        model: root.ghost !== null && root.ghost.first <= column.day && root.ghost.last >= column.day ? Dates.columns([root.ghost], column.day) : []

                        delegate: EventChip {
                            required property var modelData

                            z: 10
                            main: root.main
                            event: modelData.event
                            tall: true
                            lifted: true
                            enabled: false
                            x: root.plugin.s(3)
                            y: modelData.from / 60 * root.hourHeight + 1
                            width: column.width - root.plugin.s(10)
                            height: Math.max(root.plugin.s(14), (modelData.to - modelData.from) / 60 * root.hourHeight - 2)
                        }
                    }

                    Rectangle {
                        visible: root.fresh !== null && root.fresh.column === column.index
                        x: root.plugin.s(3)
                        y: visible ? root.fresh.from / 60 * root.hourHeight + 1 : 0
                        width: column.width - root.plugin.s(10)
                        height: visible ? (root.fresh.to - root.fresh.from) / 60 * root.hourHeight - 2 : 0
                        radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(6))
                        color: root.plugin.theme.mauve

                        Caption {
                            plugin: root.plugin
                            x: root.plugin.s(7)
                            y: root.plugin.s(4)
                            width: parent.width - root.plugin.s(14)
                            text: root.fresh ? Dates.time(Dates.at(column.day, root.fresh.from), root.main.locale, root.main.twelve) + " – " + Dates.time(Dates.at(column.day, root.fresh.to), root.main.locale, root.main.twelve) : ""
                            font.pixelSize: root.plugin.s(10)
                            font.bold: true
                            color: root.plugin.theme.base
                        }
                    }

                    Rectangle {
                        visible: column.day === root.main.today
                        z: 20
                        y: Dates.minutes(root.main.now) / 60 * root.hourHeight - 1
                        width: parent.width
                        height: root.plugin.s(2)
                        color: root.plugin.theme.red

                        Rectangle {
                            x: root.plugin.shell.rtl ? parent.width - width / 2 : -width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.plugin.s(9)
                            height: width
                            radius: width / 2
                            color: root.plugin.theme.red
                        }
                    }
                }
            }
        }
    }

    function drop(event, moved) {
        const placed = ghost;
        ghost = null;
        if (moved && placed && (placed.start !== event.start || placed.end !== event.end)) main.move(event, placed.start, placed.end, false);
    }
}
