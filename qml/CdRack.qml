import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// The Library's Playlists: a tall CD rack, one disc for each playlist, with a glass reader on a bar down its
// left side. go(i) moves the reader to disc i in steps: the glass over the disc it is on shrinks away, the ring over
// the disc's centre pushes back into the arm's end, the arm pulls back into the bar, the reader travels (the rack
// scrolls only if it has to), then the arm pushes out, the ring pushes out of it, the glass grows over the new disc,
// and the reader, ring and bar flicker into the disc's colour and glow in it. Drawn 170 by 440; scale it to fit.
Item {
    id: root
    width: 170
    height: 440
    property var discs: []                  // [{ key, name, colour }]
    property int sel: 0                     // the playlist chosen
    property int at: 0                      // the disc the reader is on
    property int covered: 0                 // the disc wearing the glass
    property bool lit: true                 // the reader glows in the disc's colour
    property bool out: true                 // the arm is out of the bar
    property bool ringOn: true              // the ring is out over the disc's centre
    property real scroll: 0
    property int fresh: -1                  // a disc that has just been added drops in
    property int goal: 0
    property bool clicks: false             // a computer: clicking a disc picks it
    signal swiped(int i)                    // a swipe up or down the rack, or a click: the disc it lands on
    signal arrived(int i)                   // the reader has settled on a disc and lit up
    readonly property int count: discs.length
    readonly property color readerC: count > 0 ? discs[Math.min(at, count - 1)].colour : "#4ade80"
    readonly property real step: 92
    function centreY(i) { return 60 + i * step + 38 }
    function scrollFor(i) {
        const y = centreY(i)
        let s = scroll
        if (y + s > 340) s = 340 - y
        if (y + s < 100) s = 100 - y
        return s
    }
    // straight there, no animation: when the page opens
    function place(i) {
        seq.stop()
        i = Math.max(0, Math.min(count - 1, i))
        sel = i; at = i; goal = i; covered = i; out = true; ringOn = true; lit = true
        scroll = scrollFor(i)
    }
    function go(i, again) {
        if (count === 0) return
        i = Math.max(0, Math.min(count - 1, i))
        if (i === sel && !again && !seq.running) { arrived(i); return }
        seq.stop()
        sel = i; goal = i
        seq.start()
    }
    SequentialAnimation {
        id: seq
        ScriptAction { script: { root.covered = -1; root.lit = false } }       // 1. the glass shrinks into the centre
        PauseAnimation { duration: 200 }
        ScriptAction { script: root.ringOn = false }                            // 2. the ring tucks into the arm's end
        PauseAnimation { duration: 360 }
        ScriptAction { script: root.out = false }                               // 3. the arm pulls back into the bar
        PauseAnimation { duration: 260 }
        ScriptAction { script: { root.at = root.goal; root.scroll = root.scrollFor(root.goal) } }     // 4. it travels
        PauseAnimation { duration: 460 }
        ScriptAction { script: root.out = true }                                // 5. the arm pushes out
        PauseAnimation { duration: 260 }
        ScriptAction { script: root.ringOn = true }                             // 6. the ring pushes out of it
        PauseAnimation { duration: 360 }
        ScriptAction { script: root.covered = root.goal }                       // 7. the glass grows over the disc
        PauseAnimation { duration: 250 }
        ScriptAction { script: { root.lit = true; root.arrived(root.goal) } }   // 8. it lights up in the disc's colour
    }

    // lighting up: a flicker into the colour over 0.9 s, then it holds
    property real litT: 1
    onLitChanged: { if (lit) { litT = 0; litAnim.restart() } else { litAnim.stop(); litT = 0 } }
    NumberAnimation { id: litAnim; target: root; property: "litT"; from: 0; to: 1; duration: 900 }
    readonly property var tintKeys: [[0, 0], [0.12, 0.7], [0.2, 0.08], [0.34, 0.75], [0.44, 0.2], [0.62, 0.85], [1, 0.85]]
    readonly property real tint: {
        if (!lit) return 0
        for (let i = 1; i < tintKeys.length; ++i) {
            if (litT <= tintKeys[i][0]) {
                const a = tintKeys[i - 1], b = tintKeys[i]
                return a[1] + (b[1] - a[1]) * (litT - a[0]) / (b[0] - a[0])
            }
        }
        return 0.85
    }
    readonly property bool flash: lit && ((litT >= 0.12 && litT < 0.2) || (litT >= 0.34 && litT < 0.44) || litT >= 0.62)
    readonly property real readerY: centreY(at) + scroll
    readonly property var bezierMove: [0.4, 0, 0.2, 1, 1, 1]
    readonly property var bezierSoft: [0.2, 0.85, 0.25, 1, 1, 1]

    Rectangle {      // the rack
        anchors.fill: parent
        radius: 26
        color: "#dedce3"
        border.width: 1
        border.color: settings.round ? "#c6c3cd" : "#33000000"      // a firmer edge on Classic's light page
        clip: true
        // drawn as one picture, so nothing on the rail (curved shapes included) can stray past its edges
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(width * 2, height * 2)

        Rectangle {      // the bar's glow, in the disc's colour, while it is lit
            x: 9; y: 7
            width: 28; height: parent.height - 14
            radius: 13
            color: root.readerC
            opacity: root.flash ? 0.7 : 0
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 0.6; blurMax: 16; autoPaddingEnabled: true }
        }
        Item {      // the bar down the left side: glass that picks up the disc's colour along with the reader
            x: 12; y: 10
            width: 22; height: parent.height - 20
            Rectangle {
                id: bar
                anchors.fill: parent
                radius: 10
                color: "#52a9cbe0"
                clip: true
                Rectangle { anchors.fill: parent; radius: 10; color: root.readerC; opacity: root.tint }
                Rectangle {      // light down its left edge
                    anchors.fill: parent
                    radius: 10
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#59ffffff" }
                        GradientStop { position: 0.22; color: "#59ffffff" }
                        GradientStop { position: 0.5; color: "#00ffffff" }
                    }
                }
                Column {      // the grille's ribs
                    y: 0
                    spacing: 7
                    Repeater {
                        model: Math.max(0, Math.ceil(bar.height / 10))
                        Rectangle { width: bar.width; height: 3; color: "#4dffffff" }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: "transparent"
                    border.width: 1.6
                    border.color: root.flash ? root.readerC : "#99ffffff"
                }
            }
        }

        Item {      // the window onto the rail: discs scrolled past its edges are cut off
            anchors.fill: parent
            clip: true
            Item {      // the discs and their slots, scrolling together
                id: rail
                x: 34
                width: parent.width - 34
                height: parent.height
                y: root.scroll
                Behavior on y { NumberAnimation { duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierSoft } }

                Repeater {      // the slots, sized to their disc, with a couple of empty ones below
                    model: root.count + 2
                    Rectangle {
                        required property int index
                        visible: root.centreY(index) + rail.y > -60 && root.centreY(index) + rail.y < root.height + 60
                        x: rail.width / 2 - width / 2
                        y: root.centreY(index) - width / 2
                        width: Math.round(76 * (index === root.at ? 1.12 : 0.92)) + 4
                        height: width
                        radius: width / 2
                        color: "#0d282438"
                        border.width: 2
                        border.color: "#38282438"
                        Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierSoft } }
                    }
                }
                Repeater {
                    model: root.discs
                    Item {
                        id: disc
                        required property int index
                        required property var modelData
                        readonly property bool here: index === root.at
                        // only the discs in view are drawn (the rack's edge cuts the rest off anyway)
                        visible: root.centreY(index) + rail.y > -60 && root.centreY(index) + rail.y < root.height + 60
                        x: rail.width / 2 - 38
                        y: root.centreY(index) - 38
                        width: 76; height: 76
                        scale: here ? 1.12 : 0.92
                        Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierSoft } }
                        Shape {      // the soft green halo round the disc in the player
                            x: -16; y: -16; width: 108; height: 108
                            opacity: disc.here ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 500 } }
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeWidth: -1
                                fillGradient: RadialGradient {
                                    centerX: 54; centerY: 54; centerRadius: 54; focalX: 54; focalY: 54
                                    GradientStop { position: 0.6; color: Qt.rgba(settings.accent.r, settings.accent.g, settings.accent.b, 0.45) }
                                    GradientStop { position: 1; color: "transparent" }
                                }
                                PathSvg { path: "M0 54A54 54 0 1 0 108 54A54 54 0 1 0 0 54Z" }
                            }
                        }
                        CdDisc {
                            anchors.fill: parent
                            colour: disc.modelData.colour
                            spinning: disc.here
                        }
                        Item {      // the glass over the disc in the player, with room left for the reader's arm and ring
                            anchors.fill: parent
                            scale: root.covered === disc.index ? 1 : 0
                            visible: scale > 0.01
                            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.InQuad } }
                            Shape {
                                width: 100; height: 100
                                scale: 0.76
                                transformOrigin: Item.TopLeft
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath { strokeWidth: -1; fillColor: "#42a9cbe0"; PathSvg { path: "M6.21 35.9A46 46 0 1 1 6.21 64.1L35.26 64.1A20.4 20.4 0 1 0 35.26 35.9Z" } }
                                ShapePath {
                                    strokeWidth: -1
                                    fillGradient: LinearGradient {
                                        x1: 4; y1: 4; x2: 96; y2: 96
                                        GradientStop { position: 0; color: "#00ffffff" }
                                        GradientStop { position: 0.26; color: "#57ffffff" }
                                        GradientStop { position: 0.4; color: "#0affffff" }
                                        GradientStop { position: 0.62; color: "#00ffffff" }
                                        GradientStop { position: 0.76; color: "#24ffffff" }
                                        GradientStop { position: 0.86; color: "#00ffffff" }
                                    }
                                    PathSvg { path: "M6.21 35.9A46 46 0 1 1 6.21 64.1L35.26 64.1A20.4 20.4 0 1 0 35.26 35.9Z" }
                                }
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeWidth: 1.6
                                    strokeColor: root.flash ? root.readerC : "#47ffffff"
                                    PathSvg { path: "M7.27 35.9A45 45 0 1 1 7.27 64.1" }
                                }
                            }
                        }
                        // a disc that has just been added rolls in from the right
                        property real dropX: 0
                        property real dropTurn: 0
                        transform: [Rotation { origin.x: 38; origin.y: 38; angle: disc.dropTurn }, Translate { x: disc.dropX }]
                        ParallelAnimation {
                            id: dropIn
                            NumberAnimation { target: disc; property: "dropX"; from: 150; to: 0; duration: 900; easing.type: Easing.OutBack }
                            NumberAnimation { target: disc; property: "dropTurn"; from: -240; to: 0; duration: 900; easing.type: Easing.OutCubic }
                            NumberAnimation { target: disc; property: "opacity"; from: 0; to: 1; duration: 540 }
                        }
                        Component.onCompleted: if (index === root.fresh) dropIn.start()
                    }
                }
            }
        }

        Item {      // the reader's glow, in the disc's colour, while it is lit
            x: 30
            y: root.readerY - 22
            Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierMove } }
            width: 80; height: 44
            opacity: root.flash ? 0.75 : 0
            layer.enabled: true
            layer.effect: MultiEffect { blurEnabled: true; blur: 0.6; blurMax: 16; autoPaddingEnabled: true }
            Rectangle { x: 4; y: 10; width: 54; height: 24; color: root.readerC }
            Rectangle { x: 52; y: 2; width: 40; height: 40; radius: 20; color: root.readerC }
        }
        Item {      // the reader: the arm out of the bar, and the ring over the disc's centre, meeting edge to edge
            anchors.fill: parent
            Item {      // the arm, revealed from the bar outwards
                x: 34
                y: root.readerY - 18
                Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierMove } }
                width: root.out ? 67 : 0
                height: 36
                clip: true
                Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.InOutQuad } }
                Shape {
                    width: 55; height: 36
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeWidth: -1; fillColor: "#42a9cbe0"; PathSvg { path: "M0 6H54.58A18 18 0 0 0 54.58 30H0Z" } }
                    ShapePath { strokeWidth: -1; fillColor: Qt.rgba(root.readerC.r, root.readerC.g, root.readerC.b, root.tint); PathSvg { path: "M0 6H54.58A18 18 0 0 0 54.58 30H0Z" } }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: 0; y1: 6; x2: 0; y2: 30
                            GradientStop { position: 0; color: "#6bffffff" }
                            GradientStop { position: 0.45; color: "#0fffffff" }
                            GradientStop { position: 1; color: "#00ffffff" }
                        }
                        PathSvg { path: "M0 6H54.58A18 18 0 0 0 54.58 30H0Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeWidth: 1.3
                        strokeColor: root.flash ? root.readerC : "#47ffffff"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M0 6H54.58M0 30H54.58" }
                    }
                }
            }
            Item {      // the ring: it pushes back along the arm and tucks into its end, and pushes out again
                x: 84
                y: root.readerY - 18
                Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierMove } }
                width: 36; height: 36
                opacity: root.ringOn ? 1 : 0
                scale: root.ringOn ? 1 : 0.67
                transform: Translate { x: root.ringOn ? 0 : -13.4; Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } } }
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.InOutQuad } }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath { strokeWidth: -1; fillColor: "#42a9cbe0"; PathSvg { path: "M0 18A18 18 0 1 0 36 18A18 18 0 1 0 0 18Z" } }
                    ShapePath { strokeWidth: -1; fillColor: Qt.rgba(root.readerC.r, root.readerC.g, root.readerC.b, root.tint); PathSvg { path: "M0 18A18 18 0 1 0 36 18A18 18 0 1 0 0 18Z" } }
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: LinearGradient {
                            x1: 0; y1: 0; x2: 36; y2: 36
                            GradientStop { position: 0; color: "#00ffffff" }
                            GradientStop { position: 0.26; color: "#57ffffff" }
                            GradientStop { position: 0.4; color: "#0affffff" }
                            GradientStop { position: 0.62; color: "#00ffffff" }
                            GradientStop { position: 0.76; color: "#24ffffff" }
                            GradientStop { position: 0.86; color: "#00ffffff" }
                        }
                        PathSvg { path: "M0 18A18 18 0 1 0 36 18A18 18 0 1 0 0 18Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeWidth: 1.3
                        strokeColor: root.flash ? root.readerC : "#47ffffff"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M4.58 6A18 18 0 1 1 4.58 30" }
                    }
                }
            }
        }

        Rectangle {      // the rack fades out at the bottom, as if it carries on (as big as the rack, for its rounded corners)
            anchors.fill: parent
            radius: 26
            gradient: Gradient {
                GradientStop { position: 0; color: "#00dedce3" }
                GradientStop { position: 1 - 70 / root.height; color: "#00dedce3" }
                GradientStop { position: 1; color: "#dedce3" }
            }
        }
    }

    MouseArea {      // swipe up or down the rack to move the reader
        anchors.fill: parent
        property real y0: 0
        preventStealing: true
        cursorShape: root.clicks ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: (m) => y0 = m.y
        onReleased: (m) => {
            const dy = m.y - y0
            if (Math.abs(dy) < 24) {
                const i = Math.round((m.y - root.scroll - root.centreY(0)) / root.step)
                if (root.clicks && i >= 0 && i < root.count && i !== root.sel) root.swiped(i)
                return
            }
            const steps = Math.min(4, Math.max(1, Math.round(Math.abs(dy) / 70)))
            root.swiped(Math.max(0, Math.min(root.count - 1, root.sel + (dy < 0 ? steps : -steps))))
        }
    }
    Accessible.role: Accessible.List
    Accessible.name: count > 0 ? "CD rack, " + discs[Math.min(sel, count - 1)].name + " in the player" : "CD rack"
}
