import QtQuick
import Quickshell
import qs as Shell
import qs.sdk
import "Dates.js" as Dates

BarFace {
    id: root

    readonly property var main: plugin ? plugin.main : null
    readonly property string mode: plugin ? plugin.setting("barText") : "none"
    readonly property var event: main && main.connected && !isPreview ? main.upcoming : null
    readonly property bool soon: event !== null && event.first <= main.today
    readonly property string time: {
        if (isPreview) return "12:30";
        if (!soon) return "";
        return event.first < main.today ? "" : Dates.time(event.start, main.locale, main.twelve);
    }
    readonly property string text: {
        if (mode === "none" || isVertical || (!isPreview && !soon)) return "";
        if (mode === "time") return time;
        return (time + " " + (isPreview ? plugin.t("preview_event", "Lunch") : main.title(event))).trim();
    }

    onClicked: if (main && !isPreview) main.toggleWindow(barWindow.screen)
    onMiddleClicked: if (main) main.refresh()
    Component.onCompleted: count(1)
    Component.onDestruction: {
        hoverMenu.hide();
        count(-1);
    }

    function count(step) {
        if (main && !isPreview) main.faces += step;
    }

    Shell.HoverMenuController {
        id: hoverMenu

        function hide() {
            resetHover();
            isVisible = false;
        }
    }

    Item {
        parent: root
        anchors.fill: parent

        HoverHandler {
            enabled: !root.isPreview && root.main !== null
            onHoveredChanged: {
                if (!hovered) {
                    hoverMenu.itemExited();
                    return;
                }
                const point = root.anchorPointFor(root);
                const position = root.barWindow.barPosition;
                Shell.TrayMenuController.hide();
                Shell.PrivacyMenuController.hide();
                hoverMenu.hoveredItems++;
                hoverMenu.place(root.barWindow.screen, point.x, point.y, position === "right", position === "bottom", root.isVertical);
                hoverMenu.isVisible = !root.main.windowShown && !root.main.popupShown && root.main.connected;
            }
        }
    }

    Connections {
        target: root.main

        function onWindowShownChanged() {
            hoverMenu.hide();
        }

        function onPopupShownChanged() {
            hoverMenu.hide();
        }

        function onConnectedChanged() {
            hoverMenu.hide();
        }
    }

    Connections {
        target: Shell.TrayMenuController

        function onIsVisibleChanged() {
            if (Shell.TrayMenuController.isVisible) hoverMenu.hide();
        }
    }

    Connections {
        target: Shell.PrivacyMenuController

        function onIsVisibleChanged() {
            if (Shell.PrivacyMenuController.isVisible) hoverMenu.hide();
        }
    }

    Connections {
        target: root.isPreview ? null : root.barWindow

        function onBarPositionChanged() {
            hoverMenu.hide();
        }

        function onIsRevealedChanged() {
            if (!root.barWindow.isRevealed) hoverMenu.hide();
        }
    }

    LazyLoader {
        active: !root.isPreview && root.main !== null && root.barWindow !== null

        AgendaPopout {
            plugin: root.plugin
            controller: hoverMenu
            bar: root.barWindow
            onClicked: root.main.toggleWindow(root.barWindow.screen)
        }
    }

    Row {
        spacing: root.s(6)

        PluginIcon {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰸗"
            font.pixelSize: root.s(15)
            color: plugin.theme.accentColor(plugin.setting("barAccent", "text"))
        }

        PluginText {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.text !== ""
            width: Math.min(implicitWidth, root.s(180))
            text: root.text
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.pixelSize: root.s(13)
            font.bold: true
        }
    }
}
