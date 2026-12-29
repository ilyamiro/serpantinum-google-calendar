import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

ListView {
    id: root

    property var main: null
    property int days: 62
    readonly property var plugin: main.plugin
    readonly property int start: main.day
    readonly property bool isSearch: main.query !== ""
    readonly property var groups: {
        const byDay = {};
        const events = isSearch ? (main.found || []) : main.between(start, start + days - 1);
        for (const event of events) {
            const from = isSearch ? event.first : Math.max(start, event.first);
            const to = isSearch ? event.first : Math.min(event.last, start + days - 1);
            for (let day = from; day <= to; day++) (byDay[day] = byDay[day] || []).push(event);
        }
        return Object.keys(byDay).map(Number).sort((a, b) => a - b).map(day => ({ "day": day, "events": byDay[day] }));
    }

    signal chosen(var event, var item)
    signal menu(var event, var item, var mouse)

    function fetch() {
        if (!isSearch) main.want(start, start + days - 1);
    }

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: groups
    spacing: 0
    topMargin: plugin.s(8)
    bottomMargin: plugin.s(8)
    ScrollBar.vertical: StyledScrollBar {
            visible: size < 1
        }

    onStartChanged: {
        days = 62;
        fetch();
    }
    onAtYEndChanged: {
        if (!atYEnd || isSearch || count === 0 || main.loading || days > 700) return;
        const at = contentY;
        days += 62;
        fetch();
        contentY = at;
    }
    Component.onCompleted: {
        fetch();
        if (!isSearch) return;
        const next = groups.findIndex(group => group.day >= main.today);
        if (next > 0) positionViewAtIndex(next, ListView.Beginning);
    }

    delegate: Item {
        id: group

        required property var modelData
        required property int index
        readonly property bool isToday: modelData.day === root.main.today

        width: root.width
        height: rows.implicitHeight + root.plugin.s(16)

        Rectangle {
            visible: group.index > 0
            x: root.plugin.s(16)
            width: parent.width - root.plugin.s(32)
            height: 1
            color: root.main.line
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.plugin.s(16)
            anchors.rightMargin: root.plugin.s(16)
            anchors.topMargin: root.plugin.s(8)
            anchors.bottomMargin: root.plugin.s(8)
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(12)

            Item {
                Layout.preferredWidth: root.plugin.s(190)
                Layout.alignment: Qt.AlignTop
                Layout.preferredHeight: root.plugin.s(32)

                RowLayout {
                    anchors.fill: parent
                    layoutDirection: root.plugin.shell.layoutDirection
                    spacing: root.plugin.s(10)

                    Rectangle {
                        implicitWidth: root.plugin.s(32)
                        implicitHeight: implicitWidth
                        radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(5))
                        color: group.isToday ? root.plugin.theme.mauve : (dayArea.containsMouse ? root.plugin.theme.surface1 : "transparent")

                        PluginText {
                            anchors.centerIn: parent
                            text: Dates.date(group.modelData.day).getDate()
                            font.pixelSize: root.plugin.s(16)
                            font.bold: true
                            color: group.isToday ? root.plugin.theme.base : root.plugin.theme.text
                        }
                    }

                    Caption {
                        plugin: root.plugin
                        Layout.fillWidth: true
                        text: Dates.monthName(Dates.month(group.modelData.day), root.main.locale, Locale.ShortFormat) + (root.isSearch ? " " + Dates.date(group.modelData.day).getFullYear() : "") + ", " + Dates.dayName(Dates.weekday(group.modelData.day), root.main.locale, Locale.ShortFormat)
                        color: group.isToday ? root.plugin.theme.mauve : root.plugin.theme.subtext0
                    }
                }

                MouseArea {
                    id: dayArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.main.day = group.modelData.day;
                        root.main.setView("day");
                    }
                }
            }

            ColumnLayout {
                id: rows

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 0

                Repeater {
                    model: group.modelData.events

                    delegate: Rectangle {
                        id: row

                        required property var modelData
                        readonly property bool past: modelData.allDay ? modelData.last < root.main.today : modelData.end <= root.main.now

                        Layout.fillWidth: true
                        implicitHeight: root.plugin.s(32)
                        radius: Math.min(root.plugin.theme.borderRadius, height / 2)
                        color: area.containsMouse ? root.plugin.theme.surface1 : "transparent"
                        Behavior on color { ColorAnimation { duration: 150 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.plugin.s(12)
                            anchors.rightMargin: root.plugin.s(12)
                            layoutDirection: root.plugin.shell.layoutDirection
                            spacing: root.plugin.s(12)

                            Rectangle {
                                implicitWidth: root.plugin.s(10)
                                implicitHeight: implicitWidth
                                radius: width / 2
                                color: root.main.tone(row.modelData)
                                opacity: row.past ? 0.5 : 1
                            }

                            Caption {
                                plugin: root.plugin
                                Layout.preferredWidth: root.plugin.s(140)
                                text: row.modelData.band ? root.plugin.t("all_day", "All day") : Dates.time(row.modelData.start, root.main.locale, root.main.twelve) + " – " + Dates.time(row.modelData.end, root.main.locale, root.main.twelve)
                                color: root.plugin.theme.subtext0
                            }

                            Caption {
                                plugin: root.plugin
                                Layout.fillWidth: true
                                Layout.preferredWidth: 2
                                text: root.main.title(row.modelData)
                                font.pixelSize: root.plugin.s(13)
                                font.bold: true
                                font.strikeout: root.main.declined(row.modelData)
                                color: row.past ? root.plugin.theme.subtext0 : root.plugin.theme.text
                            }

                            Caption {
                                plugin: root.plugin
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                text: row.modelData.place
                                color: root.plugin.theme.subtext0
                            }
                        }

                        MouseArea {
                            id: area

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) root.menu(row.modelData, row, mouse);
                                else root.chosen(row.modelData, row);
                            }
                        }
                    }
                }
            }
        }
    }

    LoaderIcon {
        anchors.centerIn: parent
        width: root.plugin.s(48)
        height: width
        visible: root.count === 0 && (root.main.searching || (!root.isSearch && root.main.loading))
        running: visible
        accentColor: root.plugin.theme.mauve
    }

    PluginText {
        anchors.centerIn: parent
        visible: root.count === 0 && !root.main.searching && (root.isSearch || !root.main.loading)
        text: root.isSearch ? root.plugin.t("no_results", "No events found") : root.plugin.t("nothing", "Nothing planned")
        color: root.plugin.theme.subtext0
    }
}
