import QtQuick
import QtQuick.Effects

// Streamline's S in one colour (the theme's, unless told otherwise). Drawn from a large picture of the logo's S
// (packaging/icons/logo-mark.png, made by make_icons.py) rather than as a shape, so its edges stay smooth at any size.
Item {
    id: root
    property color color: settings.ink
    property real size: 52                       // the S's width; its height follows the logo's proportions
    implicitWidth: size
    implicitHeight: size * 464 / 654
    width: implicitWidth
    height: implicitHeight
    Accessible.role: Accessible.Graphic
    Accessible.name: "Streamline"

    Image {
        id: mark
        anchors.fill: parent
        source: "qrc:/brand/logo-mark.png"
        sourceSize: Qt.size(654, 464)
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true                             // shrinks without jagged edges
        visible: false
    }
    // the white S, turned the chosen colour: white takes the colour exactly, and its soft edges keep their softness
    MultiEffect {
        anchors.fill: parent
        source: mark
        colorization: 1.0
        colorizationColor: root.color
    }
}
