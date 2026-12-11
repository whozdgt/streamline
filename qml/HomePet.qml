import QtQuick

// Home's study pet: your active pet, how it's feeling (about what's due, what you've done today), and a way into
// focus mode. Before your first pet, the crate waiting for you.
Rectangle {
    id: root
    signal petsRequested()
    signal focusRequested()
    readonly property var info: { points.total; return points.activePet !== "" ? points.pet(points.activePet) : ({}) }
    readonly property bool hasPet: points.activePet !== ""
    readonly property string mood: { points.total; todos.revision; return points.petMood() }
    readonly property string line: { points.total; todos.revision; return points.petLine() }
    visible: settings.pointsOn !== false
    implicitHeight: visible ? Math.max(pic.height, body.implicitHeight) + 28 : 0
    radius: settings.round ? 18 : 0
    color: settings.boxFill
    border.width: settings.round ? 0 : 1
    border.color: settings.boxLine

    PetImage {
        id: pic
        visible: root.hasPet
        x: 10; y: 14
        size: 104
        pet: points.activePet
        mood: root.mood
        bob: true
        Accessible.name: root.info.name + ", your study pet, looking " + (root.mood === "normal" ? "content" : root.mood)
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.petsRequested() }
    }
    Image {
        id: crate
        visible: !root.hasPet
        x: 14; y: 14
        width: 96; height: 96
        source: "qrc:/pets/crate.png"
        sourceSize: Qt.size(192, 192)
        smooth: true; mipmap: true
        Accessible.role: Accessible.Graphic
        Accessible.name: "A crate"
    }
    Column {
        id: body
        anchors { left: pic.right; leftMargin: 10; right: parent.right; rightMargin: 14; top: parent.top; topMargin: 14 }
        spacing: 8
        Rectangle {         // what the pet says
            width: parent.width
            height: said.implicitHeight + 20
            radius: settings.round ? 14 : 0
            color: settings.chipFill
            Text {
                id: said
                x: 12; y: 10
                width: parent.width - 24
                wrapMode: Text.Wrap
                font.family: fonts.family
                textFormat: Text.PlainText
                font.pixelSize: Math.round(13 * fonts.scale)
                color: settings.ink
                text: root.hasPet ? root.line
                      : points.freeCrates > 0 ? "You have a free crate! Open it to meet your first study pet."
                      : "Earn " + points.crateCost + " points to open a crate and meet your first study pet."
            }
        }
        Text {
            visible: root.hasPet
            width: parent.width
            elide: Text.ElideRight
            font.family: fonts.family
            textFormat: Text.PlainText
            font.pixelSize: Math.round(11.5 * fonts.scale)
            color: settings.inkSoft
            text: root.hasPet ? root.info.name + " · Lv " + root.info.level + " · " + root.info.focusLabel + " +" + root.info.bonus + "%" : ""
        }
        Row {
            spacing: 8
            Btn { label: root.hasPet ? "Focus" : "Open it"; onClicked: root.hasPet ? root.focusRequested() : root.petsRequested() }
            Btn {
                visible: root.hasPet
                primary: false
                label: points.freeCrates > 0 ? "Pets · " + points.freeCrates + " free" : "Pets"
                onClicked: root.petsRequested()
            }
        }
    }
    states: State {     // no pet yet: the crate sits where the pet will
        when: !root.hasPet
        AnchorChanges { target: body; anchors.left: crate.right }
    }
}
