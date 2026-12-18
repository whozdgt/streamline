import QtQuick
import QtQuick.Shapes

// The Library wheel's Artists glyph: a microphone, black with a red button, and sparkles to the north-east and
// south-west that twinkle all the time. While Artists is in the middle (on), the mic bobs gently.
// Drawn in a 120 by 120 box; scale it to fit.
Item {
    id: root
    property bool on: false
    width: 120
    height: 120
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "#2e000000"
            strokeWidth: -1
            PathSvg { path: "M90 110A30 4 0 1 0 30 110A30 4 0 1 0 90 110Z" }
        }
    }
    Item {
        width: 120; height: 120
        property real t: 0
        NumberAnimation on t { from: 0; to: 1; duration: 2400; loops: Animation.Infinite; running: root.on && root.visible }
        y: root.on ? -1.5 + 1.5 * Math.cos(2 * Math.PI * t) : 0
        Item {
            width: 120; height: 120
            // rotate(-16) round (60, 64)
            Item {
                x: 60; y: 64; width: 0; height: 0
                rotation: -16
                Item {
                    x: -60; y: -64; width: 120; height: 120
                    Shape {
                        width: 120; height: 120
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillGradient: LinearGradient {
                                x1: 52; y1: 62; x2: 52; y2: 109
                                GradientStop { position: 0; color: "#3a3742" }
                                GradientStop { position: 0.5; color: "#1a1920" }
                                GradientStop { position: 1; color: "#0c0b10" }
                            }
                            strokeWidth: -1
                            PathSvg { path: "M52 62L68 62L65 104A5 5 0 0 1 55 104Z" }
                        }
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: "#38ffffff"; strokeWidth: 1.4
                            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                            PathSvg { path: "M53.6 65L54.3 100" }
                        }
                        ShapePath {
                            fillColor: "#ef3b3b"
                            strokeWidth: -1
                            PathSvg { path: "M59 74H61A2.5 2.5 0 0 1 63.5 76.5V81.5A2.5 2.5 0 0 1 61 84H59A2.5 2.5 0 0 1 56.5 81.5V76.5A2.5 2.5 0 0 1 59 74Z" }
                        }
                        ShapePath {
                            fillColor: "#73ffffff"
                            strokeWidth: -1
                            PathSvg { path: "M58.7 75.2H58.7A1.1 1.1 0 0 1 59.8 76.3V78.1A1.1 1.1 0 0 1 58.7 79.2H58.7A1.1 1.1 0 0 1 57.6 78.1V76.3A1.1 1.1 0 0 1 58.7 75.2Z" }
                        }
                        ShapePath {
                            fillColor: "#8b84a3"
                            strokeWidth: -1
                            PathSvg { path: "M52 56H68A3 3 0 0 1 71 59V61A3 3 0 0 1 68 64H52A3 3 0 0 1 49 61V59A3 3 0 0 1 52 56Z" }
                        }
                        ShapePath {
                            fillGradient: LinearGradient {
                                x1: 40; y1: 14; x2: 40; y2: 60
                                GradientStop { position: 0; color: "#f1edf9" }
                                GradientStop { position: 1; color: "#a9a1c4" }
                            }
                            strokeWidth: -1
                            PathSvg { path: "M60 14H60A20 20 0 0 1 80 34V40A20 20 0 0 1 60 60H60A20 20 0 0 1 40 40V34A20 20 0 0 1 60 14Z" }
                        }
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: "#8c8b84a3"; strokeWidth: 1.6
                            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                            PathSvg { path: "M44 26H76M42 33H78M42 40H78M42 47H78M44 54H76" }
                        }
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: "#598b84a3"; strokeWidth: 1.2
                            PathSvg { path: "M60 16V58M50 18V56M70 18V56" }
                        }
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: "#ccffffff"; strokeWidth: 3
                            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                            PathSvg { path: "M46 22Q52 16 60 16" }
                        }
                    }
                }
            }
        }
    }
    Item {      // a sparkle: it twinkles all the time, the four taking turns
        x: 96; y: 22
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: "#ffd76a"; strokeWidth: -1; PathSvg { path: "M11 0Q2.2 -2.2 0 -11Q-2.2 -2.2 -11 0Q-2.2 2.2 0 11Q2.2 2.2 11 0Z" } }
            property real t: 0
            NumberAnimation on t { from: 0; to: 1; duration: 1800; loops: Animation.Infinite; running: root.visible }
            readonly property real e: { let u = (t + 1 - 0 / 1800) % 1; return 0.5 - 0.5 * Math.cos(2 * Math.PI * u) }
            scale: 0.55 + 0.6 * e
            rotation: 45 * e
            opacity: 0.45 + 0.55 * e
        }
    }
    Item {      // a sparkle: it twinkles all the time, the four taking turns
        x: 84; y: 10
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: "#ff8fd8"; strokeWidth: -1; PathSvg { path: "M5 0Q1 -1 0 -5Q-1 -1 -5 0Q-1 1 0 5Q1 1 5 0Z" } }
            property real t: 0
            NumberAnimation on t { from: 0; to: 1; duration: 1800; loops: Animation.Infinite; running: root.visible }
            readonly property real e: { let u = (t + 1 - 450 / 1800) % 1; return 0.5 - 0.5 * Math.cos(2 * Math.PI * u) }
            scale: 0.55 + 0.6 * e
            rotation: 45 * e
            opacity: 0.45 + 0.55 * e
        }
    }
    Item {      // a sparkle: it twinkles all the time, the four taking turns
        x: 22; y: 96
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: "#b08cff"; strokeWidth: -1; PathSvg { path: "M11 0Q2.2 -2.2 0 -11Q-2.2 -2.2 -11 0Q-2.2 2.2 0 11Q2.2 2.2 11 0Z" } }
            property real t: 0
            NumberAnimation on t { from: 0; to: 1; duration: 1800; loops: Animation.Infinite; running: root.visible }
            readonly property real e: { let u = (t + 1 - 900 / 1800) % 1; return 0.5 - 0.5 * Math.cos(2 * Math.PI * u) }
            scale: 0.55 + 0.6 * e
            rotation: 45 * e
            opacity: 0.45 + 0.55 * e
        }
    }
    Item {      // a sparkle: it twinkles all the time, the four taking turns
        x: 34; y: 108
        Shape {
            preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: "#7fe3a6"; strokeWidth: -1; PathSvg { path: "M5 0Q1 -1 0 -5Q-1 -1 -5 0Q-1 1 0 5Q1 1 5 0Z" } }
            property real t: 0
            NumberAnimation on t { from: 0; to: 1; duration: 1800; loops: Animation.Infinite; running: root.visible }
            readonly property real e: { let u = (t + 1 - 1350 / 1800) % 1; return 0.5 - 0.5 * Math.cos(2 * Math.PI * u) }
            scale: 0.55 + 0.6 * e
            rotation: 45 * e
            opacity: 0.45 + 0.55 * e
        }
    }
}
