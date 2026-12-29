import QtQuick
import QtQuick.Layouts
import qs as Shell
import "Dates.js" as Dates

Flickable {
    id: root

    property var main: null
    readonly property var plugin: main.plugin
    readonly property int year: Math.floor(Dates.month(main.day) / 12)
    readonly property int first: Dates.monthStart(year * 12)
    readonly property int last: Dates.monthStart(year * 12 + 12) - 1
    readonly property var marks: main.marks(first, last)

    signal listed(int day, var item)

    contentHeight: grid.implicitHeight + plugin.s(32)
    boundsBehavior: Flickable.StopAtBounds
    clip: true

    onFirstChanged: main.want(first, last)
    Component.onCompleted: main.want(first, last)

    GridLayout {
        id: grid

        x: root.plugin.s(20)
        y: root.plugin.s(16)
        width: root.width - root.plugin.s(40)
        columns: Math.max(2, Math.min(4, Math.floor(root.width / root.plugin.s(230))))
        columnSpacing: root.plugin.s(28)
        rowSpacing: Math.max(root.plugin.s(16), (root.height - root.plugin.s(32) - root.plugin.s(206) * 12 / columns) / (12 / columns - 1))
        layoutDirection: Shell.I18n.layoutDirection

        Repeater {
            model: 12

            delegate: MiniMonth {
                id: mini

                required property int index

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                main: root.main
                month: root.year * 12 + index
                canStep: false
                marks: root.marks
                onPicked: day => root.listed(day, mini)
                onTitleClicked: {
                    root.main.day = Dates.monthStart(month);
                    root.main.setView("month");
                }
            }
        }
    }
}
