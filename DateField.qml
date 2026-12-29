import QtQuick
import QtQuick.Controls as Controls
import qs.sdk
import "Dates.js" as Dates

PluginButton {
    id: root

    property var main: null
    property int day: 0
    property bool raised: false
    property Item bounds: null

    signal picked(int day)

    text: Dates.dayName(Dates.weekday(day), main.locale, Locale.ShortFormat) + ", " + Dates.shortDay(day, main.locale) + (Dates.date(day).getFullYear() !== Dates.date(main.today).getFullYear() ? " " + Dates.date(day).getFullYear() : "")
    accentColor: raised ? main.plugin.theme.surface0 : main.plugin.theme.surface1
    onClicked: popup.open()

    Controls.Popup {
        id: popup

        readonly property real gap: root.main.plugin.s(6)
        property point at

        focus: true
        x: root.bounds ? Math.min(0, root.bounds.width - at.x - width - gap) : 0
        y: root.bounds && at.y + root.height + gap * 2 + height > root.bounds.height && at.y > height + gap * 2 ? -height - gap : root.height + gap
        width: root.main.plugin.s(250)
        padding: root.main.plugin.s(12)
        margins: root.main.plugin.s(8)
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
        onAboutToShow: {
            mini.month = Dates.month(root.day);
            at = root.mapToItem(root.bounds, 0, 0);
        }

        background: Rectangle {
            radius: root.main.plugin.theme.borderRadius
            color: root.raised ? root.main.plugin.theme.surface1 : root.main.plugin.theme.base
        }

        contentItem: MiniMonth {
            id: mini

            main: root.main
            markColor: root.raised ? root.main.plugin.theme.surface2 : root.main.plugin.theme.surface1
            from: root.day
            onPicked: day => {
                popup.close();
                root.picked(day);
            }
        }
    }
}
