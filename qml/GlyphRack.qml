import QtQuick
import QtQuick.Shapes

// The Library wheel's Playlists glyph: a small CD rack with three discs. Its glass reader takes turns on them: the
// arm slides out of the grille, the ring over the disc's centre pushes out of the arm's end, the glass grows over the
// disc and the reader, ring and grille flicker into the disc's colour and glow in it; then it all tucks away again
// and the reader moves on to the next disc. Drawn in a 120 by 120 box; scale it to fit.
Item {
    id: root
    property bool on: false          // in the middle of the wheel (it plays all the time either way)
    width: 120
    height: 120
    property real t: 0          // seconds into the 7.2 s round of all three discs
    NumberAnimation on t { from: 0; to: 7.2; duration: 7199; loops: Animation.Infinite; running: root.visible }
    readonly property var colours: ["#ff8fd8", "#4cd07a", "#ffc24a"]
    readonly property color tintColour: colours[Math.min(2, Math.floor(t / 2.4))]
    // the timelines: [seconds, value] pairs, straight lines between them
    readonly property var armOut: [[0, 0], [0.15, 35], [1.92, 35], [2.07, 0], [2.4, 0], [2.55, 35], [4.32, 35], [4.47, 0], [4.8, 0], [4.95, 35], [6.72, 35], [6.87, 0], [7.2, 0]]
    readonly property var readerY: [[0, 30], [2.07, 30], [2.4, 60], [2.4, 60], [4.47, 60], [4.8, 90], [4.8, 90], [6.87, 90], [7.2, 30]]
    readonly property var tint: [[0, 0], [0.5, 0], [0.56, 0.7], [0.62, 0.1], [0.7, 0.75], [0.76, 0.2], [0.86, 0.85], [1.6, 0.85], [1.66, 0], [2.4, 0], [2.9, 0], [2.96, 0.7], [3.02, 0.1], [3.1, 0.75], [3.16, 0.2], [3.26, 0.85], [4, 0.85], [4.06, 0], [4.8, 0], [5.3, 0], [5.36, 0.7], [5.42, 0.1], [5.5, 0.75], [5.56, 0.2], [5.66, 0.85], [6.4, 0.85], [6.46, 0], [7.2, 0]]
    readonly property var ringOut: [[0, 0], [0.15, 0], [0.35, 1], [1.72, 1], [1.92, 0], [2.4, 0], [2.55, 0], [2.75, 1], [4.12, 1], [4.32, 0], [4.8, 0], [4.95, 0], [5.15, 1], [6.52, 1], [6.72, 0], [7.2, 0]]
    readonly property var cover: [[[0, 0], [0.35, 0], [0.5, 1], [1.6, 1], [1.72, 0], [7.2, 0]], [[0, 0], [2.75, 0], [2.9, 1], [4, 1], [4.12, 0], [7.2, 0]], [[0, 0], [5.15, 0], [5.3, 1], [6.4, 1], [6.52, 0], [7.2, 0]]]
    readonly property var glow: [[[0, 0], [0.35, 0], [0.5, 0.55], [1.6, 0.55], [1.72, 0], [7.2, 0]], [[0, 0], [2.75, 0], [2.9, 0.55], [4, 0.55], [4.12, 0], [7.2, 0]], [[0, 0], [5.15, 0], [5.3, 0.55], [6.4, 0.55], [6.52, 0], [7.2, 0]]]
    function at(pts, x) {
        for (let i = 1; i < pts.length; ++i) {
            if (x <= pts[i][0]) {
                const a = pts[i - 1], b = pts[i]
                return b[0] === a[0] ? b[1] : a[1] + (b[1] - a[1]) * (x - a[0]) / (b[0] - a[0])
            }
        }
        return pts[pts.length - 1][1]
    }
    readonly property real tintNow: at(tint, t)

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "#2e000000"
            strokeWidth: -1
            PathSvg { path: "M94 114A34 4 0 1 0 26 114A34 4 0 1 0 94 114Z" }
        }
        ShapePath {
            fillColor: "#dedce3"
            strokeColor: "#c6c3cd"; strokeWidth: 1
            PathSvg { path: "M34 4H86A12 12 0 0 1 98 16V100A12 12 0 0 1 86 112H34A12 12 0 0 1 22 100V16A12 12 0 0 1 34 4Z" }
        }
        ShapePath {
            fillColor: "#61a9cbe0"
            strokeWidth: -1
            PathSvg { path: "M33.5 10H33.5A3.5 3.5 0 0 1 37 13.5V102.5A3.5 3.5 0 0 1 33.5 106H33.5A3.5 3.5 0 0 1 30 102.5V13.5A3.5 3.5 0 0 1 33.5 10Z" }
        }
    }
    Shape {      // the grille picks up the colour too
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        opacity: root.tintNow
        ShapePath {
            fillColor: root.tintColour
            strokeWidth: -1
            PathSvg { path: "M33.5 10H33.5A3.5 3.5 0 0 1 37 13.5V102.5A3.5 3.5 0 0 1 33.5 106H33.5A3.5 3.5 0 0 1 30 102.5V13.5A3.5 3.5 0 0 1 33.5 10Z" }
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: "#b3ffffff"; strokeWidth: 0.8
            PathSvg { path: "M33.5 10H33.5A3.5 3.5 0 0 1 37 13.5V102.5A3.5 3.5 0 0 1 33.5 106H33.5A3.5 3.5 0 0 1 30 102.5V13.5A3.5 3.5 0 0 1 33.5 10Z" }
        }
        ShapePath {
            fillColor: "#59ffffff"
            strokeWidth: -1
            PathSvg { path: "M31.8 12H31.8A0.8 0.8 0 0 1 32.6 12.8V103.2A0.8 0.8 0 0 1 31.8 104H31.8A0.8 0.8 0 0 1 31 103.2V12.8A0.8 0.8 0 0 1 31.8 12Z" }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: "#59ffffff"; strokeWidth: 1.3
            PathSvg { path: "M31.6 14H35.4M31.6 19H35.4M31.6 24H35.4M31.6 29H35.4M31.6 34H35.4M31.6 39H35.4M31.6 44H35.4M31.6 49H35.4M31.6 54H35.4M31.6 59H35.4M31.6 64H35.4M31.6 69H35.4M31.6 74H35.4M31.6 79H35.4M31.6 84H35.4M31.6 89H35.4M31.6 94H35.4M31.6 99H35.4M31.6 104H35.4" }
        }
    }
    Item {      // disc 1: a soft glow while the reader is on it, its slot, the CD, and the glass that grows over it
        Shape {      // the glow
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.at(root.glow[0], root.t)
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 72; centerY: 30; centerRadius: 22; focalX: 72; focalY: 30
                    GradientStop { position: 0; color: "#4ade80" }
                    GradientStop { position: 0.6; color: "#804ade80" }
                    GradientStop { position: 1; color: "#004ade80" }
                }
                PathSvg { path: "M50 30A22 22 0 1 0 94 30A22 22 0 1 0 50 30Z" }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#0d282438"
                strokeColor: "#38282438"; strokeWidth: 1.2
                PathSvg { path: "M56.3 30A15.7 15.7 0 1 0 87.7 30A15.7 15.7 0 1 0 56.3 30Z" }
            }
            ShapePath {
                fillGradient: LinearGradient {
                    x1: 58; y1: 16; x2: 86; y2: 44
                    GradientStop { position: 0; color: "#c3c2c8" }
                    GradientStop { position: 0.45; color: "#948fa3" }
                    GradientStop { position: 0.55; color: "#aec2bd" }
                    GradientStop { position: 1; color: "#7e7890" }
                }
                strokeWidth: -1
                PathSvg { path: "M58 30A14 14 0 1 0 86 30A14 14 0 1 0 58 30Z" }
            }
            ShapePath {
                fillColor: "#ff8fd8"
                strokeWidth: -1
                PathSvg { path: "M72 16A14 14 0 0 1 86 30L78.72 30A6.72 6.72 0 0 0 72 23.28Z" }
            }
            ShapePath {
                fillColor: "#2c2a33"
                strokeWidth: -1
                PathSvg { path: "M68.36 30A3.64 3.64 0 1 0 75.64 30A3.64 3.64 0 1 0 68.36 30Z" }
            }
        }
        Item {
            x: 72; y: 30
            scale: root.at(root.cover[0], root.t)
            visible: scale > 0.01
            Shape {
                width: 0; height: 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "#59a9cbe0"
                    strokeWidth: -1
                    PathSvg { path: "M-13.46 -3.85A14 14 0 1 1 -13.46 3.85L-3.84 3.85A5.44 5.44 0 1 0 -3.84 -3.85Z" }
                }
                ShapePath {
                    fillGradient: LinearGradient {
                        x1: -14; y1: -14; x2: 14; y2: 14
                        GradientStop { position: 0; color: "#00ffffff" }
                        GradientStop { position: 0.26; color: "#57ffffff" }
                        GradientStop { position: 0.4; color: "#0affffff" }
                        GradientStop { position: 0.62; color: "#00ffffff" }
                        GradientStop { position: 0.76; color: "#24ffffff" }
                        GradientStop { position: 0.86; color: "#00ffffff" }
                    }
                    strokeWidth: -1
                    PathSvg { path: "M-13.46 -3.85A14 14 0 1 1 -13.46 3.85L-3.84 3.85A5.44 5.44 0 1 0 -3.84 -3.85Z" }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#99ffffff"; strokeWidth: 0.7
                    PathSvg { path: "M-13.04 -3.85A13.6 13.6 0 1 1 -13.04 3.85" }
                }
            }
        }
    }
    Item {      // disc 2: a soft glow while the reader is on it, its slot, the CD, and the glass that grows over it
        Shape {      // the glow
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.at(root.glow[1], root.t)
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 72; centerY: 60; centerRadius: 22; focalX: 72; focalY: 60
                    GradientStop { position: 0; color: "#4ade80" }
                    GradientStop { position: 0.6; color: "#804ade80" }
                    GradientStop { position: 1; color: "#004ade80" }
                }
                PathSvg { path: "M50 60A22 22 0 1 0 94 60A22 22 0 1 0 50 60Z" }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#0d282438"
                strokeColor: "#38282438"; strokeWidth: 1.2
                PathSvg { path: "M56.3 60A15.7 15.7 0 1 0 87.7 60A15.7 15.7 0 1 0 56.3 60Z" }
            }
            ShapePath {
                fillGradient: LinearGradient {
                    x1: 58; y1: 46; x2: 86; y2: 74
                    GradientStop { position: 0; color: "#c3c2c8" }
                    GradientStop { position: 0.45; color: "#948fa3" }
                    GradientStop { position: 0.55; color: "#aec2bd" }
                    GradientStop { position: 1; color: "#7e7890" }
                }
                strokeWidth: -1
                PathSvg { path: "M58 60A14 14 0 1 0 86 60A14 14 0 1 0 58 60Z" }
            }
            ShapePath {
                fillColor: "#4cd07a"
                strokeWidth: -1
                PathSvg { path: "M72 46A14 14 0 0 1 86 60L78.72 60A6.72 6.72 0 0 0 72 53.28Z" }
            }
            ShapePath {
                fillColor: "#2c2a33"
                strokeWidth: -1
                PathSvg { path: "M68.36 60A3.64 3.64 0 1 0 75.64 60A3.64 3.64 0 1 0 68.36 60Z" }
            }
        }
        Item {
            x: 72; y: 60
            scale: root.at(root.cover[1], root.t)
            visible: scale > 0.01
            Shape {
                width: 0; height: 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "#59a9cbe0"
                    strokeWidth: -1
                    PathSvg { path: "M-13.46 -3.85A14 14 0 1 1 -13.46 3.85L-3.84 3.85A5.44 5.44 0 1 0 -3.84 -3.85Z" }
                }
                ShapePath {
                    fillGradient: LinearGradient {
                        x1: -14; y1: -14; x2: 14; y2: 14
                        GradientStop { position: 0; color: "#00ffffff" }
                        GradientStop { position: 0.26; color: "#57ffffff" }
                        GradientStop { position: 0.4; color: "#0affffff" }
                        GradientStop { position: 0.62; color: "#00ffffff" }
                        GradientStop { position: 0.76; color: "#24ffffff" }
                        GradientStop { position: 0.86; color: "#00ffffff" }
                    }
                    strokeWidth: -1
                    PathSvg { path: "M-13.46 -3.85A14 14 0 1 1 -13.46 3.85L-3.84 3.85A5.44 5.44 0 1 0 -3.84 -3.85Z" }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#99ffffff"; strokeWidth: 0.7
                    PathSvg { path: "M-13.04 -3.85A13.6 13.6 0 1 1 -13.04 3.85" }
                }
            }
        }
    }
    Item {      // disc 3: a soft glow while the reader is on it, its slot, the CD, and the glass that grows over it
        Shape {      // the glow
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.at(root.glow[2], root.t)
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 72; centerY: 90; centerRadius: 22; focalX: 72; focalY: 90
                    GradientStop { position: 0; color: "#4ade80" }
                    GradientStop { position: 0.6; color: "#804ade80" }
                    GradientStop { position: 1; color: "#004ade80" }
                }
                PathSvg { path: "M50 90A22 22 0 1 0 94 90A22 22 0 1 0 50 90Z" }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "#0d282438"
                strokeColor: "#38282438"; strokeWidth: 1.2
                PathSvg { path: "M56.3 90A15.7 15.7 0 1 0 87.7 90A15.7 15.7 0 1 0 56.3 90Z" }
            }
            ShapePath {
                fillGradient: LinearGradient {
                    x1: 58; y1: 76; x2: 86; y2: 104
                    GradientStop { position: 0; color: "#c3c2c8" }
                    GradientStop { position: 0.45; color: "#948fa3" }
                    GradientStop { position: 0.55; color: "#aec2bd" }
                    GradientStop { position: 1; color: "#7e7890" }
                }
                strokeWidth: -1
                PathSvg { path: "M58 90A14 14 0 1 0 86 90A14 14 0 1 0 58 90Z" }
            }
            ShapePath {
                fillColor: "#ffc24a"
                strokeWidth: -1
                PathSvg { path: "M72 76A14 14 0 0 1 86 90L78.72 90A6.72 6.72 0 0 0 72 83.28Z" }
            }
            ShapePath {
                fillColor: "#2c2a33"
                strokeWidth: -1
                PathSvg { path: "M68.36 90A3.64 3.64 0 1 0 75.64 90A3.64 3.64 0 1 0 68.36 90Z" }
            }
        }
        Item {
            x: 72; y: 90
            scale: root.at(root.cover[2], root.t)
            visible: scale > 0.01
            Shape {
                width: 0; height: 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "#59a9cbe0"
                    strokeWidth: -1
                    PathSvg { path: "M-13.46 -3.85A14 14 0 1 1 -13.46 3.85L-3.84 3.85A5.44 5.44 0 1 0 -3.84 -3.85Z" }
                }
                ShapePath {
                    fillGradient: LinearGradient {
                        x1: -14; y1: -14; x2: 14; y2: 14
                        GradientStop { position: 0; color: "#00ffffff" }
                        GradientStop { position: 0.26; color: "#57ffffff" }
                        GradientStop { position: 0.4; color: "#0affffff" }
                        GradientStop { position: 0.62; color: "#00ffffff" }
                        GradientStop { position: 0.76; color: "#24ffffff" }
                        GradientStop { position: 0.86; color: "#00ffffff" }
                    }
                    strokeWidth: -1
                    PathSvg { path: "M-13.46 -3.85A14 14 0 1 1 -13.46 3.85L-3.84 3.85A5.44 5.44 0 1 0 -3.84 -3.85Z" }
                }
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: "#99ffffff"; strokeWidth: 0.7
                    PathSvg { path: "M-13.04 -3.85A13.6 13.6 0 1 1 -13.04 3.85" }
                }
            }
        }
    }
    Item {      // the reader
        x: 37
        y: root.at(root.readerY, root.t)
        Item {      // the arm, sliding out of the grille
            y: -12
            width: root.at(root.armOut, root.t)
            height: 24
            clip: true
            Shape {
                y: 12
                width: 0; height: 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: "#73a9cbe0"; strokeWidth: -1; PathSvg { path: "M0 -3.85H30.74A5.74 5.74 0 0 0 30.74 3.85H0Z" } }
                ShapePath { fillColor: Qt.rgba(root.tintColour.r, root.tintColour.g, root.tintColour.b, root.tintNow); strokeWidth: -1; PathSvg { path: "M0 -3.85H30.74A5.74 5.74 0 0 0 30.74 3.85H0Z" } }
                ShapePath { fillColor: "transparent"; strokeColor: "#99ffffff"; strokeWidth: 0.7; capStyle: ShapePath.RoundCap; PathSvg { path: "M0 -3.85H30.74M0 3.85H30.74" } }
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: -3.85; x2: 0; y2: 3.85
                        GradientStop { position: 0; color: "#6bffffff" }
                        GradientStop { position: 0.45; color: "#0fffffff" }
                        GradientStop { position: 1; color: "#00ffffff" }
                    }
                    PathSvg { path: "M0 -3.85H30.74A5.74 5.74 0 0 0 30.74 3.85H0Z" }
                }
            }
        }
        Item {      // the ring over the disc's centre: it pushes out of the arm's end and grows to full size
            readonly property real v: root.at(root.ringOut, root.t)
            x: 30.74 + 4.26 * v
            scale: 0.67 + 0.33 * v
            opacity: Math.min(1, v * 1.6)
            Shape {
                width: 0; height: 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath { fillColor: "#73a9cbe0"; strokeWidth: -1; PathSvg { path: "M-5.74 0A5.74 5.74 0 1 0 5.74 0A5.74 5.74 0 1 0 -5.74 0Z" } }
                ShapePath { fillColor: Qt.rgba(root.tintColour.r, root.tintColour.g, root.tintColour.b, root.tintNow); strokeWidth: -1; PathSvg { path: "M-5.74 0A5.74 5.74 0 1 0 5.74 0A5.74 5.74 0 1 0 -5.74 0Z" } }
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: -5.74; y1: -5.74; x2: 5.74; y2: 5.74
                        GradientStop { position: 0; color: "#00ffffff" }
                        GradientStop { position: 0.26; color: "#57ffffff" }
                        GradientStop { position: 0.4; color: "#0affffff" }
                        GradientStop { position: 0.62; color: "#00ffffff" }
                        GradientStop { position: 0.76; color: "#24ffffff" }
                        GradientStop { position: 0.86; color: "#00ffffff" }
                    }
                    PathSvg { path: "M-5.74 0A5.74 5.74 0 1 0 5.74 0A5.74 5.74 0 1 0 -5.74 0Z" }
                }
                ShapePath { fillColor: "transparent"; strokeColor: "#99ffffff"; strokeWidth: 0.7; capStyle: ShapePath.RoundCap; PathSvg { path: "M-4.26 -3.85A5.74 5.74 0 1 1 -4.26 3.85" } }
            }
        }
    }
}
