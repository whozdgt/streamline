import QtQuick
import QtQuick.Effects

// One study pet's picture (packaging/pets/app: 192 px each, with happy, sleepy and worried faces).
// hidden: a pale shape for one you haven't found yet. Decoded at the size shown, so a grid of them stays light.
Item {
    id: root
    property string pet
    property string mood: "normal"            // normal | happy | sleepy | worried
    property bool hidden: false
    property real size: 96
    property bool bob: false                  // a gentle up and down, for the pet on Home and in focus mode
    implicitWidth: size
    implicitHeight: size
    width: implicitWidth
    height: implicitHeight
    Accessible.role: Accessible.Graphic

    Image {
        id: img
        width: root.size
        height: root.size
        source: root.pet === "" ? "" : "qrc:/pets/" + root.pet + (root.mood === "normal" || root.hidden ? "" : "-" + root.mood) + ".png"
        sourceSize: Qt.size(Math.min(192, Math.ceil(root.size * Screen.devicePixelRatio)), Math.min(192, Math.ceil(root.size * Screen.devicePixelRatio)))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        asynchronous: true
        visible: !root.hidden
        SequentialAnimation on y {
            running: root.bob && root.visible && Qt.application.state === Qt.ApplicationActive
            loops: Animation.Infinite
            NumberAnimation { from: 0; to: -root.size * 0.04; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { from: -root.size * 0.04; to: 0; duration: 1400; easing.type: Easing.InOutSine }
        }
    }
    // not found yet: the pet's outline in the theme's colour, faint
    MultiEffect {
        anchors.fill: img
        source: img
        visible: root.hidden
        brightness: 1
        colorization: 1
        colorizationColor: settings.ink
        opacity: 0.16
    }
}
