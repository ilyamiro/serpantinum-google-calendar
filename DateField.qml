import QtQuick
import QtQuick.Controls as Controls
import qs as Shell
import qs.sdk
import "Dates.js" as Dates

PluginButton {
    id: root

    property var main: null
    property int day: 0
    property bool raised: false

    signal picked(int day)

    text: Dates.dayName(Dates.weekday(day), main.locale, Locale.ShortFormat) + ", " + Dates.shortDay(day, main.locale) + (Dates.date(day).getFullYear() !== Dates.date(main.today).getFullYear() ? " " + Dates.date(day).getFullYear() : "")
    accentColor: raised ? main.plugin.theme.surface0 : main.plugin.theme.surface1
    onClicked: popup.open()

    Controls.Popup {
        id: popup

        focus: true
        y: root.height + root.main.plugin.s(6)
        width: root.main.plugin.s(250)
        padding: root.main.plugin.s(12)
        margins: root.main.plugin.s(8)
        closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutside
        onAboutToShow: mini.month = Dates.month(root.day)

        background: Rectangle {
            radius: Shell.ThemeBackend.borderRadius
            color: root.main.plugin.theme.base
        }

        contentItem: MiniMonth {
            id: mini

            main: root.main
            from: root.day
            onPicked: day => {
                popup.close();
                root.picked(day);
            }
        }
    }
}
