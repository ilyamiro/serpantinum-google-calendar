import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

PluginCard {
    id: root

    property var main: null
    property var event: null
    readonly property var plugin: main.plugin
    readonly property string answer: main.answer(event)
    readonly property var calendar: main.calendars.find(one => one.id === event.cal) || { "name": "", "minutes": [] }
    readonly property var reminders: event.minutes || (event.allDay ? [] : calendar.minutes)
    readonly property real maxHeight: parent ? parent.height - plugin.s(48) : 0

    component Line: RowLayout {
        property alias icon: sign.text

        Layout.fillWidth: true
        layoutDirection: root.plugin.shell.layoutDirection
        spacing: root.plugin.s(12)

        PluginIcon {
            id: sign

            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: root.plugin.s(20)
            color: root.plugin.theme.subtext0
        }
    }

    component Action: PluginIconButton {
        size: root.plugin.s(30)
        iconFontSize: root.plugin.s(15)
        accentColor: root.plugin.theme.surface0
    }

    width: plugin.s(400)
    height: Math.min(maxHeight, body.implicitHeight + actions.height + plugin.s(44))
    baseColor: plugin.theme.base

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: wheel => wheel.accepted = true
    }

    RowLayout {
        id: actions

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(14)
        layoutDirection: root.plugin.shell.layoutDirection
        spacing: root.plugin.s(6)

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            text: root.calendar.name
            font.pixelSize: root.plugin.s(11)
            color: root.plugin.theme.subtext0
        }

        Action {
            visible: root.main.canEdit(root.event)
            icon: "󰏫"
            onClicked: root.main.edit(root.event)
        }

        Action {
            visible: root.main.canChange(root.event)
            icon: "󰩺"
            onClicked: root.main.remove(root.event)
        }

        Action {
            visible: root.event.link !== ""
            icon: "󰏌"
            onClicked: root.plugin.openUrl(root.event.link)
        }

        Action {
            icon: "󰅖"
            onClicked: root.main.opened = null
        }
    }

    Flickable {
        id: flick

        anchors.top: actions.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(14)
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: StyledScrollBar {
            visible: size < 1
        }

        ColumnLayout {
            id: body

            width: flick.width
            spacing: root.plugin.s(12)

            RowLayout {
                Layout.fillWidth: true
                layoutDirection: root.plugin.shell.layoutDirection
                spacing: root.plugin.s(12)

                Rectangle {
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: root.plugin.s(5)
                    Layout.leftMargin: root.plugin.s(3)
                    Layout.rightMargin: root.plugin.s(3)
                    implicitWidth: root.plugin.s(14)
                    implicitHeight: implicitWidth
                    radius: root.plugin.s(4)
                    color: root.main.tone(root.event)
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(3)

                    Caption {
                        plugin: root.plugin
                        Layout.fillWidth: true
                        text: root.main.title(root.event)
                        font.pixelSize: root.plugin.s(18)
                        font.bold: true
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                    }

                    Caption {
                        plugin: root.plugin
                        Layout.fillWidth: true
                        text: Dates.range(root.event, root.main.locale, root.main.twelve)
                        wrapMode: Text.Wrap
                        color: root.plugin.theme.subtext0
                    }

                    Caption {
                        plugin: root.plugin
                        Layout.fillWidth: true
                        visible: root.event.series !== ""
                        text: root.plugin.t("repeats", "Repeats")
                        color: root.plugin.theme.subtext0
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: root.plugin.shell.rtl ? 0 : root.plugin.s(32)
                Layout.rightMargin: root.plugin.shell.rtl ? root.plugin.s(32) : 0
                visible: root.event.meet !== ""
                layoutDirection: root.plugin.shell.layoutDirection
                spacing: root.plugin.s(6)

                PluginButton {
                    icon: "󰍫"
                    text: root.plugin.t("join", "Join")
                    accentColor: root.plugin.theme.mauve
                    textColor: root.plugin.theme.base
                    onClicked: root.plugin.openUrl(root.event.meet)
                }

                PluginIconButton {
                    icon: "󰆏"
                    accentColor: root.plugin.theme.surface0
                    onClicked: {
                        root.main.copy(root.event.meet);
                        root.main.say(root.plugin.t("copied", "Link copied"));
                    }
                }

                Item {
                    Layout.fillWidth: true
                }
            }

            Line {
                visible: root.event.place !== ""
                icon: "󰍎"

                Caption {
                    plugin: root.plugin
                    Layout.fillWidth: true
                    text: root.event.place
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    font.underline: placeArea.containsMouse

                    MouseArea {
                        id: placeArea

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.plugin.openUrl(/^https?:\/\/\S+$/.test(root.event.place) ? root.event.place : "https://www.google.com/maps/search/?api=1&query=" + encodeURIComponent(root.event.place))
                    }
                }
            }

            Line {
                visible: root.event.guests.length > 0
                icon: "󰡉"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(5)

                    Caption {
                        plugin: root.plugin
                        Layout.fillWidth: true
                        text: [["accepted", root.plugin.t("yes", "Yes")], ["declined", root.plugin.t("no", "No")], ["tentative", root.plugin.t("maybe", "Maybe")], ["needsAction", root.plugin.t("no_answer", "No answer")]].map(kind => [kind[1], root.event.guests.filter(guest => guest.answer === kind[0]).length]).filter(kind => kind[1] > 0).map(kind => kind[0] + ": " + kind[1]).join(" · ")
                        color: root.plugin.theme.subtext0
                    }

                    Repeater {
                        model: root.event.guests.slice(0, 50)

                        delegate: RowLayout {
                            id: guest

                            required property var modelData
                            readonly property var look: ({
                                "accepted": ["󰄬", root.plugin.theme.green],
                                "declined": ["󰅖", root.plugin.theme.red],
                                "tentative": ["󰋗", root.plugin.theme.peach]
                            })[modelData.answer] || ["󰇘", root.plugin.theme.subtext0]

                            Layout.fillWidth: true
                            layoutDirection: root.plugin.shell.layoutDirection
                            spacing: root.plugin.s(8)

                            Caption {
                                plugin: root.plugin
                                Layout.fillWidth: true
                                text: (guest.modelData.name || guest.modelData.email) + (guest.modelData.host ? " · " + root.plugin.t("organizer", "Organizer") : (guest.modelData.optional ? " · " + root.plugin.t("optional", "Optional") : ""))
                            }

                            PluginIcon {
                                text: guest.look[0]
                                color: guest.look[1]
                                font.pixelSize: root.plugin.s(14)
                            }
                        }
                    }

                    Caption {
                        plugin: root.plugin
                        visible: root.event.moreGuests || root.event.guests.length > 50
                        text: root.plugin.t("more_guests", "Google shows the other guests")
                        color: root.plugin.theme.subtext0
                    }
                }
            }

            Line {
                visible: root.reminders.length > 0
                icon: "󰂚"

                Caption {
                    plugin: root.plugin
                    Layout.fillWidth: true
                    text: root.reminders.map(root.main.minuteText).join("\n")
                    wrapMode: Text.Wrap
                }
            }

            Line {
                visible: root.event.desc !== ""
                icon: "󰦨"

                PluginText {
                    Layout.fillWidth: true
                    text: Dates.links(root.event.desc.slice(0, 8000))
                    textFormat: Text.StyledText
                    font.pixelSize: root.plugin.s(12)
                    linkColor: root.plugin.theme.mauve
                    wrapMode: Text.Wrap
                    horizontalAlignment: root.plugin.shell.textAlignment
                    onLinkActivated: link => root.plugin.openUrl(link)

                    HoverHandler {
                        cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.answer !== "" && root.main.canChange(root.event) && !root.event.host.self
                layoutDirection: root.plugin.shell.layoutDirection
                spacing: root.plugin.s(6)

                Repeater {
                    model: [["accepted", root.plugin.t("yes", "Yes")], ["declined", root.plugin.t("no", "No")], ["tentative", root.plugin.t("maybe", "Maybe")]]

                    delegate: PluginButton {
                        required property var modelData
                        readonly property bool on: root.answer === modelData[0]

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: modelData[1]
                        accentColor: on ? root.plugin.theme.mauve : root.plugin.theme.surface0
                        textColor: on ? root.plugin.theme.base : root.plugin.theme.text
                        onClicked: if (!on) root.main.respond(root.event, modelData[0])
                    }
                }
            }
        }
    }
}
