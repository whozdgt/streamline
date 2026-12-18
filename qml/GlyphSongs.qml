import QtQuick
import QtQuick.Shapes

// The Library wheel's Songs glyph: a pair of white eighth notes in front of a green visualiser. While Songs is the one
// in the middle (on), a wave runs through the bars from left to right. Drawn in a 120 by 120 box; scale it to fit.
Item {
    id: root
    property bool on: false
    width: 120
    height: 120
    property real phase: 0          // 0 to 1 over 1.4 s: where the wave is
    NumberAnimation on phase { from: 0; to: 1; duration: 1400; loops: Animation.Infinite; running: root.on && root.visible }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "#2e000000"
            strokeWidth: -1
            PathSvg { path: "M100 108A40 4 0 1 0 20 108A40 4 0 1 0 100 108Z" }
        }
    }
    Repeater {      // the visualiser, centred behind the notes: each bar a tenth of a second behind the one to its left
        model: [{ x: 18, h: 25.79 }, { x: 24.92, h: 29.28 }, { x: 31.85, h: 32.51 }, { x: 38.77, h: 35.31 }, { x: 45.69, h: 37.55 }, { x: 52.62, h: 39.1 }, { x: 59.54, h: 39.9 }, { x: 66.46, h: 39.9 }, { x: 73.38, h: 39.1 }, { x: 80.31, h: 37.55 }, { x: 87.23, h: 35.31 }, { x: 94.15, h: 32.51 }, { x: 101.08, h: 29.28 }, { x: 108, h: 25.79 }]
        Rectangle {
            required property var modelData
            required property int index
            x: modelData.x; y: 55 - modelData.h / 2
            width: 4; height: modelData.h
            radius: 2
            color: "#4cd07a"
            opacity: 0.9
            antialiasing: true
            transform: Scale {
                origin.x: 2; origin.y: modelData.h / 2
                yScale: {
                    if (!root.on) return 0.45
                    let u = (root.phase - index * 0.1 / 1.4) % 1
                    if (u < 0) u += 1
                    const e = 0.5 - 0.5 * Math.cos(Math.PI * (u < 0.5 ? u * 2 : 2 - u * 2))
                    return 0.3 + 0.7 * e
                }
            }
        }
    }
    Shape {      // Classic: a fine grey edge round the whole note, behind it, so the white still reads on the light page
        anchors.fill: parent
        visible: !settings.round
        preferredRendererType: Shape.CurveRenderer
        ShapePath { fillColor: "#2e000000"; strokeColor: "#2e000000"; strokeWidth: 1.6; joinStyle: ShapePath.RoundJoin; PathSvg { path: "M42.13 29.6Q42.13 28 43.73 27.66L88.03 18.34Q89.63 18 89.63 19.6L89.63 74.14L84.13 74.14L84.13 28.66L47.63 36.34L47.63 84.14L42.13 84.14Z" } }
        ShapePath { fillColor: "#2e000000"; strokeColor: "#2e000000"; strokeWidth: 1.6; joinStyle: ShapePath.RoundJoin; PathSvg { path: "M47.2 81.88A11 8 -22 1 0 26.8 90.12A11 8 -22 1 0 47.2 81.88Z" } }
        ShapePath { fillColor: "#2e000000"; strokeColor: "#2e000000"; strokeWidth: 1.6; joinStyle: ShapePath.RoundJoin; PathSvg { path: "M89.2 71.88A11 8 -22 1 0 68.8 80.12A11 8 -22 1 0 89.2 71.88Z" } }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillGradient: LinearGradient {
                x1: 0; y1: 16; x2: 0; y2: 98
                GradientStop { position: 0; color: "#ffffff" }
                GradientStop { position: 1; color: "#e2dfea" }
            }
            strokeWidth: -1
            PathSvg { path: "M42.13 29.6Q42.13 28 43.73 27.66L88.03 18.34Q89.63 18 89.63 19.6L89.63 74.14L84.13 74.14L84.13 28.66L47.63 36.34L47.63 84.14L42.13 84.14Z" }
        }
        ShapePath {
            fillGradient: LinearGradient {
                x1: 0; y1: 16; x2: 0; y2: 98
                GradientStop { position: 0; color: "#ffffff" }
                GradientStop { position: 1; color: "#e2dfea" }
            }
            strokeWidth: -1
            PathSvg { path: "M47.2 81.88A11 8 -22 1 0 26.8 90.12A11 8 -22 1 0 47.2 81.88Z" }
        }
        ShapePath {
            fillGradient: LinearGradient {
                x1: 0; y1: 16; x2: 0; y2: 98
                GradientStop { position: 0; color: "#ffffff" }
                GradientStop { position: 1; color: "#e2dfea" }
            }
            strokeWidth: -1
            PathSvg { path: "M89.2 71.88A11 8 -22 1 0 68.8 80.12A11 8 -22 1 0 89.2 71.88Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: settings.round ? "#59ffffff" : "#1f000000"; strokeWidth: 1.6
            capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
            PathSvg { path: "M43.93 29.82L87.43 20.66" }
        }
    }
}
