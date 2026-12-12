import QtQuick

// A one-line text box with a hint that fades once you type.
Rectangle {
    id: root
    property string placeholder
    property bool secret: false
    property alias text: input.text
    property Item nextField: null          // Tab jumps here
    signal accepted()
    function focusInput() { input.forceActiveFocus() }
    function clear() { input.text = "" }

    readonly property color pri: settings.ink
    implicitWidth: 200
    implicitHeight: 44
    // Classic over the album-colour glow: the page's own tinted box, not a white slab
    readonly property bool overGlow: !settings.round && settings.adaptive && player.hasTrack
    color: settings.round ? settings.field : overGlow ? settings.boxFill : Qt.rgba(1, 1, 1, 0.85); radius: settings.round ? 10 : 0
    border.width: 1
    border.color: input.activeFocus ? Qt.rgba(pri.r, pri.g, pri.b, 0.6) : overGlow ? settings.boxLine : Qt.rgba(0, 0, 0, 0.2)

    Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        visible: input.text.length === 0
        x: 14
        width: parent.width - 28
        elide: Text.ElideRight
        anchors.verticalCenter: parent.verticalCenter
        text: root.placeholder
        font.pixelSize: Math.round(14 * fonts.scale)
        color: settings.round ? settings.inkSoft : Qt.rgba(0, 0, 0, 0.5)      // Midnight's boxes are dark: the hint must still read
    }
    TextInput {
        font.family: fonts.family
        id: input
        anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
        verticalAlignment: TextInput.AlignVCenter
        font.pixelSize: Math.round(14 * fonts.scale)
        color: root.pri
        clip: true
        selectByMouse: true
        echoMode: root.secret ? TextInput.Password : TextInput.Normal
        onAccepted: root.accepted()
        Keys.onTabPressed: (e) => { if (root.nextField) root.nextField.focusInput(); e.accepted = true }
    }
}
