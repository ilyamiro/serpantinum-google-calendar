import QtQuick
import QtQuick.Layouts
import qs.reusables
import qs.sdk

PluginCard {
    id: root

    property var main: null
    property var before: null
    readonly property var plugin: main.plugin
    readonly property bool upsideDown: allDay ? endDay < day : endDay * 1440 + to <= day * 1440 + from
    property bool allDay: before.allDay
    property int day: before.day
    property int from: before.from
    property int endDay: before.endDay
    property int to: before.to
    property string calendar: before.cal
    property bool busy: false

    function form() {
        return { "title": title.text.trim(), "allDay": allDay, "day": day, "from": from, "endDay": endDay, "to": to, "cal": calendar };
    }

    function leave() {
        if (busy) return;
        if (title.text.trim() === "") main.draft = null;
        else main.discard();
    }

    function save() {
        if (busy || upsideDown) return;
        busy = true;
        main.submit(before, Object.assign({}, before, form()), saved => {
            busy = false;
            if (saved) main.draft = null;
        });
    }

    width: plugin.s(400)
    height: content.implicitHeight + plugin.s(32)
    baseColor: plugin.theme.base
    Component.onCompleted: title.forceInputFocus()

    MouseArea {
        anchors.fill: parent
        onWheel: wheel => wheel.accepted = true
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: root.plugin.s(16)
        spacing: root.plugin.s(10)

        PluginInput {
            id: title

            Layout.fillWidth: true
            implicitHeight: root.plugin.s(38)
            fontPixelSize: root.plugin.s(15)
            baseColor: root.plugin.theme.surface0
            placeholderText: root.plugin.t("title", "Title")
            maximumLength: 1000
            onAccepted: root.save()
        }

        RowLayout {
            Layout.fillWidth: true
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(6)

            DateField {
                bounds: root.parent
                Layout.fillWidth: true
                Layout.preferredWidth: root.plugin.s(130)
                raised: true
                horizontalPadding: root.plugin.s(4)
                main: root.main
                day: root.day
                onPicked: day => {
                    root.endDay += day - root.day;
                    root.day = day;
                }
            }

            DateField {
                bounds: root.parent
                Layout.fillWidth: true
                Layout.preferredWidth: root.plugin.s(130)
                visible: root.allDay
                raised: true
                horizontalPadding: root.plugin.s(4)
                textColor: root.upsideDown ? root.plugin.theme.red : root.plugin.theme.text
                main: root.main
                day: root.endDay
                onPicked: day => root.endDay = day
            }

            TimeField {
                boundsItem: root.parent
                Layout.preferredWidth: root.plugin.s(104)
                visible: !root.allDay
                baseColor: root.plugin.theme.surface0
                main: root.main
                minute: root.from
                onPicked: minute => {
                    const end = root.endDay * 1440 + root.to + minute - root.from;
                    root.from = minute;
                    root.endDay = Math.floor(end / 1440);
                    root.to = end % 1440;
                }
            }

            TimeField {
                boundsItem: root.parent
                Layout.preferredWidth: root.plugin.s(104)
                visible: !root.allDay
                baseColor: root.plugin.theme.surface0
                textColor: root.upsideDown ? root.plugin.theme.red : root.plugin.theme.text
                main: root.main
                minute: root.to
                onPicked: minute => {
                    root.endDay = minute === 0 ? root.day + 1 : root.day;
                    root.to = minute;
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(6)

            PluginDropdown {
                boundsItem: root.parent
                id: calendars

                Layout.fillWidth: true
                baseColor: root.plugin.theme.surface0
                options: root.main.writable.map(one => one.name)
                onValueChanged: index => root.calendar = root.main.writable[index].id

                Binding {
                    target: calendars
                    property: "currentIndex"
                    value: root.main.writable.findIndex(one => one.id === root.calendar)
                }
            }

            Caption {
                plugin: root.plugin
                text: root.plugin.t("all_day", "All day")
            }

            PluginSwitch {
                baseColor: root.plugin.theme.surface0
                checked: root.before.allDay
                onToggled: checked => root.allDay = checked
            }
        }

        RowLayout {
            Layout.fillWidth: true
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(8)

            PluginButton {
                text: root.plugin.t("more_options", "More options")
                accentColor: root.plugin.theme.surface0
                onClicked: root.main.expand(root.form())
            }

            Item {
                Layout.fillWidth: true
            }

            LoaderIcon {
                Layout.preferredWidth: root.plugin.s(24)
                Layout.preferredHeight: root.plugin.s(24)
                visible: root.busy
                running: visible
                accentColor: root.plugin.theme.mauve
            }

            PluginButton {
                text: root.plugin.t("save", "Save")
                accentColor: root.plugin.theme.mauve
                textColor: root.plugin.theme.base
                opacity: root.busy || root.upsideDown ? 0.5 : 1
                onClicked: root.save()
            }
        }
    }
}
