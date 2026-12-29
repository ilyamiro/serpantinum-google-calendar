import QtQuick
import QtQuick.Layouts
import qs.reusables
import qs.sdk

PluginCard {
    id: root

    property var main: null
    property var question: null
    readonly property var plugin: main.plugin
    readonly property bool discarding: question.kind === "discard"
    readonly property bool deleting: question.kind === "delete" || discarding
    readonly property bool series: question.event !== null && question.event.series !== ""
    readonly property string verb: discarding ? plugin.t("discard", "Discard") : deleting ? plugin.t("delete", "Delete") : plugin.t("save", "Save")

    width: plugin.s(380)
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
        spacing: root.plugin.s(8)

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            text: root.discarding ? root.plugin.t("discard_ask", "Discard what you typed?") : root.deleting ? root.plugin.t("delete_ask", "Delete this event?") : (root.series ? root.plugin.t("change_ask", "Which events should change?") : root.plugin.t("invite_ask", "Tell the guests?"))
            font.pixelSize: root.plugin.s(16)
            font.bold: true
            wrapMode: Text.Wrap
        }

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            Layout.bottomMargin: root.plugin.s(6)
            visible: root.question.event !== null
            text: root.question.event ? root.main.title(root.question.event) : ""
            color: root.plugin.theme.subtext0
        }

        Checkbox {
            id: tell

            Layout.bottomMargin: root.plugin.s(6)
            visible: root.question.guests
            checked: true
            size: root.plugin.s(20)
            textFontSize: root.plugin.s(12)
            text: root.plugin.t("tell_guests", "Email the guests about it")
            baseColor: root.plugin.theme.surface1
        }

        Repeater {
            model: root.series ? [["one", root.plugin.t("this_event", "This event")], ["following", root.plugin.t("following_events", "This and the following events")], ["all", root.plugin.t("all_events", "All events")]].slice(root.question.whole ? 1 : 0) : [["one", root.verb]]

            delegate: PluginButton {
                required property var modelData

                Layout.fillWidth: true
                implicitHeight: root.plugin.s(38)
                text: modelData[1]
                accentColor: root.deleting ? root.plugin.theme.red : (root.series ? root.plugin.theme.surface1 : root.plugin.theme.mauve)
                textColor: root.deleting || !root.series ? root.plugin.theme.base : root.plugin.theme.text
                onClicked: root.main.settle(modelData[0], root.question.guests && tell.checked)
            }
        }

        PluginButton {
            Layout.fillWidth: true
            implicitHeight: root.plugin.s(38)
            text: root.plugin.t("cancel", "Cancel")
            onClicked: root.main.dismiss()
        }
    }
}
