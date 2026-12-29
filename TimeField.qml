import QtQuick
import qs.sdk
import "Dates.js" as Dates

PluginDropdown {
    id: root

    property var main: null
    property int minute: 0
    property int origin: 0
    readonly property var steps: {
        const result = Array.from({ "length": 96 }, (_, index) => index * 15);
        if (result.indexOf(minute) < 0) result.push(minute);
        return result.sort((a, b) => (a - origin + 1440) % 1440 - (b - origin + 1440) % 1440);
    }

    signal picked(int minute)

    allowCustomValue: true
    options: steps.map(step => Dates.time(new Date(2024, 0, 1, 0, step).getTime(), main.locale, main.twelve))
    onClicked: if (!isOpen) origin = minute
    onValueChanged: index => picked(steps[index])
    onCustomAccepted: text => {
        const read = Dates.readTime(text);
        if (read >= 0) picked(read);
    }

    Binding {
        target: root
        property: "currentIndex"
        value: root.steps.indexOf(root.minute)
    }
}
