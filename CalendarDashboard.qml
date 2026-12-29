import QtQuick
import Quickshell.Wayland
import qs
import qs.calendar
import qs.reusables

ShellOverlayWindow {
    id: root

    property var main: null
    readonly property var controller: main.dashboard
    readonly property bool isOpen: controller.isVisible

    screen: controller.screen
    WlrLayershell.namespace: "qs-dashboard"
    overlayOpen: isOpen
    carveBarHole: true
    barHoleThickness: SurfaceRegistry.barInset
    dismissOnOutsideClick: true
    focusTarget: content
    focusRetryInterval: 60
    maxFocusRetries: 4
    visible: reveal.active

    onOutsideClicked: controller.hide()
    onEscapeDismissed: controller.hide()

    readonly property real animProgress: reveal.value
    readonly property string barStyle: SurfaceRegistry.barStyle
    readonly property string barPosition: main.plugin.shell.barPosition
    readonly property real barHeight: Math.round(s(SurfaceRegistry.barRawHeight))
    readonly property real barInset: SurfaceRegistry.barInset
    readonly property bool isSolid: SurfaceRegistry.isSolidBar || SurfaceRegistry.isFillBar
    readonly property bool isSideBar: SurfaceRegistry.isSideBar
    readonly property real cornerRadius: Math.min(main.plugin.theme.borderRadius || s(12), s(28))
    readonly property real edgeOffset: (isBarEffectivelyHidden ? 0 : barInset) + (isSolid ? 0 : Math.round(s(10)))
    readonly property var barSpan: {
        void SurfaceRegistry.windowsRevision;
        return SurfaceRegistry.barSpanOn(root.screen ? root.screen.name : "");
    }
    readonly property bool hasBarSpan: barSpan.valid
    readonly property real spanStart: hasBarSpan ? (isSideBar ? barSpan.minY : barSpan.minX) : 0
    readonly property real spanEnd: hasBarSpan ? (isSideBar ? barSpan.maxY : barSpan.maxX) : (isSideBar ? height : width)
    readonly property real barEndRadius: Math.min(barStyle === "fill" ? s(12) : main.plugin.theme.borderRadius, barHeight / 2)
    readonly property real panelLength: isSideBar ? panel.fullHeight : panel.fullWidth
    readonly property bool barSmaller: !isBarEffectivelyHidden && hasBarSpan && panelLength > spanEnd - spanStart
    readonly property real perpProgress: !barSmaller ? animProgress
        : (isOpen ? reveal.springValue(Math.min(1, reveal.time / 0.2)) : Math.min(1, animProgress / 0.55))
    readonly property real alongProgress: !barSmaller ? 1
        : (isOpen ? reveal.springValue(Math.max(0, (reveal.time - 0.15) / 0.55)) : Math.max(0, (animProgress - 0.55) / 0.45))
    readonly property bool flatStart: isSolid && (isSideBar ? panel.y : panel.x) >= spanStart + barEndRadius - 1
    readonly property bool flatEnd: isSolid && (isSideBar ? panel.y + panel.height : panel.x + panel.width) <= spanEnd - barEndRadius + 1

    function fitToBar(position, length, low, high) {
        return SurfaceRegistry.fitToBar(position, length, hasBarSpan ? spanStart : 0, hasBarSpan ? spanEnd : 0, high + length + low, low, barEndRadius, cornerRadius, isSolid);
    }

    function applyOpenState() {
        if (!isOpen) {
            stopFocusAcquire();
            return;
        }
        if (content.visible) content.restartOpen();
        else content.visible = true;
        acquireFocus();
    }

    onIsOpenChanged: if (mountedReady) applyOpenState()
    onMountedReadyChanged: if (mountedReady && isOpen) applyOpenState()
    onBarPositionChanged: if (mountedReady) controller.hide()
    onBarStyleChanged: if (mountedReady) controller.hide()

    Connections {
        target: Config

        function onSettingsLoaded() {
            root.controller.hide();
        }
    }

    SpringProgress {
        id: reveal

        open: root.mountedReady && root.isOpen
        openDuration: root.barSmaller ? 750 : 700
        onActiveChanged: if (!active) content.visible = false
    }

    AttachedSurface {
        id: surface

        readonly property bool joined: root.isSolid && !root.isBarEffectivelyHidden

        kind: "dashboard"
        visible: root.visible && panel.width > 0 && panel.height > 0
        rects: [{ "x": panel.x, "y": panel.y, "w": panel.width, "h": panel.height, "r": [panel.topLeft, panel.topRight, panel.bottomRight, panel.bottomLeft] }]
        filletRadius: root.isSolid ? root.cornerRadius : 0
        attachTo: joined ? ["bar"] : []
        publishShape: joined
        edges: root.isSolid && root.isBarEffectivelyHidden ? [root.barPosition] : []
    }

    Item {
        id: panel

        readonly property Item glassBackdropItem: surface.backdrop
        readonly property real fullWidth: content.implicitWidth
        readonly property real fullHeight: content.implicitHeight
        readonly property real alongLength: root.isSideBar ? fullHeight : fullWidth
        readonly property real alongExtent: root.isSideBar ? root.height : root.width
        readonly property real finalStart: Math.round(root.fitToBar(Math.floor((alongExtent - alongLength) / 2), alongLength, 0, alongExtent - alongLength))
        readonly property real alongStart: root.barSmaller ? root.spanStart + (finalStart - root.spanStart) * root.alongProgress : finalStart
        readonly property real alongEnd: root.barSmaller ? root.spanEnd + (finalStart + alongLength - root.spanEnd) * root.alongProgress : finalStart + alongLength
        readonly property string side: root.barPosition
        readonly property real topLeft: (side === "top" || side === "left") && root.flatStart ? 0 : root.cornerRadius
        readonly property real topRight: (side === "top" && root.flatEnd) || (side === "right" && root.flatStart) ? 0 : root.cornerRadius
        readonly property real bottomLeft: (side === "bottom" && root.flatStart) || (side === "left" && root.flatEnd) ? 0 : root.cornerRadius
        readonly property real bottomRight: (side === "bottom" || side === "right") && root.flatEnd ? 0 : root.cornerRadius

        width: root.isSideBar ? Math.round(fullWidth * root.perpProgress) : Math.round(alongEnd - alongStart)
        height: root.isSideBar ? Math.round(alongEnd - alongStart) : Math.round(fullHeight * root.perpProgress)
        x: side === "left" ? root.edgeOffset : (side === "right" ? root.width - root.edgeOffset - width : Math.round(alongStart))
        y: side === "top" ? root.edgeOffset : (side === "bottom" ? root.height - root.edgeOffset - height : Math.round(alongStart))

        MouseArea {
            anchors.fill: parent
        }

        Item {
            anchors.fill: parent
            clip: true

            CalendarPopup {
                id: content

                width: Math.max(panel.fullWidth, panel.width)
                height: Math.max(panel.fullHeight, panel.height)
                x: root.isSideBar ? (panel.side === "right" ? panel.width - width : 0) : panel.finalStart - panel.x
                y: root.isSideBar ? panel.finalStart - panel.y : (panel.side === "bottom" ? panel.height - height : 0)
                vertical: root.isSideBar
                cornerTopLeft: panel.topLeft
                cornerTopRight: panel.topRight
                cornerBottomLeft: panel.bottomLeft
                cornerBottomRight: panel.bottomRight
                backgroundColor: "transparent"

                property int focusedDay: -1
            }
        }
    }

    Connections {
        target: Array.from(content.children).find(child => child.sourceComponent !== undefined) || null
        ignoreUnknownSignals: true

        function onItemChanged() {
            if (target.item) root.addEvents(target.item);
        }
    }

    function addEvents(body) {
        const grid = Array.from(body.children).find(child => child.columnSpacing !== undefined && child.columns !== undefined);
        const card = grid ? grid.children[0] : null;
        const column = card ? Array.from(card.children).find(child => Array.from(child.children).some(part => part.todayItem !== undefined)) : null;
        const days = column ? Array.from(column.children).find(part => part.todayItem !== undefined) : null;
        if (!days) return;
        marks.createObject(days, { "main": root.main, "popup": content });
        footer.createObject(column, { "main": root.main, "popup": content });
    }

    Component {
        id: marks

        DayMarks {}
    }

    Component {
        id: footer

        DayFooter {}
    }
}
