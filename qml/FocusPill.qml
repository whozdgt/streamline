import QtQuick

// While a focus session runs and you're using another part of Streamline (notes, cards, to-dos, music): the time
// left and your pet, at the top. Tapping it goes back to the focus screen.
Rectangle {
    id: root
    property string time
    signal clicked()
    width: row.implicitWidth + 28
    height: 44
    radius: settings.round ? 22 : 0
    color: settings.accent
    Accessible.role: Accessible.Button
    Accessible.name: "Focusing, " + time + " left. Back to focus"
    Accessible.onPressAction: clicked()
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        PetImage { visible: points.activePet !== ""; size: 32; pet: points.activePet; anchors.verticalCenter: parent.verticalCenter }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            font.family: fonts.family
            textFormat: Text.PlainText
            text: root.time + " · Back to focus"
            font.pixelSize: Math.round(13 * fonts.scale)
            font.weight: Font.Bold
            color: settings.onInk
        }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
