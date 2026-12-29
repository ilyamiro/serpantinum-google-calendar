import QtQuick
import QtQuick.Layouts
import qs as Shell
import qs.sdk

PluginCard {
    id: root

    property var main: null
    property var event: null
    readonly property var plugin: main.plugin

    signal closed()

    component Entry: PluginButton {
        Layout.fillWidth: true
        contentAlignment: Shell.I18n.rtl ? Qt.AlignRight : Qt.AlignLeft
        accentColor: root.plugin.theme.base
    }

    width: plugin.s(204)
    height: content.implicitHeight + plugin.s(20)
    baseColor: plugin.theme.base

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: root.plugin.s(10)
        spacing: root.plugin.s(2)

        Grid {
            Layout.alignment: Qt.AlignHCenter
            Layout.bottomMargin: root.plugin.s(6)
            visible: root.main.canChange(root.event)
            columns: 6
            spacing: root.plugin.s(6)
            layoutDirection: Shell.I18n.layoutDirection

            Repeater {
                model: ["", "11", "4", "6", "5", "2", "10", "7", "9", "1", "3", "8"]

                delegate: Rectangle {
                    id: swatch

                    required property string modelData

                    width: root.plugin.s(24)
                    height: width
                    radius: width / 2
                    scale: area.containsMouse ? 1.12 : 1
                    color: root.main.adjust(root.main.palette[modelData] || root.main.colors[root.event.cal] || "#4285f4")
                    Behavior on scale { NumberAnimation { duration: 150 } }

                    PluginIcon {
                        anchors.centerIn: parent
                        visible: root.event.color === swatch.modelData
                        text: "󰄬"
                        font.pixelSize: root.plugin.s(14)
                        color: root.main.ink(swatch.color)
                    }

                    MouseArea {
                        id: area

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.closed();
                            if (root.event.color !== swatch.modelData) root.main.paint(root.event, swatch.modelData);
                        }
                    }
                }
            }
        }

        Entry {
            visible: root.main.canEdit(root.event)
            icon: "󰏫"
            text: root.plugin.t("edit", "Edit")
            onClicked: {
                root.closed();
                root.main.edit(root.event);
            }
        }

        Entry {
            visible: root.main.writable.length > 0
            icon: "󰆑"
            text: root.plugin.t("duplicate", "Duplicate")
            onClicked: {
                root.closed();
                root.main.duplicate(root.event);
            }
        }

        Entry {
            visible: root.event.meet !== ""
            icon: "󰍫"
            text: root.plugin.t("join", "Join")
            onClicked: {
                root.closed();
                root.plugin.openUrl(root.event.meet);
            }
        }

        Entry {
            visible: root.main.canChange(root.event)
            icon: "󰩺"
            text: root.plugin.t("delete", "Delete")
            textColor: root.plugin.theme.red
            onClicked: {
                root.closed();
                root.main.remove(root.event);
            }
        }
    }
}
