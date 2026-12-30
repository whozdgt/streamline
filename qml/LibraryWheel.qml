import QtQuick

// The Library (a computer calls it Music): its four sections (Songs, Albums, Artists, Playlists) as big animated glyphs
// on a wheel under the page's title, with the section's name, how many there are, arrows and dots under them. Swipe it
// or use the arrows to turn it; it goes round and round. Closed, it fills the page and nothing else shows; tapping the
// glyph in the middle opens the section: the wheel shrinks up out of the way and the list shows under it (tap it again
// to close). Playlists opens differently: the CD rack takes the middle glyph's place (rack) and the CD row goes under it.
// On a computer (wide) it's drawn to fit the window, the glyphs at the sides stand clear of the middle one, and the
// mouse wheel and the arrow keys turn it as well.
Item {
    id: root
    property string current: ""             // the section shown; the wheel jumps to it when it changes from outside
    property bool open: false
    property alias rack: cdRack
    property real rackRoom: 300              // how tall the rack may be: the page shrinks it when there's more to fit under it
    property alias discs: cdRack.discs       // the playlists, as CDs
    signal rackSwiped(int i)                 // a swipe up or down the rack: the disc it lands on
    signal rackRolled(int step)              // the mouse wheel over the rack: along the CDs, without playing them
    property bool wide: false                // a computer or a tablet
    property real space: 0                   // wide: the height there is for the closed wheel…
    property real titleRoom: 0               // …and how much of its top belongs to the page's title
    signal chosen(string section, int dir)  // turned to another section. dir: 1 = on to the next one, -1 = back
    signal toggled(bool open)               // asks to open or close: the page sets open
    readonly property var sections: [
        { k: "songs", t: "Songs" },
        { k: "albums", t: "Albums" },
        { k: "artists", t: "Artists" },
        { k: "playlists", t: "Playlists" }
    ]
    property real spin: 0                   // turns of the wheel: section i is in the middle when spin = i (mod 4)
    property bool jump: false               // put in place from outside: no turning
    Behavior on spin { enabled: !root.jump; NumberAnimation { duration: 600; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
    readonly property int index: ((Math.round(spin) % 4) + 4) % 4
    property int target: 0                  // where the wheel is turning to
    readonly property string key: sections[target].k
    readonly property bool isRack: open && key === "playlists"
    // The window's size as the wheel last fitted itself to it. Opening and turning are animated; dragging the window's
    // edge isn't, or the glyphs would trail behind it.
    property bool still: false
    property real fitW: 0
    property real fitH: 0
    property real fitRack: 300
    function fit() {
        if (!wide) return
        still = true
        fitW = width; fitH = space; fitRack = rackRoom
        still = false
    }
    onWidthChanged: fit()
    onSpaceChanged: fit()
    onRackRoomChanged: fit()
    onWideChanged: fit()
    // how big the glyphs are drawn: full size closed, smaller with a list open, smaller still beside the rack
    readonly property real rackH: wide ? Math.max(90, Math.min(440, fitRack)) : Math.max(150, Math.min(300, rackRoom))
    readonly property real closedScale: !wide ? 1
        : Math.max(0.6, Math.min(1.6, (fitH - titleRoom - closedUnder - 8) / 300, (fitW / 2 - 16) / (210 + glyphHalf)))
    readonly property real openScale: !wide ? 0.62 : Math.max(0.38, Math.min(0.62, fitH * 0.23 / 300))
    readonly property real glyphScale: !open ? closedScale : isRack ? Math.min(0.62, 0.55 * (0.4 + 0.6 * rackH / 300)) : openScale
    // how far to the side the glyphs beside the middle one stand, in the glyphs' own size
    readonly property real glyphHalf: 82                         // half of one of them, turned away and smaller
    readonly property real spread: !wide ? 210 : open ? 240 : Math.max(210, Math.min(320, (fitW / 2 - 16) / closedScale - glyphHalf))
    readonly property real arrowX: width < 700 ? 100 : 120        // wide: how far from the middle the arrows stand
    property real sideX: spread
    Behavior on sideX { enabled: root.wide && !root.still; NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
    readonly property real areaH: isRack ? rackH : 300 * glyphScale
    // everything the open wheel takes up besides the glyphs: the name, the arrows and the dots
    readonly property real below: 8 + 44 + 12 + 6 + 6
    readonly property real closedUnder: 8 + 44 + 12 + 6 + 52     // the same with the hint under the dots, closed
    readonly property real topPad: open ? 0 : !wide ? 36 : Math.max(titleRoom, (fitH - 300 * closedScale - closedUnder) / 2)
    implicitHeight: topPad + areaH + (open ? below : closedUnder)
    Behavior on implicitHeight { enabled: !root.still; NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
    clip: false
    Accessible.role: Accessible.PageTabList
    Accessible.name: "Library sections"

    function indexOf(k) {
        for (let i = 0; i < sections.length; ++i) if (sections[i].k === k) return i
        return -1
    }
    function sync() {      // the page changed from outside (the Library tab, Home's "See all", Back from an album)
        const i = indexOf(current)
        if (i < 0 || i === target) return
        jump = true
        spin = spin + ((i - target + 4) % 4)
        target = i
        jump = false
    }
    function turn(step) {
        target = ((target + step) % 4 + 4) % 4
        spin = spin + step
        chosen(sections[target].k, step > 0 ? 1 : -1)
    }
    function pick(i) {      // a glyph at the side: turn it to the middle, the shorter way round, and open it
        if (i === target) { toggled(!open); return }
        const d = ((i - target + 4) % 4)
        turn(d <= 2 ? d : d - 4)
        if (!open) toggled(true)
    }
    onCurrentChanged: sync()
    Component.onCompleted: { sync(); fit() }

    // The mouse wheel or a touchpad: one notch, or as much of a glide, turns it one section; then it waits for the turn.
    property real rolled: 0
    Timer { id: rollRest; interval: 260 }
    function roll(delta, x, y) {
        if (rollRest.running || delta === 0) return
        rolled += delta
        if (Math.abs(rolled) < 90) return
        const step = rolled < 0 ? 1 : -1
        rolled = 0
        rollRest.restart()
        if (isRack && Math.abs(x - width / 2) < cdRack.width * cdRack.scale / 2 && y < rackH) rackRolled(step)
        else turn(step)
    }
    WheelHandler {
        enabled: root.wide
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (e) => root.roll(e.angleDelta.y, e.x, e.y)
    }
    WheelHandler {
        enabled: root.wide
        orientation: Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (e) => { if (Math.abs(e.angleDelta.x) > Math.abs(e.angleDelta.y)) root.roll(e.angleDelta.x, e.x, e.y) }
    }

    // counts under the names
    function caption(k) {
        library.revision; playlists.revision
        const n = k === "songs" ? library.rowCount() : k === "playlists" ? playlists.list().length : library.groups(k === "albums" ? "album" : "artist").length
        const one = k === "songs" ? "song" : k === "albums" ? "album" : k === "artists" ? "artist" : "playlist"
        return n + " " + one + (n === 1 ? "" : "s")
    }

    Item {      // the glyphs; they shrink together, from the top
        id: stage
        y: root.topPad
        Behavior on y { enabled: !root.still; NumberAnimation { duration: 600; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
        width: root.width
        height: 300
        transform: Scale {
            origin.x: stage.width / 2
            origin.y: 0
            xScale: root.glyphScale
            yScale: root.glyphScale
            Behavior on xScale { enabled: !root.still; NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
            Behavior on yScale { enabled: !root.still; NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
        }

        Repeater {
            model: root.sections
            Item {
                id: g
                required property int index
                required property var modelData
                // where it sits: 0 in the middle, ±1 beside it, ±2 round the back
                readonly property real o: {
                    let v = (index - root.spin) % 4
                    if (v < -2) v += 4
                    if (v >= 2) v -= 4
                    return v
                }
                readonly property real a: Math.abs(o)
                readonly property real side: o < 0 ? -1 : 1
                readonly property bool middle: a < 0.5
                readonly property bool hidden: root.isRack && modelData.k === "playlists"      // the rack is in its place
                property real lift: Math.round(o) === hand.over ? 0.05 : 0                      // the mouse is over it
                Behavior on lift { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                x: stage.width / 2 - 131
                y: 12
                width: 262
                height: 262
                z: 10 - a
                opacity: (a <= 1 ? 1 - 0.4 * a : 0.6 * (2 - a)) * (hidden ? 0 : 1)
                visible: opacity > 0.01
                transform: [
                    Scale { origin.x: 131; origin.y: 131; xScale: (g.a <= 1 ? 1 - 0.38 * g.a : 0.62 - 0.32 * (g.a - 1)) * (1 + g.lift); yScale: xScale },
                    Rotation { origin.x: 131; origin.y: 131; axis { x: 0; y: 1; z: 0 } angle: g.a <= 1 ? -g.o * 28 : -g.side * 28 * (2 - g.a) },
                    Translate { x: g.a <= 1 ? g.o * root.sideX : g.side * root.sideX * (2 - g.a) }
                ]
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.t
                Accessible.selected: middle
                Accessible.onPressAction: root.pick(index)

                Loader {
                    anchors.centerIn: parent
                    scale: 262 / 120
                    sourceComponent: g.modelData.k === "songs" ? songsGlyph : g.modelData.k === "albums" ? albumsGlyph
                                   : g.modelData.k === "artists" ? artistsGlyph : rackGlyph
                    onLoaded: item.on = Qt.binding(function() { return g.middle && g.visible })
                }
            }
        }
    }
    component Arrow: Rectangle {
        id: arrow
        property string icon
        property string label
        signal clicked()
        width: 44; height: 44
        radius: settings.round ? 22 : 0
        color: settings.surface
        border.width: 1
        border.color: hover.hovered && root.wide ? settings.ink : settings.boxLine
        HoverHandler { id: hover }
        Icon { anchors.centerIn: parent; name: arrow.icon; size: 20; color: settings.ink }
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: arrow.clicked()
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: arrow.clicked() }
    }
    Component { id: songsGlyph; GlyphSongs {} }
    Component { id: albumsGlyph; GlyphAlbums {} }
    Component { id: artistsGlyph; GlyphArtists {} }
    Component { id: rackGlyph; GlyphRack {} }

    CdRack {      // Playlists, open: the rack is the master glyph, in the middle glyph's place
        id: cdRack
        clicks: root.wide
        x: root.width / 2 - width * scale / 2
        y: 6
        scale: (root.rackH - 10) / height
        transformOrigin: Item.TopLeft
        Behavior on scale { enabled: root.isRack && !root.still; NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
        opacity: root.isRack ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 300 } }
        onSwiped: (i) => root.rackSwiped(i)
    }

    MouseArea {      // a swipe across the wheel turns it; a tap opens the glyph in the middle, or turns to one at the side
        id: hand
        width: root.wide ? Math.min(root.width, 2 * (root.spread + root.glyphHalf) * root.glyphScale) : root.width      // as far as the glyphs reach
        height: root.areaH
        x: (root.width - width) / 2
        y: stage.y
        z: 20
        hoverEnabled: root.wide
        cursorShape: Qt.PointingHandCursor
        property real x0: 0
        // which glyph is at x: 0 the middle one, -1 or 1 the one beside it
        function at(x) {
            const rel = (x - width / 2) / root.glyphScale               // in the glyphs' own size
            const half = root.isRack ? cdRack.width * cdRack.scale / 2 / root.glyphScale : 131
            return Math.abs(rel) < half ? 0 : rel < 0 ? -1 : 1
        }
        readonly property int over: root.wide && containsMouse && !settings.mobile ? at(mouseX) : 9
        onPressed: (m) => {
            // on the rack itself, a swipe up or down is the rack's own
            if (root.isRack && Math.abs(m.x - width / 2) < cdRack.width * cdRack.scale / 2) { m.accepted = false; return }
            x0 = m.x
        }
        onReleased: (m) => {
            const dx = m.x - x0
            if (Math.abs(dx) >= 30) {
                const steps = Math.min(3, Math.max(1, Math.round(Math.abs(dx) / 90)))
                root.turn(dx < 0 ? steps : -steps)
                return
            }
            root.pick((root.target + at(m.x) + 4) % 4)
        }
    }

    Item {      // the name, the count, the arrows and the dots
        id: under
        y: root.topPad + root.areaH + 8
        Behavior on y { enabled: !root.still; NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.8, 0.2, 1, 1, 1] } }
        width: root.width
        height: 44
        Arrow { x: root.wide ? parent.width / 2 - root.arrowX - 44 : 20; icon: "back"; label: "Previous section"; onClicked: root.turn(-1) }
        Arrow { x: root.wide ? parent.width / 2 + root.arrowX : parent.width - 64; icon: "chevron"; label: "Next section"; onClicked: root.turn(1) }
        Column {
            id: names
            anchors.centerIn: parent
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: fonts.family
                textFormat: Text.PlainText
                text: root.sections[root.target].t
                font.pixelSize: Math.round(24 * fonts.scale)
                font.weight: settings.round ? Font.Black : Font.DemiBold
                font.letterSpacing: settings.round ? -0.5 : 0
                color: settings.ink
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                font.family: fonts.family
                textFormat: Text.PlainText
                text: root.caption(root.key)
                font.pixelSize: Math.round(12 * fonts.scale)
                color: settings.inkSoft
            }
        }
        MouseArea {      // the name opens or closes the section too
            anchors.fill: names
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggled(!root.open)
        }
    }
    Row {      // a dot for each section, the one in the middle long and in your colour
        anchors.horizontalCenter: parent.horizontalCenter
        y: under.y + under.height + 12
        spacing: 6
        Repeater {
            model: 4
            Rectangle {
                required property int index
                width: index === root.target ? 22 : 6
                height: 6
                radius: settings.round ? 3 : 0
                color: index === root.target ? settings.accent : Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.25)
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: under.y + under.height + 36
        font.family: fonts.family
        textFormat: Text.PlainText
        text: (root.wide && !settings.mobile ? "Click" : "Tap") + " a category to open it"
        font.pixelSize: Math.round(12 * fonts.scale)
        color: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.5)
        opacity: root.open ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 300 } }
    }

    Keys.onLeftPressed: turn(-1)
    Keys.onRightPressed: turn(1)
    Keys.onReturnPressed: toggled(!open)
    Keys.onEnterPressed: toggled(!open)
    Keys.onShortcutOverride: (e) => { if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) e.accepted = true }
    activeFocusOnTab: true
}
