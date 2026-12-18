import QtQuick
import QtQuick.Shapes

// One CD, for the Library's CD rack and the row of CDs under it: a silver disc with a slice in its playlist's colour
// and a dark centre. Drawn in a 100 by 100 box; give it any size. In the rack the silver sits a little darker (dim);
// in the row it has a sheen and a fine edge as well.
Item {
    id: root
    property color colour: "#ff8fd8"
    property bool spinning: false
    property bool dim: true                 // the rack's discs: darker silver, no sheen
    width: 100
    height: 100

    Item {
        width: 100
        height: 100
        scale: root.width / 100
        transformOrigin: Item.TopLeft

        Item {      // the disc and its slice turn together
            width: 100
            height: 100
            property real angle: 0
            NumberAnimation on angle { from: 0; to: 360; duration: 3000; loops: Animation.Infinite; running: root.spinning && root.visible }
            rotation: root.spinning ? angle : 0
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 4; y1: 4; x2: 96; y2: 96
                        GradientStop { position: 0; color: root.dim ? "#aba9af" : "#c3c2c8" }
                        GradientStop { position: 0.45; color: root.dim ? "#827d8f" : "#948fa3" }
                        GradientStop { position: 0.55; color: root.dim ? "#98aaa5" : "#aec2bd" }
                        GradientStop { position: 1; color: root.dim ? "#6e697e" : "#7e7890" }
                    }
                    PathSvg { path: "M4 50A46 46 0 1 0 96 50A46 46 0 1 0 4 50Z" }
                }
                ShapePath {
                    strokeWidth: -1
                    fillColor: root.colour
                    PathSvg { path: "M50 4A46 46 0 0 1 96 50L72 50A22 22 0 0 0 50 28Z" }
                }
                ShapePath { strokeWidth: -1; fillColor: "#0f0e15"; PathSvg { path: "M38 50A12 12 0 1 0 62 50A12 12 0 1 0 38 50Z" } }
                ShapePath { strokeWidth: -1; fillColor: "#2a2638"; PathSvg { path: "M44 50A6 6 0 1 0 56 50A6 6 0 1 0 44 50Z" } }
            }
        }
        Shape {      // the row's CDs: light catching the surface, and a fine edge
            anchors.fill: parent
            visible: !root.dim
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    x1: 4; y1: 4; x2: 96; y2: 96
                    GradientStop { position: 0; color: "#00ffffff" }
                    GradientStop { position: 0.3; color: "#61ffffff" }
                    GradientStop { position: 0.45; color: "#00ffffff" }
                    GradientStop { position: 0.75; color: "#29ffffff" }
                    GradientStop { position: 0.88; color: "#00ffffff" }
                }
                PathSvg { path: "M4 50A46 46 0 1 0 96 50A46 46 0 1 0 4 50Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: "#4dffffff"
                strokeWidth: 1.4
                PathSvg { path: "M4.8 50A45.2 45.2 0 1 0 95.2 50A45.2 45.2 0 1 0 4.8 50Z" }
            }
            ShapePath { strokeWidth: -1; fillColor: "#0f0e15"; PathSvg { path: "M38 50A12 12 0 1 0 62 50A12 12 0 1 0 38 50Z" } }
            ShapePath { strokeWidth: -1; fillColor: "#2a2638"; PathSvg { path: "M44 50A6 6 0 1 0 56 50A6 6 0 1 0 44 50Z" } }
        }
    }
}
