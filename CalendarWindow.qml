import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

PluginWindow {
    id: root

    readonly property var main: plugin.main
    readonly property bool usable: main.allowed && !main.missing
    readonly property bool dialog: (main.draft !== null && !main.draft.quick) || main.asking !== null || helping
    property bool helping: false
    readonly property bool narrow: panel.width < plugin.s(1040)
    property bool sidebarShown: true
    property real intro: 0
    property point anchorPoint: Qt.point(-1, -1)
    property real anchorWidth: 0
    property var menuEvent: null
    property point menuPoint
    property int listedDay: -1

    screen: main.windowScreen && Quickshell.screens.indexOf(main.windowScreen) >= 0 ? main.windowScreen : plugin.shell.focusedScreen
    layer: "overlay"
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.keyboardFocus: main.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function leave() {
        main.leaving = true;
    }

    function back() {
        if (helping) helping = false;
        else if (main.asking !== null) main.dismiss();
        else if (main.draft !== null) (quick.item || editor.item).children[0].leave();
        else if (search.hasFocus) {
            search.text = "";
            main.closeSearch();
            search.releaseFocus();
        } else if (menuEvent !== null) menuEvent = null;
        else if (main.opened !== null) main.opened = null;
        else if (listedDay >= 0) listedDay = -1;
        else if (main.query !== "") main.closeSearch();
        else leave();
    }

    function closeDropdown(item) {
        if (item.isOpen === true && item.closePopup) {
            item.closePopup();
            return true;
        }
        return Array.from(item.children).some(closeDropdown);
    }

    function anchorTo(item, x, y, width) {
        const at = item.mapToItem(panel, x, y);
        anchorPoint = Qt.point(at.x, at.y);
        anchorWidth = Math.min(width, panel.width - at.x);
    }

    function besideX(width) {
        const gap = plugin.s(10);
        if (anchorPoint.x < 0) return (panel.width - width) / 2;
        if (anchorPoint.x + anchorWidth + gap + width < panel.width - gap) return anchorPoint.x + anchorWidth + gap;
        return anchorPoint.x - gap - width > gap ? anchorPoint.x - gap - width : (panel.width - width) / 2;
    }

    function besideY(height) {
        const edge = plugin.s(16);
        return Math.max(edge, Math.min(panel.height - height - edge, anchorPoint.y < 0 ? (panel.height - height) / 2 : anchorPoint.y));
    }

    function choose(event, item) {
        anchorTo(item, 0, 0, item.width);
        listedDay = -1;
        main.opened = { "event": event };
    }

    function showMenu(event, item, mouse) {
        menuPoint = item.mapToItem(panel, mouse.x, mouse.y);
        menuEvent = event;
    }

    function list(day, item) {
        anchorTo(item, 0, 0, item.width);
        listedDay = day;
    }

    Component.onCompleted: {
        main.leaving = false;
        main.windowShown = true;
        introAnim.start();
    }
    Component.onDestruction: {
        if (!main) return;
        main.windowShown = false;
        main.leaving = false;
        main.opened = null;
        main.draft = null;
        if (main.asking !== null) main.dismiss();
        main.closeSearch();
    }

    Connections {
        target: root.main

        function onLeavingChanged() {
            if (root.main.leaving) {
                introAnim.stop();
                exitAnim.start();
            } else {
                exitAnim.stop();
                introAnim.start();
            }
        }

        function onOpenedChanged() {
            if (root.main.opened === null) root.anchorPoint = Qt.point(-1, -1);
        }

        function onConnectedChanged() {
            root.listedDay = -1;
            root.menuEvent = null;
            root.helping = false;
        }

        function onDayChanged() {
            root.turn();
        }

        function onViewChanged() {
            root.turn();
        }
    }

    function turn() {
        const direction = main.slide;
        main.slide = 0;
        main.opened = null;
        listedDay = -1;
        menuEvent = null;
        turnAnim.stop();
        sheet.shift = plugin.s(36) * direction * (root.plugin.shell.rtl ? -1 : 1);
        sheet.opacity = direction === 0 ? 0.4 : 0;
        turnAnim.start();
    }

    ParallelAnimation {
        id: turnAnim

        NumberAnimation { target: sheet; property: "shift"; to: 0; duration: 260; easing.type: Easing.OutCubic }
        NumberAnimation { target: sheet; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: introAnim

        target: root
        property: "intro"
        to: 1
        duration: 500
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: exitAnim

        NumberAnimation {
            target: root
            property: "intro"
            to: 0
            duration: 170
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: root.close()
        }
    }

    component Key: Shortcut {
        property bool always: false

        enabled: always || (root.main.connected && !root.dialog && root.main.draft === null && !search.hasFocus)
    }

    Key { sequence: "Escape"; always: true; onActivated: root.back() }
    Key { sequences: ["D", "1"]; onActivated: root.main.setView("day") }
    Key { sequences: ["W", "2"]; onActivated: root.main.setView("week") }
    Key { sequences: ["M", "3"]; onActivated: root.main.setView("month") }
    Key { sequences: ["Y", "4"]; onActivated: root.main.setView("year") }
    Key { sequences: ["A", "5"]; onActivated: root.main.setView("schedule") }
    Key { sequence: "T"; onActivated: root.main.day = root.main.today }
    Key { sequences: ["J", "N", root.plugin.shell.rtl ? "Left" : "Right"]; onActivated: root.main.step(1) }
    Key { sequences: ["K", "P", root.plugin.shell.rtl ? "Right" : "Left"]; onActivated: root.main.step(-1) }
    Key { sequence: "C"; onActivated: root.main.createNow() }
    Key { sequence: "R"; onActivated: root.main.refresh() }
    Key { sequence: "?"; onActivated: root.helping = true }
    Key { sequence: "/"; onActivated: search.forceInputFocus() }
    Key { sequence: "E"; onActivated: if (root.main.opened && root.main.canEdit(root.main.opened.event)) root.main.edit(root.main.opened.event) }
    Key { sequences: ["Delete", "Backspace"]; onActivated: if (root.main.opened && root.main.canChange(root.main.opened.event)) root.main.remove(root.main.opened.event) }

    Variants {
        model: root.main.leaving ? [] : Quickshell.screens.filter(screen => screen !== root.screen)

        PanelWindow {
            required property var modelData

            screen: modelData
            color: "transparent"
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.leave()
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.leave()
    }

    PluginCard {
        id: panel

        anchors.centerIn: parent
        width: Math.min(parent.width - root.plugin.s(48), root.plugin.s(2000))
        height: Math.min(parent.height - root.plugin.s(48), root.plugin.s(1300))
        baseColor: root.plugin.theme.base
        opacity: root.intro
        scale: 0.96 + 0.04 * root.intro
        Keys.onEscapePressed: root.closeDropdown(panel)

        MouseArea {
            anchors.fill: parent
        }

        RowLayout {
            id: header

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.plugin.s(16)
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(8)

            PluginIconButton {
                visible: root.main.connected
                icon: "󰍜"
                onClicked: root.sidebarShown = !root.sidebarShown
            }

            PluginButton {
                visible: root.main.connected
                text: root.plugin.t("today", "Today")
                accentColor: root.plugin.theme.surface0
                onClicked: root.main.day = root.main.today
            }

            PluginIconButton {
                visible: root.main.connected
                icon: root.plugin.shell.rtl ? "󰅂" : "󰅁"
                onClicked: root.main.step(-1)
            }

            PluginIconButton {
                visible: root.main.connected
                icon: root.plugin.shell.rtl ? "󰅁" : "󰅂"
                onClicked: root.main.step(1)
            }

            Caption {
                plugin: root.plugin
                Layout.fillWidth: true
                Layout.leftMargin: root.plugin.s(8)
                Layout.rightMargin: root.plugin.s(8)
                font.pixelSize: root.plugin.s(18)
                font.bold: true
                text: {
                    if (!root.main.connected) return root.plugin.name;
                    const day = root.main.day;
                    const locale = root.main.locale;
                    if (root.main.view === "year") return String(Dates.date(day).getFullYear());
                    if (root.main.view === "day") return Dates.longDay(day, locale) + ", " + Dates.date(day).getFullYear();
                    if (root.main.view !== "week") return Dates.monthTitle(Dates.month(day), locale);
                    const first = Dates.weekStart(day, root.main.firstDay);
                    const week = root.plugin.setting("weekNumbers") ? " · " + root.plugin.t("week_number", "Week {n}").replace("{n}", Dates.week(first + (7 - root.main.firstDay) % 7)) : "";
                    const from = Dates.month(first);
                    const to = Dates.month(first + 6);
                    if (from === to) return Dates.monthTitle(from, locale) + week;
                    const short_ = index => Dates.monthName(index, locale, Locale.ShortFormat);
                    return short_(from) + (Math.floor(from / 12) !== Math.floor(to / 12) ? " " + Math.floor(from / 12) : "") + " – " + short_(to) + " " + Math.floor(to / 12) + week;
                }
            }

            PluginInput {
                id: search

                Layout.preferredWidth: root.plugin.s(root.narrow ? 150 : 230)
                visible: root.main.connected
                baseColor: root.plugin.theme.surface0
                leadingIcon: "󰍉"
                showClearButton: true
                placeholderText: root.plugin.t("search", "Search events")
                onAccepted: text => root.main.search(text)
                onCleared: root.main.closeSearch()

                Connections {
                    target: root.main

                    function onQueryChanged() {
                        if (root.main.query === "" && search.text !== "") search.text = "";
                    }
                }
            }

            Repeater {
                model: root.main.connected ? [["day", root.plugin.t("view_day", "Day")], ["week", root.plugin.t("view_week", "Week")], ["month", root.plugin.t("view_month", "Month")], ["year", root.plugin.t("view_year", "Year")], ["schedule", root.plugin.t("view_schedule", "Schedule")]] : []

                delegate: PluginButton {
                    required property var modelData
                    readonly property bool on: root.main.view === modelData[0] && root.main.query === ""

                    horizontalPadding: root.plugin.s(root.narrow ? 8 : 14)
                    text: modelData[1]
                    accentColor: on ? root.plugin.theme.mauve : root.plugin.theme.surface0
                    textColor: on ? root.plugin.theme.base : root.plugin.theme.text
                    onClicked: root.main.setView(modelData[0])
                }
            }

            PluginIconButton {
                visible: root.main.connected
                icon: "󰑐"
                opacity: root.main.loading || root.main.saving ? 0.5 : 1
                onClicked: root.main.refresh()
            }

            PluginIconButton {
                icon: "󰅖"
                onClicked: root.leave()
            }
        }

        PluginCard {
            id: banner

            readonly property bool shown: root.main.connected && root.main.problem !== ""

            anchors.top: header.bottom
            anchors.topMargin: root.plugin.s(12)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.plugin.s(16)
            anchors.rightMargin: root.plugin.s(16)
            height: shown ? root.plugin.s(48) : 0
            visible: shown

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.plugin.s(16)
                anchors.rightMargin: root.plugin.s(8)
                layoutDirection: root.plugin.shell.layoutDirection
                spacing: root.plugin.s(8)

                PluginIcon {
                    text: "󰀦"
                    color: root.plugin.theme.peach
                }

                Caption {
                    plugin: root.plugin
                    Layout.fillWidth: true
                    text: root.main.problemText + (root.main.updated > 0 ? ". " + root.plugin.t("updated", "Last updated: {time}").replace("{time}", (Dates.num(new Date(root.main.updated)) === root.main.today ? "" : Dates.shortDay(Dates.num(new Date(root.main.updated)), root.main.locale) + ", ") + Dates.time(root.main.updated, root.main.locale, root.main.twelve)) : "")
                }

                PluginButton {
                    visible: root.main.problem === "api_off"
                    text: root.plugin.t("open_page", "Open the page")
                    accentColor: root.plugin.theme.mauve
                    textColor: root.plugin.theme.base
                    onClicked: root.plugin.openUrl(root.main.apiUrl)
                }

                PluginButton {
                    text: root.plugin.t("retry", "Try again")
                    accentColor: root.plugin.theme.surface1
                    onClicked: root.main.refresh()
                }
            }
        }

        RowLayout {
            anchors.top: banner.shown ? banner.bottom : header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: root.plugin.s(16)
            layoutDirection: root.plugin.shell.layoutDirection
            spacing: root.plugin.s(16)

            Loader {
                Layout.preferredWidth: root.plugin.s(236)
                Layout.fillHeight: true
                active: root.main.connected && root.sidebarShown && !root.narrow
                visible: active
                sourceComponent: Sidebar {
                    main: root.main
                    onHelp: root.helping = true
                }
            }

            PluginCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: root.main.connected

                clip: true

                Item {
                    id: sheet

                    property real shift: 0

                    x: root.plugin.s(4) + shift
                    y: root.plugin.s(4)
                    width: parent.width - root.plugin.s(8)
                    height: parent.height - root.plugin.s(8)

                    Loader {
                        id: page

                        anchors.fill: parent

                        readonly property string name: !root.main.connected ? "" : (root.main.query !== "" ? "schedule" : root.main.view)
                        readonly property string key: name + (root.main.query !== "" ? " " + (root.main.found !== null) : "")

                        active: root.main.connected
                        sourceComponent: ({ "day": dayView, "week": weekView, "month": monthView, "year": yearView, "schedule": key === "schedule true" ? results : schedule })[name] || null
                    }
                }
            }

            Loader {
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: !root.main.connected && root.usable && root.main.account !== null
                visible: active
                sourceComponent: Welcome {
                    main: root.main
                    onPickFile: files.active = true
                }
            }

            PluginText {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !root.usable
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
                color: root.plugin.theme.subtext0
                text: root.main.missing ? root.plugin.t("no_python", "Install python3 to use this plugin") : root.plugin.t("blocked", "Allow this plugin to run programs and use the internet in its settings")
            }
        }

        Component {
            id: dayView

            TimeGrid {
                main: root.main
                count: 1
                onSpotted: (x, y, width) => root.anchorTo(page.item, x, y, width)
                onChosen: (event, item) => root.choose(event, item)
                onMenu: (event, item, mouse) => root.showMenu(event, item, mouse)
            }
        }

        Component {
            id: weekView

            TimeGrid {
                main: root.main
                onSpotted: (x, y, width) => root.anchorTo(page.item, x, y, width)
                onChosen: (event, item) => root.choose(event, item)
                onMenu: (event, item, mouse) => root.showMenu(event, item, mouse)
            }
        }

        Component {
            id: monthView

            MonthGrid {
                main: root.main
                onSpotted: (x, y, width) => root.anchorTo(page.item, x, y, width)
                onListed: (day, item) => root.list(day, item)
                onChosen: (event, item) => root.choose(event, item)
                onMenu: (event, item, mouse) => root.showMenu(event, item, mouse)
            }
        }

        Component {
            id: yearView

            YearView {
                main: root.main
                onListed: (day, item) => root.list(day, item)
            }
        }

        Component {
            id: schedule

            ScheduleView {
                main: root.main
                onChosen: (event, item) => root.choose(event, item)
                onMenu: (event, item, mouse) => root.showMenu(event, item, mouse)
            }
        }

        Component {
            id: results

            ScheduleView {
                main: root.main
                onChosen: (event, item) => root.choose(event, item)
                onMenu: (event, item, mouse) => root.showMenu(event, item, mouse)
            }
        }

        MouseArea {
            anchors.fill: parent
            visible: root.main.opened !== null || root.listedDay >= 0 || (root.main.draft !== null && root.main.draft.quick)
            acceptedButtons: Qt.AllButtons
            onPressed: {
                if (root.main.draft !== null) {
                    quick.item.children[0].leave();
                    return;
                }
                root.main.opened = null;
                root.listedDay = -1;
            }
            onWheel: wheel => wheel.accepted = true
        }

        Loader {
            anchors.fill: parent
            active: root.listedDay >= 0
            sourceComponent: Item {
                DayList {
                    x: root.besideX(width)
                    y: root.besideY(height)
                    main: root.main
                    day: root.listedDay
                    onChosen: (event, item) => root.choose(event, item)
                    onMenu: (event, item, mouse) => root.showMenu(event, item, mouse)
                    onOpened: {
                        root.main.day = day;
                        root.main.setView("day");
                        root.listedDay = -1;
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: root.main.opened !== null
            sourceComponent: Item {
                EventCard {
                    x: root.besideX(width)
                    y: root.besideY(height)
                    main: root.main
                    event: root.main.opened.event
                }
            }
        }

        Loader {
            id: quick

            anchors.fill: parent
            active: root.main.draft !== null && root.main.draft.quick
            sourceComponent: Item {
                QuickEditor {
                    x: root.besideX(width)
                    y: root.besideY(height)
                    main: root.main
                    before: root.main.draft
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            visible: root.menuEvent !== null
            acceptedButtons: Qt.AllButtons
            onPressed: root.menuEvent = null
        }

        Loader {
            anchors.fill: parent
            active: root.menuEvent !== null
            sourceComponent: Item {
                EventMenu {
                    x: Math.min(root.menuPoint.x, panel.width - width - root.plugin.s(16))
                    y: Math.min(root.menuPoint.y, panel.height - height - root.plugin.s(16))
                    main: root.main
                    event: root.menuEvent
                    onClosed: root.menuEvent = null
                }
            }
        }

        Rectangle {
            id: scrim

            anchors.fill: parent
            radius: panel.radius
            color: "black"
            opacity: root.dialog ? 0.5 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }

            MouseArea {
                anchors.fill: parent
                enabled: root.dialog
                onClicked: root.helping = false
                onWheel: wheel => wheel.accepted = true
            }
        }

        Loader {
            anchors.fill: parent
            active: root.helping
            sourceComponent: Item {
                ShortcutList {
                    anchors.centerIn: parent
                    main: root.main
                }
            }
        }

        Loader {
            id: editor

            anchors.fill: parent
            active: root.main.draft !== null && !root.main.draft.quick
            sourceComponent: Item {
                EventEditor {
                    anchors.centerIn: parent
                    main: root.main
                    before: root.main.draft
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: panel.radius
            color: "black"
            opacity: root.main.asking !== null && editor.active ? 0.5 : 0
            visible: opacity > 0

            MouseArea {
                anchors.fill: parent
            }
        }

        Loader {
            anchors.fill: parent
            active: root.main.asking !== null
            sourceComponent: Item {
                Ask {
                    id: ask

                    anchors.centerIn: parent
                    main: root.main
                    question: root.main.asking
                    opacity: 0
                    enabled: opacity === 1

                    NumberAnimation on opacity {
                        to: 1
                        duration: 220
                    }
                }
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.plugin.s(28)
            width: Math.min(note.implicitWidth + (undo.visible ? undo.width + root.plugin.s(12) : 0) + root.plugin.s(32), panel.width - root.plugin.s(64))
            height: Math.max(note.height, root.plugin.s(20)) + root.plugin.s(24)
            radius: Math.min(root.plugin.theme.borderRadius, height / 2)
            color: root.plugin.theme.surface2
            opacity: root.main.message !== "" ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Caption {
                plugin: root.plugin
                id: note

                anchors.verticalCenter: parent.verticalCenter
                x: root.plugin.s(16) + (undo.visible && root.plugin.shell.rtl ? undo.width + root.plugin.s(12) : 0)
                width: parent.width - root.plugin.s(32) - (undo.visible ? undo.width + root.plugin.s(12) : 0)
                wrapMode: Text.Wrap
                maximumLineCount: 3
                Component.onCompleted: text = root.main.message
            }

            PluginButton {
                id: undo

                anchors.verticalCenter: parent.verticalCenter
                x: root.plugin.shell.rtl ? root.plugin.s(8) : parent.width - width - root.plugin.s(8)
                visible: root.main.undoing !== null
                text: root.plugin.t("undo", "Undo")
                accentColor: root.plugin.theme.mauve
                textColor: root.plugin.theme.base
                implicitHeight: root.plugin.s(28)
                onClicked: {
                    const run = root.main.undoing;
                    root.main.message = "";
                    run();
                }
            }

            Connections {
                target: root.main

                function onMessageChanged() {
                    if (root.main.message === "") return;
                    note.text = root.main.message;
                    hideNote.restart();
                }
            }

            Timer {
                id: hideNote

                interval: 5000
                onTriggered: root.main.message = ""
            }
        }
    }

    Loader {
        id: files

        active: false
        sourceComponent: FilePicker {
            rootObj: root
            titleText: root.plugin.t("choose_file", "Choose the file")
            nameFilters: ["*.json"]
            onFileSelected: path => root.main.setClient({ "path": String(path).replace(/^file:\/\//, "") }, done => { if (done) root.main.signIn(); })
            onClosed: Qt.callLater(() => files.active = false)
        }
        onLoaded: item.openWithOptionalPath("")
    }
}
