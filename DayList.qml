import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

PluginCard {
    id: root

    property var main: null
    property int day: 0
    readonly property var plugin: main.plugin
    readonly property real maxHeight: parent ? parent.height * 0.7 : 0

    signal chosen(var event, var item)
    signal menu(var event, var item, var mouse)
    signal opened()

    width: plugin.s(280)
    height: Math.min(maxHeight, head.height + list.contentHeight + plugin.s(30))
    baseColor: plugin.theme.base

    MouseArea {
        anchors.fill: parent
        onWheel: wheel => wheel.accepted = true
    }

    PluginButton {
        id: head

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(10)
        text: Dates.longDay(root.day, root.main.locale)
        textFontSize: root.plugin.s(13)
        accentColor: root.plugin.theme.surface0
        onClicked: root.opened()
    }

    ListView {
        id: list

        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(10)
        clip: true
        spacing: root.plugin.s(3)
        boundsBehavior: Flickable.StopAtBounds
        model: root.main.between(root.day, root.day)
        ScrollBar.vertical: StyledScrollBar {
            visible: size < 1
        }

        footer: Caption {
            plugin: root.plugin
            width: list.width
            height: visible ? root.plugin.s(28) : 0
            visible: list.count === 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.plugin.t("nothing", "Nothing planned")
            color: root.plugin.theme.subtext0
        }

        delegate: EventChip {
            id: chip

            required property var modelData

            width: list.width
            height: root.plugin.s(26)
            main: root.main
            event: modelData
            plain: !event.band
            hoverFill: root.plugin.theme.surface0
            still: true
            cutStart: event.first < root.day
            cutEnd: event.last > root.day
            onClicked: root.chosen(event, chip)
            onMenu: mouse => root.menu(event, chip, mouse)
        }
    }
}
