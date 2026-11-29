import QtQuick

// A tip shown once: a title, a line or two, and "Got it". The caller remembers that it was seen (a settings flag).
Rectangle {
    id: root
    property string title
    property string body
    signal dismissed()
    implicitWidth: 320
    implicitHeight: col.implicitHeight + 32
    radius: settings.round ? 16 : 0
    color: settings.round ? settings.surface : settings.ground
    border.width: 2
    border.color: settings.accent
    Accessible.role: Accessible.Dialog
    Accessible.name: title

    MouseArea { anchors.fill: parent }      // taps on the card don't reach what's under it
    Column {
        id: col
        x: 16; y: 16
        width: root.width - 32
        spacing: 8
        Text {
            font.family: fonts.family
            textFormat: Text.PlainText
            width: parent.width; wrapMode: Text.Wrap
            text: root.title
            font.pixelSize: Math.round(15 * fonts.scale); font.weight: Font.DemiBold
            color: settings.ink
        }
        Text {
            font.family: fonts.family
            textFormat: Text.PlainText
            width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.3
            text: root.body
            font.pixelSize: Math.round(13 * fonts.scale)
            color: settings.inkSoft
        }
        Btn { label: "Got it"; onClicked: root.dismissed() }
    }
}
