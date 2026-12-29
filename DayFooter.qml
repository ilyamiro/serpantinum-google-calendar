import QtQuick
import QtQuick.Layouts
import qs as Shell
import qs.sdk
import "Dates.js" as Dates

Item {
    id: root

    property var main: null
    property var popup: null
    readonly property var plugin: main.plugin
    readonly property int day: popup.focusedDay
    readonly property var events: {
        if (!main.connected) return [];
        if (day >= 0) return main.between(day, day).filter(event => !main.declined(event));
        return main.upcoming ? [main.upcoming] : [];
    }
    readonly property var event: events[0] || null
    readonly property string when: {
        if (!event) return day >= 0 ? Dates.longDay(day, main.locale) : "";
        if (events.length > 1) return plugin.t("event_count", "Events: {n}").replace("{n}", events.length);
        if (event.band) return plugin.t("all_day", "All day");
        const time = Dates.time(event.start, main.locale, main.twelve);
        return day >= 0 || event.first <= main.today ? time : Dates.shortDay(event.first, main.locale) + ", " + time;
    }

    Layout.fillWidth: true
    Layout.preferredHeight: popup.s(34)
    Layout.topMargin: popup.s(8)

    PluginButton {
        anchors.fill: parent
        visible: !root.main.connected
        text: root.plugin.t("connect", "Connect Google Calendar")
        maxWidth: root.width
        accentColor: root.plugin.theme.surface0
        cornerRadius: root.popup.calendarNavRadius
        onClicked: root.main.openWindow(root.main.today, root.main.dashboard.screen)
    }

    Rectangle {
        anchors.fill: parent
        visible: root.main.connected
        radius: root.popup.calendarNavRadius
        color: Shell.ThemeBackend.liquidGlass ? "transparent" : (area.containsMouse ? root.plugin.theme.surface1 : root.plugin.theme.surface0)
        Behavior on color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.popup.s(10)
            anchors.rightMargin: root.popup.s(10)
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.popup.s(8)

            Rectangle {
                visible: root.event !== null
                implicitWidth: root.popup.s(4)
                implicitHeight: root.popup.s(16)
                radius: width / 2
                color: root.event ? root.main.tone(root.event) : "transparent"
            }

            Caption {
                plugin: root.plugin
                Layout.fillWidth: true
                text: root.event ? root.main.title(root.event) : root.plugin.t("nothing", "Nothing planned")
                font.bold: root.event !== null
                color: root.event ? root.plugin.theme.text : root.plugin.theme.subtext0
            }

            Caption {
                plugin: root.plugin
                Layout.maximumWidth: root.width * 0.55
                text: root.when
                font.pixelSize: root.popup.s(11)
                color: root.plugin.theme.subtext0
            }
        }

        MouseArea {
            id: area

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.event) root.main.openEvent(root.event, root.main.dashboard.screen);
                else root.main.openWindow(root.main.today, root.main.dashboard.screen);
            }
        }
    }
}
