import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

ColumnLayout {
    id: root

    property var main: null
    readonly property var plugin: main.plugin
    readonly property int first: Dates.weekStart(Dates.monthStart(mini.month), main.firstDay)
    property bool leaving: false
    property var folded: ({})

    signal help()

    spacing: plugin.s(14)

    PluginButton {
        Layout.fillWidth: true
        implicitHeight: root.plugin.s(40)
        icon: "󰐕"
        text: root.plugin.t("create", "Create")
        textFontSize: root.plugin.s(13)
        accentColor: root.plugin.theme.mauve
        textColor: root.plugin.theme.base
        onClicked: root.main.createNow()
    }

    MiniMonth {
        id: mini

        Layout.fillWidth: true
        main: root.main
        marks: root.main.marks(root.first, root.first + 41)
        from: root.main.view === "week" ? Dates.weekStart(root.main.day, root.main.firstDay) : root.main.day
        to: root.main.view === "week" ? from + 6 : from
        onPicked: day => root.main.day = day

        Connections {
            target: root.main

            function onDayChanged() {
                mini.month = Dates.month(root.main.day);
            }
        }
    }

    ListView {
        id: list

        readonly property var own: root.main.writable
        readonly property var other: root.main.calendars.filter(one => own.indexOf(one) < 0)

        function group(name, title, calendars) {
            if (calendars.length === 0) return [];
            return [{ "group": name, "title": title }].concat(root.folded[name] ? [] : calendars);
        }

        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: root.plugin.s(2)
        model: group("own", root.plugin.t("my_calendars", "My calendars"), own).concat(group("other", root.plugin.t("other_calendars", "Other calendars"), other))
        ScrollBar.vertical: StyledScrollBar {
            visible: size < 1
        }

        delegate: Rectangle {
            id: row

            required property var modelData
            readonly property bool isGroup: modelData.group !== undefined

            width: list.width
            height: root.plugin.s(32)
            radius: Math.min(root.plugin.theme.borderRadius, height / 2)
            color: area.containsMouse || only.isHoveredOrHighlighted ? root.plugin.theme.surface0 : "transparent"
            Behavior on color { ColorAnimation { duration: 150 } }

            MouseArea {
                id: area

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (row.isGroup) root.folded = Object.assign({}, root.folded, { [row.modelData.group]: !root.folded[row.modelData.group] });
                    else root.main.setShown(row.modelData, !row.modelData.on);
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.plugin.s(8)
                anchors.rightMargin: root.plugin.s(4)
                layoutDirection: root.plugin.shell.layoutDirection
                spacing: root.plugin.s(10)

                Checkbox {
                    visible: !row.isGroup
                    size: root.plugin.s(18)
                    checked: row.modelData.on === true
                    accentColor: root.main.adjust(row.modelData.color || "#4285f4")
                    baseColor: root.plugin.theme.surface1
                    checkColor: root.main.ink(accentColor)

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.main.setShown(row.modelData, !row.modelData.on)
                    }
                }

                Caption {
                    plugin: root.plugin
                    Layout.fillWidth: true
                    text: row.isGroup ? row.modelData.title : row.modelData.name
                    font.bold: row.isGroup
                    color: row.isGroup || row.modelData.on ? root.plugin.theme.text : root.plugin.theme.subtext0
                }

                PluginIcon {
                    visible: row.isGroup || row.modelData.failed === true
                    text: row.isGroup ? (root.folded[row.modelData.group] ? "󰅀" : "󰅃") : "󰀦"
                    font.pixelSize: root.plugin.s(14)
                    color: row.isGroup ? root.plugin.theme.subtext0 : root.plugin.theme.peach
                    Layout.rightMargin: root.plugin.s(6)
                    Layout.leftMargin: root.plugin.s(6)
                }

                PluginIconButton {
                    id: only

                    visible: !row.isGroup && (area.containsMouse || isHoveredOrHighlighted)
                    size: root.plugin.s(26)
                    iconFontSize: root.plugin.s(14)
                    icon: "󰈈"
                    accentColor: root.plugin.theme.surface1
                    onClicked: root.main.showOnly(row.modelData)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        layoutDirection: root.plugin.shell.layoutDirection
        spacing: root.plugin.s(8)

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            text: root.leaving ? root.plugin.t("sign_out_ask", "Sign out?") : root.main.me
            font.pixelSize: root.plugin.s(11)
            color: root.plugin.theme.subtext0
        }

        PluginButton {
            visible: root.leaving
            text: root.plugin.t("cancel", "Cancel")
            accentColor: root.plugin.theme.surface0
            onClicked: root.leaving = false
        }

        PluginIconButton {
            visible: !root.leaving
            icon: "󰌌"
            accentColor: root.plugin.theme.surface0
            onClicked: root.help()
        }

        PluginIconButton {
            icon: "󰍃"
            accentColor: root.leaving ? root.plugin.theme.red : root.plugin.theme.surface0
            textColor: root.leaving ? root.plugin.theme.base : root.plugin.theme.text
            onClicked: {
                if (root.leaving) root.main.signOut();
                else root.leaving = true;
            }
        }
    }
}
