import QtQuick

// Home's study pet, as a slim banner: your active pet (worried about what's due, happy after you've done something,
// sleepy when you haven't studied today), one line from it, and Focus. Tapping it opens your pets.
// Before your first pet: the crate waiting for you.
Rectangle {
    id: root
    signal petsRequested()
    signal focusRequested()
    readonly property var info: { points.total; return points.activePet !== "" ? points.pet(points.activePet) : ({}) }
    readonly property bool hasPet: points.activePet !== ""
    readonly property string mood: { points.total; todos.revision; return points.petMood() }
    readonly property string line: { points.total; todos.revision; return points.petLine() }
    visible: settings.pointsOn !== false
    implicitHeight: visible ? Math.max(76, words.implicitHeight + 20, buttons.implicitHeight + 20) : 0
    radius: settings.round ? 18 : 0
    color: ma.containsMouse ? settings.boxHover : settings.boxFill
    border.width: settings.round ? 0 : 1
    border.color: settings.boxLine
    Accessible.role: Accessible.Button
    Accessible.name: (hasPet ? info.name + ": " + line : "A crate is waiting") + ". Open your pets"
    Accessible.onPressAction: root.petsRequested()

    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.petsRequested() }

    PetImage {
        id: pic
        visible: root.hasPet
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        size: 68
        pet: points.activePet
        mood: root.mood
        bob: true
    }
    Image {
        visible: !root.hasPet
        x: 8
        anchors.verticalCenter: parent.verticalCenter
        width: 60; height: 60
        source: "qrc:/pets/crate.png"
        sourceSize: Qt.size(256, 256)
        smooth: true; mipmap: true
    }
    Column {
        id: words
        anchors { left: parent.left; leftMargin: 80; right: buttons.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
        spacing: 3
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.family: fonts.family
            textFormat: Text.PlainText
            font.pixelSize: Math.round(13 * fonts.scale)
            font.weight: Font.Bold
            color: settings.ink
            text: root.hasPet ? (function(f) { return /[.!?…]$/.test(f) ? f : f + "." })(root.line.split(". ")[0])      // the first sentence fits the banner
                  : points.freeCrates > 0 ? "A free crate is waiting for you!"
                  : "Earn " + points.crateCost + " points for your first crate"
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            font.family: fonts.family
            textFormat: Text.PlainText
            font.pixelSize: Math.round(11.5 * fonts.scale)
            color: settings.inkSoft
            text: (root.hasPet ? root.info.name + " · " : "") + points.total.toLocaleString(Qt.locale(), "f", 0) + " pts"
                  + (points.freeCrates > 0 ? " · " + points.freeCrates + (points.freeCrates === 1 ? " free crate" : " free crates") : "")
        }
    }
    Column {            // Focus, and a clear way to your pets and crates
        id: buttons
        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
        spacing: 6
        Btn {
            width: Math.max(implicitWidth, petsBtn.implicitWidth)
            label: root.hasPet ? "Focus" : "Open"
            onClicked: root.hasPet ? root.focusRequested() : root.petsRequested()
        }
        Btn {
            id: petsBtn
            visible: root.hasPet
            width: parent.width
            primary: false
            label: "Pets"
            onClicked: root.petsRequested()
        }
    }
}
