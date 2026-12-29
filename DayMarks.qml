import QtQuick
import "Dates.js" as Dates

Item {
    id: root

    property var main: null
    property var popup: null
    readonly property int month: Dates.month(main.today) + popup.monthOffset
    readonly property int first: Dates.weekStart(Dates.monthStart(month), 0)
    readonly property var marks: main.marks(first, first + 41)
    readonly property real gapX: popup.s(3)
    readonly property real gapY: popup.s(2)
    readonly property real cellWidth: (width - gapX * 6) / 7
    readonly property real cellHeight: (height - gapY * 5) / 6

    anchors.fill: parent
    z: 5

    onFirstChanged: main.want(first, first + 41)
    Component.onCompleted: main.want(first, first + 41)

    Connections {
        target: root.main

        function onPopupShownChanged() {
            if (root.main.popupShown) root.main.want(root.first, root.first + 41);
        }
    }

    Repeater {
        model: 42

        delegate: Item {
            id: cell

            required property int index
            readonly property int day: root.first + index
            readonly property int column: root.main.plugin.shell.rtl ? 6 - index % 7 : index % 7
            readonly property bool own: Dates.month(day) === root.month

            x: column * (root.cellWidth + root.gapX)
            y: Math.floor(index / 7) * (root.cellHeight + root.gapY)
            width: root.cellWidth
            height: root.cellHeight

            Rectangle {
                z: -1
                anchors.fill: parent
                radius: root.popup.s(5)
                color: root.main.plugin.theme.text
                opacity: hover.hovered && cell.day !== root.main.today ? 0.1 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.popup.s(3)
                spacing: root.popup.s(2)
                opacity: cell.own ? 1 : 0.35

                Repeater {
                    model: root.main.dots(root.marks[cell.day])

                    delegate: Rectangle {
                        required property string modelData

                        width: root.popup.s(4)
                        height: width
                        radius: width / 2
                        color: cell.day === root.main.today ? root.main.plugin.theme.base : modelData
                    }
                }
            }

            HoverHandler {
                id: hover

                cursorShape: Qt.PointingHandCursor
                onHoveredChanged: {
                    if (hovered) root.popup.focusedDay = cell.day;
                    else if (root.popup.focusedDay === cell.day) root.popup.focusedDay = -1;
                }
            }

            TapHandler {
                onTapped: root.main.openWindow(cell.day, root.main.dashboard.screen)
            }
        }
    }
}
