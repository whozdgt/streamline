import QtQuick

// A small note that rises from the bottom when points are earned or lost ("+25 · Finished 3 days early"), then goes.
// Several in quick succession become one note with their sum.
Item {
    id: root
    property real bottomGap: 96                  // above the bottom bar
    property int sum: 0
    property string why: ""
    property bool showing: false
    visible: opacity > 0 && settings.pointsOn !== false
    opacity: showing ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
    width: Math.min(parent ? parent.width - 32 : 360, Math.max(200, row.implicitWidth + 36))
    height: 46
    x: ((parent ? parent.width : 0) - width) / 2
    y: (parent ? parent.height : 0) - bottomGap - height + (showing ? 0 : 16)
    Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

    Connections {
        target: points
        function onEarned(p, w) {
            if (settings.screenshot === true) return
            root.sum = root.showing ? root.sum + p : p
            root.why = root.showing && root.why !== "" ? root.why + " · " + w : w
            if (root.why.length > 80) root.why = w
            root.showing = true
            hide.restart()
        }
    }
    Timer { id: hide; interval: 2600; onTriggered: root.showing = false }

    Rectangle {
        anchors.fill: parent
        radius: settings.round ? 23 : 0
        color: settings.ink
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Text {
                visible: root.sum !== 0
                anchors.verticalCenter: parent.verticalCenter
                font.family: fonts.family
                textFormat: Text.PlainText
                text: root.sum > 0 ? "+" + root.sum : "−" + (-root.sum)
                font.pixelSize: Math.round(16 * fonts.scale)
                font.weight: Font.Black
                color: root.sum < 0 ? "#ff8a8d" : settings.onInk
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.parent ? root.parent.width - 120 : 260)
                elide: Text.ElideRight
                font.family: fonts.family
                textFormat: Text.PlainText
                text: root.why
                font.pixelSize: Math.round(13 * fonts.scale)
                color: settings.onInk
            }
        }
        MouseArea { anchors.fill: parent; onClicked: root.showing = false }
    }
    Accessible.role: Accessible.AlertMessage
    Accessible.name: (root.sum > 0 ? "Plus " + root.sum + " points. " : root.sum < 0 ? "Minus " + (-root.sum) + " points. " : "") + root.why
}
