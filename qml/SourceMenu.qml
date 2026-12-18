import QtQuick

// Phones, the Library: the menu under the sources button. Everything, this phone and each server that's switched on
// (a tick by the one you're listening from), then adding a server and choosing the music folder.
Rectangle {
    id: root
    property bool open: false
    property var sources: []                // [{ id, name, icon }]
    property string current: ""             // the source in use ("" = everything)
    signal picked(string id)
    signal addServer()
    signal musicFolder()
    width: 252
    height: col.implicitHeight + 12
    radius: settings.round ? 18 : 0
    color: settings.surface
    border.width: 1
    border.color: settings.boxLine
    // it unfolds from the button above its right-hand corner
    transformOrigin: Item.TopRight
    opacity: open ? 1 : 0
    scale: open ? 1 : 0.94
    visible: opacity > 0
    enabled: open                            // fading out, it takes no more taps
    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    Accessible.role: Accessible.PopupMenu
    Accessible.name: "Sources"

    MouseArea { anchors.fill: parent }      // a tap between the lines stays in the menu

    // one line: an icon, a name and, for the source in use, a tick
    component Line: Item {
        id: line
        property string icon
        property string label
        property bool ticked: false
        signal picked()
        width: parent ? parent.width : 0
        height: 46
        Accessible.role: Accessible.MenuItem
        Accessible.name: label
        Accessible.checked: ticked
        Accessible.onPressAction: line.picked()
        Rectangle {      // pressed, or under the pointer
            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
            radius: settings.round ? 12 : 0
            color: settings.ink
            opacity: lineMa.pressed ? 0.12 : (lineMa.containsMouse ? 0.06 : 0)
        }
        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: line.icon; size: 18; color: settings.ink }
        Text {
            x: 50
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 44
            elide: Text.ElideRight
            font.family: fonts.family
            textFormat: Text.PlainText
            text: line.label
            font.pixelSize: Math.round(14 * fonts.scale)
            font.weight: line.ticked ? Font.DemiBold : Font.Normal
            color: settings.ink
        }
        Text {
            visible: line.ticked
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            font.family: fonts.family
            textFormat: Text.PlainText
            text: "✓"
            font.pixelSize: Math.round(15 * fonts.scale)
            font.bold: true
            color: settings.accent
        }
        MouseArea { id: lineMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: line.picked() }
    }

    Column {
        id: col
        y: 6
        width: parent.width
        Text {
            leftPadding: 18
            topPadding: 8
            bottomPadding: 4
            font.family: fonts.family
            textFormat: Text.PlainText
            text: "SOURCES"
            font.pixelSize: Math.round(11 * fonts.scale)
            font.weight: Font.Bold
            font.letterSpacing: 1
            color: settings.inkSoft
        }
        Repeater {
            model: root.sources
            Line {
                required property var modelData
                icon: modelData.icon
                label: modelData.name
                ticked: root.current === modelData.id
                onPicked: root.picked(modelData.id)
            }
        }
        Item {
            width: parent.width
            height: 13
            Rectangle { x: 18; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 36; height: 1; color: settings.boxLine }
        }
        Line { icon: "plus"; label: "Add a server…"; onPicked: root.addServer() }
        Line { icon: "folder"; label: "Music folder…"; onPicked: root.musicFolder() }
    }
}
