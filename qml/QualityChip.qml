import QtQuick

Item {
    id: root
    property string line1
    property string line2
    readonly property color pri: settings.ink
    // (implicit sizes: the player bar's row centres it by them)
    implicitWidth: Math.max(104, col.x + col.implicitWidth + (settings.round ? 11 : 0))
    implicitHeight: col.implicitHeight + (settings.round ? 10 : 4)

    Rectangle {      // Classic: a stripe of accent; Midnight: a soft pill
        width: settings.round ? parent.width : 3
        height: parent.height
        radius: settings.round ? 12 : 0
        color: settings.round ? settings.chipFill : settings.accent
    }
    Column {
        id: col
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        Text { font.family: fonts.family; textFormat: Text.PlainText; text: root.line1; font.pixelSize: Math.round(11 * fonts.scale); font.weight: Font.DemiBold; color: root.pri }
        Text { font.family: fonts.family; textFormat: Text.PlainText; text: root.line2; font.pixelSize: Math.round(10 * fonts.scale); color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72) }
    }
}
