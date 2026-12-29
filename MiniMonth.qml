import QtQuick
import QtQuick.Layouts
import qs.sdk
import "Dates.js" as Dates

ColumnLayout {
    id: root

    property var main: null
    property int month: Dates.month(main.day)
    property int from: -1
    property int to: from
    property bool canStep: true
    property var marks: ({})
    readonly property var plugin: main.plugin
    property color markColor: plugin.theme.surface1
    readonly property int first: Dates.weekStart(Dates.monthStart(month), main.firstDay)

    signal picked(int day)
    signal titleClicked()

    spacing: plugin.s(4)

    RowLayout {
        Layout.fillWidth: true
        layoutDirection: root.plugin.shell.layoutDirection
        spacing: root.plugin.s(4)

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            Layout.leftMargin: root.plugin.s(6)
            Layout.rightMargin: root.plugin.s(6)
            text: root.canStep ? Dates.monthTitle(root.month, root.main.locale) : Dates.monthName(root.month, root.main.locale, 0)
            font.bold: true
            font.pixelSize: root.plugin.s(13)

            TapHandler {
                enabled: !root.canStep
                onTapped: root.titleClicked()
            }

            HoverHandler {
                enabled: !root.canStep
                cursorShape: Qt.PointingHandCursor
            }
        }

        Repeater {
            model: root.canStep ? [-1, 1] : []

            delegate: PluginIconButton {
                required property int modelData

                size: root.plugin.s(26)
                iconFontSize: root.plugin.s(15)
                icon: (modelData < 0) !== root.plugin.shell.rtl ? "󰅁" : "󰅂"
                bgOpacity: isHoveredOrHighlighted ? 1 : 0
                accentColor: root.markColor
                onClicked: root.month += modelData
            }
        }
    }

    Grid {
        id: grid

        readonly property real cellWidth: Math.floor(width / 7)

        Layout.fillWidth: true
        columns: 7
        layoutDirection: root.plugin.shell.layoutDirection

        Repeater {
            model: 7

            delegate: PluginText {
                required property int index

                width: grid.cellWidth
                height: root.plugin.s(20)
                text: Dates.dayName((root.main.firstDay + index) % 7, root.main.locale, Locale.NarrowFormat)
                font.pixelSize: root.plugin.s(10)
                font.bold: true
                color: root.plugin.theme.subtext0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Repeater {
            model: 42

            delegate: Item {
                id: cell

                required property int index
                readonly property int day: root.first + index
                readonly property bool own: Dates.month(day) === root.month
                readonly property bool isToday: day === root.main.today
                readonly property bool chosen: root.from >= 0 && day >= root.from && day <= root.to

                width: grid.cellWidth
                height: root.plugin.s(26)
                opacity: own || root.canStep ? 1 : 0
                enabled: opacity > 0

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, parent.height) - root.plugin.s(1)
                    height: width
                    radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(5))
                    color: cell.isToday ? root.plugin.theme.mauve : (area.containsMouse || cell.chosen ? root.markColor : "transparent")
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                PluginText {
                    anchors.centerIn: parent
                    text: Dates.date(cell.day).getDate()
                    font.pixelSize: root.plugin.s(11)
                    font.bold: cell.isToday || cell.chosen
                    color: cell.isToday ? root.plugin.theme.base : (cell.own ? root.plugin.theme.text : (cell.chosen ? root.plugin.theme.subtext0 : root.main.faint))
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.plugin.s(2)
                    spacing: root.plugin.s(1)
                    visible: !cell.isToday && cell.own

                    Repeater {
                        model: root.main.dots(root.marks[cell.day])

                        delegate: Rectangle {
                            required property string modelData

                            width: root.plugin.s(3)
                            height: width
                            radius: width / 2
                            color: modelData
                        }
                    }
                }

                MouseArea {
                    id: area

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(cell.day)
                }
            }
        }
    }
}
