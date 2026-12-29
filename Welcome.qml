import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.reusables
import qs.sdk

Flickable {
    id: root

    property var main: null
    readonly property var plugin: main.plugin
    readonly property bool known: main.account !== null && main.account.client

    signal pickFile()

    contentHeight: Math.max(height, content.implicitHeight + plugin.s(48))
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    ScrollBar.vertical: StyledScrollBar {
            visible: size < 1
        }

    component Step: PluginCard {
        id: step

        property int number: 1
        property alias text: words.text
        default property alias controls: row.data

        Layout.fillWidth: true
        implicitHeight: line.implicitHeight + root.plugin.s(28)

        RowLayout {
            id: line

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: root.plugin.s(16)
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(14)

            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: root.plugin.s(28)
                implicitHeight: implicitWidth
                radius: width / 2
                color: root.plugin.theme.mauve

                PluginText {
                    anchors.centerIn: parent
                    text: step.number
                    font.bold: true
                    color: root.plugin.theme.base
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.plugin.s(10)

                Caption {
                    plugin: root.plugin
                    id: words

                    Layout.fillWidth: true
                    Layout.topMargin: root.plugin.s(5)
                    font.pixelSize: root.plugin.s(13)
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    id: row

                    Layout.fillWidth: true
                    layoutDirection: root.plugin.shell.layoutDirection
                    spacing: root.plugin.s(8)
                }
            }
        }
    }

    ColumnLayout {
        id: content

        anchors.centerIn: parent
        width: Math.min(root.plugin.s(620), root.width - root.plugin.s(48))
        spacing: root.plugin.s(10)

        PluginIcon {
            Layout.alignment: Qt.AlignHCenter
            text: "󰸗"
            font.pixelSize: root.plugin.s(48)
            color: root.plugin.theme.mauve
        }

        PluginText {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: root.plugin.t("connect", "Connect Google Calendar")
            font.pixelSize: root.plugin.s(20)
            font.bold: true
            wrapMode: Text.Wrap
        }

        PluginText {
            Layout.fillWidth: true
            Layout.bottomMargin: root.plugin.s(10)
            horizontalAlignment: Text.AlignHCenter
            text: root.known ? root.plugin.t("welcome_ready", "Google opens in your browser and asks for your permission. The sign-in is kept only on this computer.")
                : root.plugin.t("welcome_setup", "Google wants every app to have its own key. Yours is free, takes about two minutes, and only you can use it.")
            color: root.plugin.theme.subtext0
            wrapMode: Text.Wrap
        }

        Step {
            visible: !root.known
            number: 1
            text: root.plugin.t("step_client", "Open Google's page, choose Desktop app, press Continue and then Download JSON")

            PluginButton {
                icon: "󰏌"
                text: root.plugin.t("open_page", "Open the page")
                accentColor: root.plugin.theme.surface1
                onClicked: root.plugin.openUrl(root.main.setupUrl)
            }
        }

        Step {
            visible: !root.known
            number: 2
            text: root.plugin.t("step_api", "Turn on the Google Calendar API in the same project")

            PluginButton {
                icon: "󰏌"
                text: root.plugin.t("open_page", "Open the page")
                accentColor: root.plugin.theme.surface1
                onClicked: root.plugin.openUrl(root.main.apiUrl)
            }
        }

        Step {
            visible: !root.known
            number: 3
            text: root.plugin.t("step_file", "Choose the file you downloaded, or paste the two values from Google's page")

            PluginButton {
                icon: "󰈔"
                text: root.plugin.t("choose_file", "Choose the file")
                accentColor: root.plugin.theme.mauve
                textColor: root.plugin.theme.base
                onClicked: root.pickFile()
            }

            PluginInput {
                id: clientId

                Layout.fillWidth: true
                placeholderText: root.plugin.t("client_id", "Client ID")
                hasError: root.main.problem === "bad_id"
                onAccepted: secret.forceInputFocus()
            }

            PluginInput {
                id: secret

                Layout.fillWidth: true
                masked: true
                placeholderText: root.plugin.t("client_secret", "Client secret")
                onAccepted: use.use()
            }

            PluginIconButton {
                id: use

                function use() {
                    if (clientId.text.trim() !== "") root.main.setClient({ "id": clientId.text, "secret": secret.text }, done => { if (done) root.main.signIn(); });
                }

                icon: root.plugin.shell.rtl ? "󰁍" : "󰁔"
                accentColor: root.plugin.theme.surface1
                onClicked: use()
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: root.known
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(8)

            LoaderIcon {
                Layout.preferredWidth: root.plugin.s(28)
                Layout.preferredHeight: root.plugin.s(28)
                visible: root.main.signingIn
                running: visible
                accentColor: root.plugin.theme.mauve
            }

            PluginText {
                visible: root.main.signingIn
                text: root.plugin.t("waiting", "Waiting for your browser")
                color: root.plugin.theme.subtext0
            }

            PluginButton {
                visible: root.main.signingIn && root.main.signInUrl !== ""
                icon: "󰆏"
                text: root.plugin.t("copy_link", "Copy link")
                accentColor: root.plugin.theme.surface0
                onClicked: root.main.copy(root.main.signInUrl)
            }

            PluginButton {
                visible: root.main.signingIn
                text: root.plugin.t("cancel", "Cancel")
                accentColor: root.plugin.theme.surface0
                onClicked: root.main.cancelSignIn()
            }

            PluginButton {
                visible: !root.main.signingIn
                implicitHeight: root.plugin.s(40)
                text: root.plugin.t("sign_in", "Sign in with Google")
                textFontSize: root.plugin.s(13)
                accentColor: root.plugin.theme.mauve
                textColor: root.plugin.theme.base
                onClicked: root.main.signIn()
            }

            PluginButton {
                visible: !root.main.signingIn
                implicitHeight: root.plugin.s(40)
                text: root.plugin.t("other_client", "Use another key")
                accentColor: root.plugin.theme.surface0
                onClicked: root.main.forgetClient()
            }
        }

        PluginText {
            Layout.fillWidth: true
            Layout.topMargin: root.plugin.s(6)
            visible: root.main.problem !== ""
            horizontalAlignment: Text.AlignHCenter
            text: root.main.problemText
            color: root.plugin.theme.red
            wrapMode: Text.Wrap
        }
    }
}
