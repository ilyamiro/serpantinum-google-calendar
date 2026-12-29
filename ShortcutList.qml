import QtQuick
import QtQuick.Layouts
import qs.sdk

PluginCard {
    id: root

    property var main: null
    readonly property var plugin: main.plugin
    readonly property var rows: [
        ["D", plugin.t("view_day", "Day")], ["C", plugin.t("create", "Create")],
        ["W", plugin.t("view_week", "Week")], ["E", plugin.t("edit", "Edit")],
        ["M", plugin.t("view_month", "Month")], ["Del", plugin.t("delete", "Delete")],
        ["Y", plugin.t("view_year", "Year")], ["/", plugin.t("search", "Search events")],
        ["A", plugin.t("view_schedule", "Schedule")], ["R", plugin.t("refresh", "Refresh")],
        ["T", plugin.t("today", "Today")], ["Esc", plugin.t("close", "Close")],
        ["J", plugin.t("later", "Forward")], ["K", plugin.t("earlier", "Back")]
    ]

    width: plugin.s(460)
    height: content.implicitHeight + plugin.s(40)
    baseColor: plugin.theme.surface0

    MouseArea {
        anchors.fill: parent
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: root.plugin.s(20)
        spacing: root.plugin.s(14)

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            text: root.plugin.t("shortcuts", "Keyboard shortcuts")
            font.pixelSize: root.plugin.s(16)
            font.bold: true
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: root.plugin.s(20)
            rowSpacing: root.plugin.s(8)
            layoutDirection: root.plugin.shell.layoutDirection

            Repeater {
                model: root.rows

                delegate: RowLayout {
                    id: row

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    layoutDirection: root.plugin.shell.layoutDirection
                    spacing: root.plugin.s(10)

                    Rectangle {
                        Layout.preferredWidth: root.plugin.s(42)
                        Layout.preferredHeight: root.plugin.s(28)
                        radius: Math.min(root.plugin.theme.borderRadius, root.plugin.s(8))
                        color: root.plugin.theme.surface1

                        PluginText {
                            anchors.centerIn: parent
                            text: row.modelData[0]
                            font.pixelSize: root.plugin.s(12)
                            font.bold: true
                        }
                    }

                    Caption {
                        plugin: root.plugin
                        Layout.fillWidth: true
                        text: row.modelData[1]
                    }
                }
            }
        }
    }
}
