import QtQuick

Rectangle {
    id: root
    property string text
    property bool active: false
    property bool sub: false
    property bool chevron: false
    property bool open: true
    property bool dim: false
    signal clicked()
    readonly property color pri: settings.ink

    height: sub ? 36 : 40
    radius: settings.round ? height / 2 : 0
    color: active && settings.round ? Qt.rgba(1, 1, 1, 0.12) : active ? (settings.solid ? settings.hiSel : Qt.rgba(1, 1, 1, 0.65)) : (ma.containsMouse && !dim ? (settings.solid ? settings.hiHover : Qt.rgba(1, 1, 1, 0.3)) : "transparent")

    Rectangle { visible: root.active && !settings.round; width: 3; height: parent.height; color: settings.accent }
    Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        anchors { left: parent.left; leftMargin: root.sub ? 28 : 12; right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
        text: root.text
        elide: Text.ElideRight
        font.pixelSize: Math.round((root.sub ? 13 : 14) * fonts.scale)
        font.weight: settings.round && root.active ? Font.Bold : Font.Normal
        color: root.active || settings.round ? root.pri : Qt.rgba(root.pri.r, root.pri.g, root.pri.b, root.dim ? 0.5 : 0.78)
        opacity: settings.round && root.dim ? 0.5 : 1
    }
    Icon {
        visible: root.chevron
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        name: root.open ? "up" : "down"
        size: 16
        color: root.pri
    }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: !root.dim
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
