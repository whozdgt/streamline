import QtQuick

// One person in a list: picture, name, a line under it, and whatever buttons the page puts on the right.
Rectangle {
    id: root
    property var person: ({})
    property string sub
    property bool small: false
    default property alias actions: acts.data
    signal opened()
    readonly property color pri: settings.ink

    height: small ? 52 : 62
    color: ma.containsMouse ? (settings.solid ? settings.boxHover : Qt.rgba(1, 1, 1, 0.55)) : (settings.solid ? settings.boxFill : Qt.rgba(1, 1, 1, 0.35))

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.opened() }
    Avatar {
        id: av
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: root.small ? 32 : 40
        height: width
        source: root.person.avatar || ""
    }
    Column {
        anchors { left: av.right; leftMargin: 12; right: acts.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        Text {
            font.family: fonts.family
            textFormat: Text.PlainText
            width: parent.width
            text: root.person.name || ""
            elide: Text.ElideRight
            font.pixelSize: Math.round(14 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
        }
        Text {
            font.family: fonts.family
            textFormat: Text.PlainText
            width: parent.width
            visible: root.sub !== ""
            text: root.sub
            elide: Text.ElideRight
            font.pixelSize: Math.round(11 * fonts.scale); color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
        }
    }
    Row {
        id: acts
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 8
    }
}
