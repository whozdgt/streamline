import QtQuick

// Phones, the Library: where the music comes from (everything, this phone or a server), in the top-right corner beside
// Settings. Tapping it opens the sources menu (SourceMenu) under it. Short of room (a narrow phone, big text), it
// leaves out the icon, and with less room still it shows the icon alone.
Rectangle {
    id: root
    property string icon: "wave"
    property string label: ""
    property bool open: false
    property real maxWidth: 220
    signal clicked()
    readonly property real pad: 11
    readonly property real sp: 5
    readonly property real arrowRoom: sp + 14 + pad - 2            // the gap before the arrow, the arrow and the right padding
    readonly property real nameW: lbl.implicitWidth
    readonly property bool fitsAll: maxWidth >= pad + 16 + sp + nameW + arrowRoom
    // the name alone if it fits that way (a long server name may be cut short, keeping ten letters or so)
    readonly property bool showName: fitsAll || maxWidth - pad - arrowRoom >= Math.min(nameW, lbl.font.pixelSize * 6)
    readonly property bool showIcon: fitsAll || !showName
    implicitHeight: settings.round ? 44 : 40
    implicitWidth: Math.min(maxWidth, pad + (showIcon ? 16 : 0) + (showIcon && showName ? sp : 0) + (showName ? nameW : 0) + arrowRoom)
    radius: settings.round ? height / 2 : 0
    color: settings.round ? settings.roundButton : settings.boxFill
    border.width: settings.round ? 0 : 1
    border.color: settings.boxLine
    Accessible.role: Accessible.ComboBox
    Accessible.name: "Source: " + label
    Accessible.description: "Where your music comes from"
    Accessible.onPressAction: root.clicked()

    Rectangle {      // a little darker while pressed, and while the pointer is over it or the menu is open
        anchors.fill: parent
        radius: root.radius
        color: settings.ink
        opacity: ma.pressed ? 0.12 : (ma.containsMouse || root.open ? 0.06 : 0)
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }
    Row {
        x: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.sp
        Icon { visible: root.showIcon; anchors.verticalCenter: parent.verticalCenter; name: root.icon; size: 16; color: settings.ink }
        Text {
            id: lbl
            visible: root.showName
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, Math.min(implicitWidth, root.width - root.pad - root.arrowRoom - (root.showIcon ? 16 + root.sp : 0)))
            elide: Text.ElideRight
            font.family: fonts.family
            textFormat: Text.PlainText
            text: root.label
            font.pixelSize: Math.round(13 * fonts.scale)
            font.weight: settings.round ? Font.DemiBold : Font.Medium
            color: settings.ink
        }
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "down"; size: 14; color: settings.inkSoft
            rotation: root.open ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
