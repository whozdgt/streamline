import QtQuick

// Phones: the Library's four sections on a dial (Playlists, Artists, Albums, Songs) under the page's title.
// Swipe it and it glides on, slows down and settles on the nearest section; tap one at the side to turn it to the
// middle; the arrow keys and a mouse wheel turn it a notch at a time. The section in the middle is the one shown
// under it: chosen() says when the dial settles on another one. It goes round and round (after Songs comes
// Playlists again), so the dial fades out towards its ends, and a row of ticks under the names turns with it.
Item {
    id: root
    property string current: ""             // the section shown; the dial jumps to it when it changes from outside
    signal chosen(string section, int dir)  // settled on another section. dir: 1 = turned on to the next one, -1 = back
    readonly property var sections: [
        { k: "playlists", t: "Playlists", icon: "playlist" },
        { k: "artists", t: "Artists", icon: "artist" },
        { k: "albums", t: "Albums", icon: "album" },
        { k: "songs", t: "Songs", icon: "song" }
    ]
    readonly property real cx: width / 2
    // from one section to the next along the dial: wider apart with bigger text, so the names never meet
    readonly property real gap: Math.max(118 * fonts.scale, width * 0.34)
    readonly property real dip: 26                              // how far the dial curves down at its ends
    readonly property real labelY: 22                           // the middle of the section in the middle
    readonly property real tickY: 48                            // the middle of the ticks under it
    property int dir: 1                     // which way it last turned
    property bool jump: false               // true while it is put in place from outside: no turning
    property real wheelTurn: 0              // a mouse wheel's turn, until it adds up to a notch
    implicitHeight: 62
    Accessible.role: Accessible.PageTabList
    Accessible.name: "Library sections"

    function indexOf(k) {
        for (let i = 0; i < sections.length; ++i) if (sections[i].k === k) return i
        return -1
    }
    // The page changed from outside (the Library tab, Home's "See all", Back from an album): the dial follows at once.
    function sync() {
        const i = indexOf(current)
        if (i < 0 || i === dial.currentIndex) return
        jump = true
        dial.currentIndex = i
        jump = false
    }
    function turn(step) {                   // a notch on (1) or back (-1)
        dir = step
        if (step > 0) dial.incrementCurrentIndex()
        else dial.decrementCurrentIndex()
    }
    function pick(i) {                      // tapped: the shorter way round
        if (i === dial.currentIndex) return
        dir = ((i - dial.currentIndex + sections.length) % sections.length) <= sections.length / 2 ? 1 : -1
        dial.currentIndex = i
    }
    function settle() {
        const k = sections[dial.currentIndex].k
        if (k !== current) chosen(k, dir)
    }
    onCurrentChanged: sync()
    Component.onCompleted: sync()

    // the ticks under the names: six to a section, turning with the dial, the section marks a little longer
    Repeater {
        model: 24
        Rectangle {
            required property int index
            readonly property bool major: index % 6 === 0
            // where along the dial it is: 0 at the left end, 0.5 in the middle, 1 at the right end
            readonly property real p: {
                let u = (index / 6 + dial.offset) % 4
                if (u < 0) u += 4
                return (u / 4 + 0.5) % 1
            }
            readonly property real dx: (p - 0.5) * 4 * root.gap
            readonly property real edge: Math.min(1, Math.abs(dx) / (root.width / 2))     // 0 in the middle, 1 at the side of the screen
            x: root.cx + dx - width / 2
            y: root.tickY + root.dip * Math.pow(2 * p - 1, 2) - height / 2
            width: major ? 2 : 1.5
            height: major ? 9 : 5
            radius: settings.round ? width / 2 : 0
            rotation: Math.atan(2 * root.dip * (p - 0.5) / root.gap) * 180 / Math.PI     // square to the curve
            color: settings.ink
            opacity: (1 - edge * edge) * (major ? 0.5 : 0.26)
            visible: opacity > 0.01
        }
    }
    Rectangle {      // the notch the ticks turn past: the section above it is the one shown
        x: root.cx - width / 2
        y: root.tickY - height / 2
        width: 3
        height: 13
        radius: settings.round ? 1.5 : 0
        color: settings.accent
    }

    PathView {
        id: dial
        objectName: "dial"
        anchors.fill: parent
        model: root.sections
        pathItemCount: root.sections.length
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: root.jump ? 0 : 340
        // A swipe glides on and slows down, then settles on the nearest section: a gentle one turns a notch, a quick one
        // two. (Deceleration is in tenths of a section per second², the top speed in pixels per second: held to six
        // sections a second, so that with only four a hard flick doesn't spin all the way round to where it started.)
        snapMode: PathView.SnapToItem
        flickDeceleration: 250
        maximumFlickVelocity: 6 * root.gap
        dragMargin: height                  // a swipe anywhere on the strip turns it, not only one that starts on a name
        activeFocusOnTab: true
        Keys.onLeftPressed: root.turn(-1)
        Keys.onRightPressed: root.turn(1)
        // with the dial focused, the arrow keys turn it rather than seek in the song that's playing
        Keys.onShortcutOverride: (e) => { if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) e.accepted = true }

        property real lastOffset: 0
        onOffsetChanged: {      // which way it is turning: the offset falls as the next section comes in from the right
            let d = offset - lastOffset
            if (d > count / 2) d -= count
            else if (d < -count / 2) d += count
            if (d < 0) root.dir = 1
            else if (d > 0) root.dir = -1
            lastOffset = offset
        }
        // a tap, a key or the mouse wheel: show it now, while the dial turns; a swipe: once the dial comes to rest
        onCurrentIndexChanged: if (!moving) root.settle()
        onMovementEnded: root.settle()

        path: Path {
            startX: root.cx - 2 * root.gap; startY: root.labelY + root.dip
            PathAttribute { name: "near"; value: 0 }
            PathAttribute { name: "fade"; value: 0 }
            PathAttribute { name: "size"; value: 0.62 }
            PathAttribute { name: "tilt"; value: -11 }
            PathQuad { x: root.cx - root.gap; y: root.labelY + root.dip / 4; controlX: root.cx - 1.5 * root.gap; controlY: root.labelY + root.dip / 2 }
            PathPercent { value: 0.25 }
            PathAttribute { name: "near"; value: 0 }
            PathAttribute { name: "fade"; value: 0.55 }
            PathAttribute { name: "size"; value: 0.78 }
            PathAttribute { name: "tilt"; value: -5.5 }
            PathQuad { x: root.cx; y: root.labelY; controlX: root.cx - 0.5 * root.gap; controlY: root.labelY }
            PathPercent { value: 0.5 }
            PathAttribute { name: "near"; value: 1 }
            PathAttribute { name: "fade"; value: 1 }
            PathAttribute { name: "size"; value: 1 }
            PathAttribute { name: "tilt"; value: 0 }
            PathQuad { x: root.cx + root.gap; y: root.labelY + root.dip / 4; controlX: root.cx + 0.5 * root.gap; controlY: root.labelY }
            PathPercent { value: 0.75 }
            PathAttribute { name: "near"; value: 0 }
            PathAttribute { name: "fade"; value: 0.55 }
            PathAttribute { name: "size"; value: 0.78 }
            PathAttribute { name: "tilt"; value: 5.5 }
            PathQuad { x: root.cx + 2 * root.gap; y: root.labelY + root.dip; controlX: root.cx + 1.5 * root.gap; controlY: root.labelY + root.dip / 2 }
            PathPercent { value: 1 }
            PathAttribute { name: "near"; value: 0 }
            PathAttribute { name: "fade"; value: 0 }
            PathAttribute { name: "size"; value: 0.62 }
            PathAttribute { name: "tilt"; value: 11 }
        }

        delegate: Item {
            id: d
            required property int index
            required property var modelData
            readonly property real near: PathView.near            // 1 in the middle, 0 from the sections beside it outwards
            width: row.width + 28
            height: 44
            scale: PathView.size
            opacity: PathView.fade
            rotation: PathView.tilt
            visible: opacity > 0.02
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.t
            Accessible.selected: PathView.isCurrentItem
            Accessible.onPressAction: root.pick(index)

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 8
                Icon { anchors.verticalCenter: parent.verticalCenter; name: d.modelData.icon; size: 20; color: settings.ink }
                Item {      // the name, bold in the middle: a plain and a bold copy, cross-fading as it turns
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(plain.implicitWidth, strong.implicitWidth)
                    height: strong.implicitHeight
                    Text {
                        id: plain
                        anchors.centerIn: parent
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        text: d.modelData.t
                        font.pixelSize: Math.round(19 * fonts.scale)
                        font.weight: settings.round ? Font.Medium : Font.Normal
                        color: settings.ink
                        opacity: 1 - d.near
                    }
                    Text {
                        id: strong
                        anchors.centerIn: parent
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        text: d.modelData.t
                        font.pixelSize: Math.round(19 * fonts.scale)
                        font.weight: settings.round ? Font.Black : Font.DemiBold
                        font.letterSpacing: settings.round ? -0.3 : 0
                        color: settings.ink
                        opacity: d.near
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.pick(d.index)
            }
        }

        WheelHandler {      // a mouse wheel or a touchpad: a notch per click, however small the steps it comes in
            onWheel: (e) => {
                root.wheelTurn += e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x
                while (root.wheelTurn >= 120) { root.wheelTurn -= 120; root.turn(-1) }
                while (root.wheelTurn <= -120) { root.wheelTurn += 120; root.turn(1) }
            }
        }
    }

    Rectangle {      // keyboard focus: a ring round the section in the middle
        visible: dial.activeFocus
        x: root.cx - width / 2
        y: root.labelY - height / 2
        width: (dial.currentItem ? dial.currentItem.width : 140) + 4
        height: 40
        radius: settings.round ? height / 2 : 0
        color: "transparent"
        border.width: 2
        border.color: settings.accent
    }
}
