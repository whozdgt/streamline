import QtQuick

// A slim line of your points: the streak, the level with how far through it you are, and the total.
// Tapping it opens the points page.
Rectangle {
    id: root
    signal opened()
    readonly property real through: points.levelEnd > points.levelStart
                                    ? (points.lifetime - points.levelStart) / (points.levelEnd - points.levelStart) : 0
    visible: settings.pointsOn !== false
    implicitWidth: 300
    implicitHeight: 48
    radius: settings.round ? 14 : 0
    color: ma.containsMouse ? settings.boxHover : settings.boxFill
    border.width: settings.round ? 0 : 1
    border.color: settings.boxLine
    Accessible.role: Accessible.Button
    Accessible.name: "Points: " + points.total + ", level " + points.level + ", " + points.streak + " day streak. Open the points page"
    Accessible.onPressAction: root.opened()

    Row {
        id: left
        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
        spacing: 6
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "flame"; size: 18
            color: points.activeToday ? "#ff5a1f" : settings.inkSoft          // lit once today counts
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            font.family: fonts.family
            textFormat: Text.PlainText
            text: points.streak === 1 ? "1 day" : points.streak + " days"
            font.pixelSize: Math.round(13 * fonts.scale)
            font.weight: Font.DemiBold
            color: settings.ink
        }
    }
    Item {          // the level, and a bar of how far to the next
        anchors { left: left.right; leftMargin: 16; right: total.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        height: 30
        Text {
            id: lvl
            font.family: fonts.family
            textFormat: Text.PlainText
            text: "Level " + points.level
            font.pixelSize: Math.round(12 * fonts.scale)
            color: settings.inkSoft
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
            height: 5
            radius: settings.round ? 2.5 : 0
            color: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.13)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.through))
                height: parent.height
                radius: parent.radius
                color: settings.accent
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
    }
    Text {
        id: total
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        font.family: fonts.family
        textFormat: Text.PlainText
        text: points.total.toLocaleString(Qt.locale(), "f", 0) + " pts"
        font.pixelSize: Math.round(14 * fonts.scale)
        font.weight: Font.Black
        color: settings.ink
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.opened() }
}
