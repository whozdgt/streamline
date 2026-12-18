import QtQuick
import QtQuick.Shapes

// The Library wheel's Albums glyph: a sleeve with two records tucked behind it. While Albums is the one in the middle
// (on), the records slide out one after the other and spin. Drawn in a 120 by 120 box; scale it to fit.
Item {
    id: root
    property bool on: false
    width: 120
    height: 120
    QtObject {
        id: spin
        property real angle: 0
        NumberAnimation on angle { from: 0; to: 360; duration: 2600; loops: Animation.Infinite; running: root.on && root.visible }
    }
    onOnChanged: if (!on) spin.angle = 0
    Item {
        x: 9      // the whole glyph sits a little right of centre, so the sleeve and records together are centred
        width: 120; height: 120
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#2e000000"
                strokeWidth: -1
                PathSvg { path: "M104 107A46 4.5 0 1 0 12 107A46 4.5 0 1 0 104 107Z" }
            }
        }
        Item {      // the green record, at the back: tucked in the sleeve until Albums is chosen, then it slides out and spins
            width: 120; height: 120
            x: root.on ? 0 : -22
            Behavior on x { SequentialAnimation { PauseAnimation { duration: root.on ? 550 : 0 } NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.9, 0.25, 1, 1, 1] } } }
            Item {
                width: 120; height: 120
                transform: Rotation { origin.x: 63; origin.y: 64; angle: spin.angle }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillGradient: LinearGradient {
                            x1: 33; y1: 34; x2: 33; y2: 94
                            GradientStop { position: 0; color: "#3a3546" }
                            GradientStop { position: 1; color: "#15131c" }
                        }
                        strokeWidth: -1
                        PathSvg { path: "M33 64A30 30 0 1 0 93 64A30 30 0 1 0 33 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M37.5 64A25.5 25.5 0 1 0 88.5 64A25.5 25.5 0 1 0 37.5 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M41.4 64A21.6 21.6 0 1 0 84.6 64A21.6 21.6 0 1 0 41.4 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M45 64A18 18 0 1 0 81 64A18 18 0 1 0 45 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M48 64A15 15 0 1 0 78 64A15 15 0 1 0 48 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#47ffffff"; strokeWidth: 3
                        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        PathSvg { path: "M40.5 50.5A26.4 26.4 0 0 1 60 38.2" }
                    }
                    ShapePath {
                        fillColor: "#4cd07a"
                        strokeWidth: -1
                        PathSvg { path: "M54 64A9 9 0 1 0 72 64A9 9 0 1 0 54 64Z" }
                    }
                    ShapePath {
                        fillColor: "#1a1724"
                        strokeWidth: -1
                        PathSvg { path: "M61.2 64A1.8 1.8 0 1 0 64.8 64A1.8 1.8 0 1 0 61.2 64Z" }
                    }
                }
            }
        }
        Item {      // the pink record: tucked in the sleeve until Albums is chosen, then it slides out and spins
            width: 120; height: 120
            x: root.on ? 0 : -16
            Behavior on x { SequentialAnimation { PauseAnimation { duration: root.on ? 350 : 0 } NumberAnimation { duration: 900; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0.9, 0.25, 1, 1, 1] } } }
            Item {
                width: 120; height: 120
                transform: Rotation { origin.x: 57; origin.y: 64; angle: spin.angle }
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillGradient: LinearGradient {
                            x1: 27; y1: 34; x2: 27; y2: 94
                            GradientStop { position: 0; color: "#3a3546" }
                            GradientStop { position: 1; color: "#15131c" }
                        }
                        strokeWidth: -1
                        PathSvg { path: "M27 64A30 30 0 1 0 87 64A30 30 0 1 0 27 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M31.5 64A25.5 25.5 0 1 0 82.5 64A25.5 25.5 0 1 0 31.5 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M35.4 64A21.6 21.6 0 1 0 78.6 64A21.6 21.6 0 1 0 35.4 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M39 64A18 18 0 1 0 75 64A18 18 0 1 0 39 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#14ffffff"; strokeWidth: 0.8
                        PathSvg { path: "M42 64A15 15 0 1 0 72 64A15 15 0 1 0 42 64Z" }
                    }
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#47ffffff"; strokeWidth: 3
                        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                        PathSvg { path: "M34.5 50.5A26.4 26.4 0 0 1 54 38.2" }
                    }
                    ShapePath {
                        fillColor: "#ff8fd8"
                        strokeWidth: -1
                        PathSvg { path: "M48 64A9 9 0 1 0 66 64A9 9 0 1 0 48 64Z" }
                    }
                    ShapePath {
                        fillColor: "#1a1724"
                        strokeWidth: -1
                        PathSvg { path: "M55.2 64A1.8 1.8 0 1 0 58.8 64A1.8 1.8 0 1 0 55.2 64Z" }
                    }
                }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillGradient: LinearGradient {
                    x1: 10; y1: 30; x2: 10; y2: 100
                    GradientStop { position: 0; color: "#ffab8c" }
                    GradientStop { position: 1; color: "#a87bd8" }
                }
                strokeWidth: -1
                PathSvg { path: "M14 30H68A4 4 0 0 1 72 34V96A4 4 0 0 1 68 100H14A4 4 0 0 1 10 96V34A4 4 0 0 1 14 30Z" }
            }
            ShapePath {
                fillColor: "#ffe2aa"
                strokeWidth: -1
                PathSvg { path: "M27 58A14 14 0 1 0 55 58A14 14 0 1 0 27 58Z" }
            }
            ShapePath {
                fillColor: "#504389"
                strokeWidth: -1
                PathSvg { path: "M10 74L20 66L28 72L38 62L48 72L58 64L72 74L72 96A4 4 0 0 1 68 100H14A4 4 0 0 1 10 96Z" }
            }
            ShapePath {
                fillColor: "#3c3370"
                strokeWidth: -1
                PathSvg { path: "M10 80L22 74L34 80L46 72L60 80L72 76L72 96A4 4 0 0 1 68 100H14A4 4 0 0 1 10 96Z" }
            }
            ShapePath {
                fillGradient: LinearGradient {
                    x1: 10; y1: 30; x2: 72; y2: 100
                    GradientStop { position: 0; color: "#4cffffff" }
                    GradientStop { position: 0.45; color: "#00ffffff" }
                }
                strokeWidth: -1
                PathSvg { path: "M14 30H68A4 4 0 0 1 72 34V96A4 4 0 0 1 68 100H14A4 4 0 0 1 10 96V34A4 4 0 0 1 14 30Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: "#33000000"; strokeWidth: 1.5
                PathSvg { path: "M72 34V96" }
            }
        }
    }
}
