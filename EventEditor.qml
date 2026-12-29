import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

PluginCard {
    id: root

    property var main: null
    property var before: null
    readonly property var plugin: main.plugin
    readonly property bool fresh: before.event === null
    readonly property bool series: !fresh && before.event.series !== ""
    readonly property bool upsideDown: allDay ? endDay < day : endDay * 1440 + to < day * 1440 + from
    readonly property var rule: ruleText === "" ? null : Dates.readRule(ruleText)
    readonly property bool plainRule: rule !== null && rule.unit >= 0 && !rule.nth
    property bool busy: false
    property bool waiting: series

    property bool allDay: before.allDay
    property int day: before.day
    property int from: before.from
    property int endDay: before.endDay
    property int to: before.to
    property string calendar: before.cal
    property string color: before.color
    property string ruleText: before.rule
    property var minutes: before.minutes
    property var guests: before.guests
    property bool meet: before.meet
    property string originalRule: ""
    property string start: ""

    function remember() {
        start = JSON.stringify([allDay, day, from, endDay, to, calendar, color, minutes, guests, meet, ruleText]);
    }

    component Line: RowLayout {
        property alias icon: sign.text

        Layout.fillWidth: true
        layoutDirection: root.plugin.shell.layoutDirection
        spacing: root.plugin.s(12)

        PluginIcon {
            id: sign

            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: root.plugin.s(20)
            Layout.preferredHeight: root.plugin.s(32)
            color: root.plugin.theme.subtext0
        }
    }

    onDayChanged: if (rule !== null && plainRule && rule.place !== 0) setRule({})

    function setStart(nextDay, minute) {
        const length = (endDay - day) * 1440 + to - from;
        const end = nextDay * 1440 + minute + Math.max(0, length);
        day = nextDay;
        from = minute;
        endDay = Math.floor(end / 1440);
        to = end % 1440;
    }

    function setRule(changes) {
        const base = rule || { "every": 1, "unit": 1, "days": [], "place": 0, "nth": false, "until": 0, "count": 0 };
        ruleText = Dates.writeRule(Object.assign({}, base, { "nth": false }, changes), day, allDay);
    }

    function addGuest() {
        const found = guest.text.split(/[\s,;]+/).filter(text => text !== "");
        if (found.some(text => !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(text))) {
            guest.hasError = true;
            guest.triggerShake();
            return false;
        }
        guests = guests.concat(found.map(text => text.toLowerCase()).filter(text => guests.indexOf(text) < 0));
        guest.clear();
        guest.hasError = false;
        return true;
    }

    function leave() {
        if (busy) return;
        const same = title.text === (fresh ? "" : before.title) && place.text === before.place && desc.text === before.desc && guest.text === "" && JSON.stringify([allDay, day, from, endDay, to, calendar, color, minutes, guests, meet, ruleText]) === start;
        if (same) main.draft = null;
        else main.discard();
    }

    function save() {
        if (busy || waiting || upsideDown || !addGuest()) return;
        busy = true;
        const form = {
            "cal": calendar, "title": title.text.trim(), "allDay": allDay, "day": day, "from": from, "endDay": endDay, "to": to, "rule": ruleText,
            "color": color, "place": place.text.trim(), "desc": desc.text.trim(), "guests": guests, "minutes": minutes, "meet": meet
        };
        const timed = plainRule && ruleText !== originalRule && rule.unit === 1 && rule.days.length === 0 ? Dates.writeRule(rule, day, allDay) : ruleText;
        main.submit(Object.assign({}, before, { "rule": originalRule }), Object.assign(form, { "rule": timed }), saved => {
            busy = false;
            if (saved) main.draft = null;
        });
    }

    width: Math.min(plugin.s(620), parent.width - plugin.s(32))
    height: Math.min(parent.height - plugin.s(32), form.implicitHeight + plugin.s(141))
    baseColor: plugin.theme.surface0

    Component.onCompleted: {
        title.forceInputFocus();
        remember();
        if (!series) return;
        main.ruleOf(before.event, found => {
            originalRule = found;
            ruleText = found;
            waiting = false;
            remember();
        });
    }

    Shortcut {
        sequences: ["Ctrl+Return", "Ctrl+S"]
        enabled: root.main.asking === null
        onActivated: root.save()
    }

    MouseArea {
        anchors.fill: parent
    }

    PluginInput {
        id: title

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(20)
        implicitHeight: root.plugin.s(40)
        fontPixelSize: root.plugin.s(16)
        baseColor: root.plugin.theme.surface1
        placeholderText: root.plugin.t("title", "Title")
        text: root.before.title
        maximumLength: 1000
        onAccepted: root.save()
    }

    Flickable {
        id: flick

        anchors.top: title.bottom
        anchors.bottom: buttons.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(20)
        anchors.topMargin: root.plugin.s(14)
        anchors.bottomMargin: root.plugin.s(14)
        contentHeight: form.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        ScrollBar.vertical: StyledScrollBar {
            visible: size < 1
        }

        ColumnLayout {
            id: form

            width: flick.width - (flick.contentHeight > flick.height ? root.plugin.s(12) : 0)
            spacing: root.plugin.s(10)

            Line {
                icon: "󰥔"

                GridLayout {
                    columns: 2
                    columnSpacing: root.plugin.s(6)
                    rowSpacing: root.plugin.s(6)
                    layoutDirection: root.plugin.shell.layoutDirection

                    DateField {
                        bounds: root.parent
                        Layout.preferredWidth: root.plugin.s(176)
                        main: root.main
                        day: root.day
                        onPicked: day => root.setStart(day, root.from)
                    }

                    TimeField {
                        Layout.preferredWidth: root.plugin.s(120)
                        visible: !root.allDay
                        main: root.main
                        minute: root.from
                        onPicked: minute => root.setStart(root.day, minute)
                    }

                    Item {
                        visible: root.allDay
                        implicitWidth: root.plugin.s(120)
                        implicitHeight: 1
                    }

                    DateField {
                        bounds: root.parent
                        Layout.preferredWidth: root.plugin.s(176)
                        main: root.main
                        day: root.endDay
                        textColor: root.upsideDown ? root.plugin.theme.red : root.plugin.theme.text
                        onPicked: day => root.endDay = day
                    }

                    TimeField {
                        Layout.preferredWidth: root.plugin.s(120)
                        visible: !root.allDay
                        main: root.main
                        minute: root.to
                        textColor: root.upsideDown ? root.plugin.theme.red : root.plugin.theme.text
                        onPicked: minute => root.to = minute
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Caption {
                    plugin: root.plugin
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredHeight: root.plugin.s(32)
                    verticalAlignment: Text.AlignVCenter
                    text: root.plugin.t("all_day", "All day")
                }

                PluginSwitch {
                    Layout.alignment: Qt.AlignTop
                    checked: root.before.allDay
                    onToggled: checked => {
                        root.allDay = checked;
                        if (!checked && root.upsideDown) root.setStart(root.day, root.from);
                    }
                }
            }

            Line {
                icon: "󰑖"

                Flow {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(6)
                    layoutDirection: root.plugin.shell.layoutDirection

                    PluginDropdown {
                        id: repeat

                        readonly property bool kept: root.rule !== null && !root.plainRule

                        width: root.plugin.s(190)
                        enabled: !root.waiting
                        options: [root.plugin.t("repeat_none", "Does not repeat"), root.plugin.t("repeat_day", "Every day"), root.plugin.t("repeat_week", "Every week"), root.plugin.t("repeat_month", "Every month"), root.plugin.t("repeat_year", "Every year")].concat(kept ? [root.plugin.t("repeat_kept", "Set in Google Calendar")] : [])
                        onValueChanged: index => {
                            if (index === 0) root.ruleText = "";
                            else if (index < 5) root.setRule({ "unit": index - 1, "place": 0, "days": index === 2 ? [Dates.weekday(root.day)] : [] });
                        }

                        Binding {
                            target: repeat
                            property: "currentIndex"
                            value: root.rule === null ? 0 : (root.plainRule ? root.rule.unit + 1 : 5)
                        }
                    }

                    PluginNumber {
                        id: every

                        visible: root.plainRule
                        width: root.plugin.s(130)
                        baseColor: root.plugin.theme.surface1
                        buttonColor: root.plugin.theme.surface2
                        from: 1
                        to: 99
                        prefix: "× "
                        onTriggered: root.setRule({ "every": value })

                        Binding {
                            target: every
                            property: "value"
                            value: root.rule ? root.rule.every : 1
                        }
                    }

                    PluginDropdown {
                        id: ends

                        visible: root.plainRule
                        width: root.plugin.s(150)
                        options: [root.plugin.t("ends_never", "Never ends"), root.plugin.t("ends_day", "Ends on a day"), root.plugin.t("ends_count", "Ends after")]
                        onValueChanged: index => root.setRule({ "until": index === 1 ? Dates.addMonths(root.day, 3) : 0, "count": index === 2 ? 10 : 0 })

                        Binding {
                            target: ends
                            property: "currentIndex"
                            value: root.rule === null ? 0 : (root.rule.until > 0 ? 1 : (root.rule.count > 0 ? 2 : 0))
                        }
                    }

                    DateField {
                        bounds: root.parent
                        visible: root.plainRule && root.rule.until > 0
                        width: root.plugin.s(130)
                        main: root.main
                        day: root.rule ? root.rule.until : 0
                        onPicked: day => root.setRule({ "until": Math.max(day, root.day) })
                    }

                    PluginNumber {
                        id: times

                        visible: root.plainRule && root.rule.count > 0
                        width: root.plugin.s(130)
                        baseColor: root.plugin.theme.surface1
                        buttonColor: root.plugin.theme.surface2
                        from: 1
                        to: 730
                        onTriggered: root.setRule({ "count": value })

                        Binding {
                            target: times
                            property: "value"
                            value: root.rule ? root.rule.count : 1
                        }
                    }
                }
            }

            Line {
                visible: root.plainRule && root.rule.unit === 2
                icon: ""

                PluginDropdown {
                    id: monthly

                    readonly property var choices: [0].concat(Dates.weekOfMonth(root.day) < 5 ? [1] : [], Dates.inLastWeek(root.day) ? [-1] : [])

                    Layout.fillWidth: true
                    options: choices.map(place => place === 0 ? root.plugin.t("month_date", "On the same date") : (place > 0 ? root.plugin.t("month_weekday", "On the same weekday") : root.plugin.t("month_last", "On the same weekday, in the last week")))
                    onValueChanged: index => root.setRule({ "place": choices[index] })

                    Binding {
                        target: monthly
                        property: "currentIndex"
                        value: root.rule === null ? 0 : monthly.choices.indexOf(Math.sign(root.rule.place))
                    }
                }
            }

            Line {
                visible: root.plainRule && root.rule.unit === 1
                icon: ""

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(6)
                    layoutDirection: root.plugin.shell.layoutDirection

                    Repeater {
                        model: root.plainRule && root.rule.unit === 1 ? 7 : 0

                        delegate: PluginButton {
                            required property int index
                            readonly property int weekday: (root.main.firstDay + index) % 7
                            readonly property bool on: root.rule !== null && root.rule.days.indexOf(weekday) >= 0

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            horizontalPadding: root.plugin.s(4)
                            text: Dates.dayName(weekday, root.main.locale, Locale.ShortFormat)
                            textFontSize: root.plugin.s(11)
                            accentColor: on ? root.plugin.theme.mauve : root.plugin.theme.surface1
                            textColor: on ? root.plugin.theme.base : root.plugin.theme.text
                            onClicked: {
                                const days = on ? root.rule.days.filter(day => day !== weekday) : root.rule.days.concat([weekday]);
                                if (days.length > 0) root.setRule({ "days": days });
                            }
                        }
                    }
                }
            }

            Line {
                icon: "󰃭"

                PluginDropdown {
                    id: calendars

                    readonly property var choices: root.main.writable

                    Layout.fillWidth: true
                    enabled: !root.series
                    options: choices.map(one => one.name)
                    onValueChanged: index => root.calendar = choices[index].id

                    Binding {
                        target: calendars
                        property: "currentIndex"
                        value: calendars.choices.findIndex(one => one.id === root.calendar)
                    }
                }
            }

            Line {
                icon: "󰏘"

                Flow {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(8)
                    layoutDirection: root.plugin.shell.layoutDirection

                    Repeater {
                        model: ["", "11", "4", "6", "5", "2", "10", "7", "9", "1", "3", "8"]

                        delegate: Rectangle {
                            id: swatch

                            required property string modelData
                            readonly property bool on: root.color === modelData

                            width: root.plugin.s(28)
                            height: root.plugin.s(32)
                            color: "transparent"

                            Rectangle {
                                anchors.centerIn: parent
                                width: root.plugin.s(swatch.on ? 28 : 22)
                                height: width
                                radius: width / 2
                                color: root.main.adjust(root.main.palette[swatch.modelData] || root.main.colors[root.calendar] || "#4285f4")
                                Behavior on width { NumberAnimation { duration: 150 } }

                                PluginIcon {
                                    anchors.centerIn: parent
                                    visible: swatch.on
                                    text: "󰄬"
                                    font.pixelSize: root.plugin.s(15)
                                    color: root.main.ink(parent.color)
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.color = swatch.modelData
                            }
                        }
                    }
                }
            }

            Line {
                icon: "󰍎"

                PluginInput {
                    id: place

                    Layout.fillWidth: true
                    placeholderText: root.plugin.t("place", "Place")
                    text: root.before.place
                }
            }

            Line {
                icon: "󰡉"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.plugin.s(6)

                    PluginInput {
                        id: guest

                        Layout.fillWidth: true
                        placeholderText: root.plugin.t("guests", "Add guests by email")
                        onTextEdited: hasError = false
                        onAccepted: root.addGuest()
                    }

                    Flow {
                        Layout.fillWidth: true
                        visible: root.guests.length > 0
                        spacing: root.plugin.s(6)
                        layoutDirection: root.plugin.shell.layoutDirection

                        Repeater {
                            model: root.guests

                            delegate: PluginButton {
                                required property string modelData

                                height: root.plugin.s(28)
                                maxWidth: root.plugin.s(260)
                                icon: "󰅖"
                                iconFontSize: root.plugin.s(12)
                                text: modelData
                                textFontSize: root.plugin.s(11)
                                onClicked: root.guests = root.guests.filter(one => one !== modelData)
                            }
                        }
                    }
                }
            }

            Line {
                icon: "󰍫"

                Caption {
                    plugin: root.plugin
                    Layout.fillWidth: true
                    text: root.plugin.t("meet", "Google Meet video call")
                }

                PluginSwitch {
                    checked: root.before.meet
                    onToggled: checked => root.meet = checked
                }
            }

            Line {
                icon: "󰂚"

                PluginDropdown {
                    id: reminder

                    readonly property var choices: {
                        const result = [null, [], [0], [5], [10], [15], [30], [60], [120], [1440], [2880], [10080]];
                        if (!result.some(one => JSON.stringify(one) === JSON.stringify(root.before.minutes))) result.push(root.before.minutes);
                        return result;
                    }

                    Layout.fillWidth: true
                    options: choices.map(one => one === null ? root.plugin.t("reminder_default", "The calendar's own reminder") : (one.length === 0 ? root.plugin.t("reminder_none", "No reminder") : one.map(root.main.minuteText).join(", ")))
                    onValueChanged: index => root.minutes = choices[index]

                    Binding {
                        target: reminder
                        property: "currentIndex"
                        value: reminder.choices.findIndex(one => JSON.stringify(one) === JSON.stringify(root.minutes))
                    }
                }
            }

            Line {
                icon: "󰦨"

                PluginInput {
                    id: desc

                    Layout.fillWidth: true
                    implicitHeight: root.plugin.s(80)
                    multiLine: true
                    horizontalPadding: root.plugin.s(10)
                    verticalPadding: root.plugin.s(8)
                    placeholderText: root.plugin.t("description_field", "Description")
                    text: root.before.desc
                }
            }
        }
    }

    RowLayout {
        id: buttons

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.plugin.s(20)
        layoutDirection: root.plugin.shell.layoutDirection
        spacing: root.plugin.s(8)

        Caption {
            plugin: root.plugin
            Layout.fillWidth: true
            text: root.upsideDown ? root.plugin.t("upside_down", "It ends before it starts") : ""
            color: root.plugin.theme.red
        }

        LoaderIcon {
            Layout.preferredWidth: root.plugin.s(24)
            Layout.preferredHeight: root.plugin.s(24)
            visible: root.busy && root.main.asking === null
            running: visible
            accentColor: root.plugin.theme.mauve
        }

        PluginButton {
            text: root.plugin.t("cancel", "Cancel")
            enabled: !root.busy
            onClicked: root.leave()
        }

        PluginButton {
            text: root.plugin.t("save", "Save")
            accentColor: root.plugin.theme.mauve
            textColor: root.plugin.theme.base
            opacity: root.busy || root.waiting || root.upsideDown ? 0.5 : 1
            onClicked: root.save()
        }
    }
}
