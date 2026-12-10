import QtQuick

// Making or changing a flashcard on the card itself: the front holds the question, the back the answer, the way it
// looks when you study. Enter on the front turns it over; Enter on the back sends submitted() (Shift+Enter: a new line).
Rectangle {
    id: root
    property alias front: frontEdit.text
    property alias back: backEdit.text
    property bool onBack: false
    property int minHeight: 230
    property string number: ""                 // "Card 13", shown in the corner of the front
    signal submitted()

    function clear() { frontEdit.text = ""; backEdit.text = ""; turnTo(false, false) }
    function focusInput() { (onBack ? backEdit : frontEdit).forceActiveFocus() }
    function turnTo(back, animate) {
        if (back === onBack) { focusInput(); return }
        if (animate === false || settings.screenshot === true) { onBack = back; focusInput(); return }
        flip.toBack = back
        flip.restart()
    }
    function turn() { turnTo(!onBack, true) }

    implicitWidth: 300
    implicitHeight: Math.max(minHeight, (onBack ? backEdit : frontEdit).contentHeight + 110)
    radius: settings.round ? 20 : 0
    color: onBack ? Qt.darker(settings.cardFill, settings.round ? 1.0 : 1.03) : settings.cardFill
    border.width: (frontEdit.activeFocus || backEdit.activeFocus) ? 2 : 1
    border.color: (frontEdit.activeFocus || backEdit.activeFocus) ? Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.6) : settings.boxLine
    transform: Scale { id: squash; origin.x: root.width / 2; xScale: 1 }

    // a quick turn: squeeze to an edge, change sides, open out again
    SequentialAnimation {
        id: flip
        property bool toBack: false
        NumberAnimation { target: squash; property: "xScale"; to: 0; duration: 110; easing.type: Easing.InQuad }
        ScriptAction { script: { root.onBack = flip.toBack; root.focusInput() } }
        NumberAnimation { target: squash; property: "xScale"; to: 1; duration: 130; easing.type: Easing.OutQuad }
    }

    Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        x: 20; y: 16
        text: root.onBack ? "BACK · ANSWER" : "FRONT · QUESTION"
        font.pixelSize: Math.round(11 * fonts.scale); font.letterSpacing: 1; color: settings.inkSoft
    }
    Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        anchors { right: parent.right; rightMargin: 20; top: parent.top; topMargin: 16 }
        width: Math.min(implicitWidth, root.width * 0.45)
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignRight
        // on the back, the question it answers, as a reminder
        text: root.onBack ? (frontEdit.text.trim() || "Turn over for the question") : root.number
        font.pixelSize: Math.round(11 * fonts.scale); color: settings.inkSoft
    }
    Rectangle { x: 0; y: 42; width: parent.width; height: 1; color: settings.boxLine }      // an index card's top rule

    component Side: TextEdit {
        id: side
        property string placeholder
        anchors { left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24; top: parent.top; topMargin: 62; bottom: parent.bottom; bottomMargin: 20 }
        font.family: fonts.family
        color: settings.ink
        wrapMode: TextEdit.Wrap
        horizontalAlignment: TextEdit.AlignHCenter
        verticalAlignment: TextEdit.AlignVCenter
        selectByMouse: true
        textFormat: TextEdit.PlainText
        Text {          // what to write, until something is
            visible: side.text.length === 0
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font: side.font
            textFormat: Text.PlainText
            text: side.placeholder
            color: settings.inkSoft
            opacity: 0.8
        }
    }
    Side {
        id: frontEdit
        visible: !root.onBack
        placeholder: "Type the question or term"
        font.pixelSize: Math.round(20 * fonts.scale)
        font.weight: Font.DemiBold
        Accessible.name: "Question"
        Keys.onPressed: (e) => {
            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) {
                if (e.modifiers & Qt.ControlModifier) root.submitted(); else root.turnTo(true, true)
                e.accepted = true
            }
        }
        Keys.onTabPressed: (e) => { root.turnTo(true, true); e.accepted = true }
    }
    Side {
        id: backEdit
        visible: root.onBack
        placeholder: "Type the answer or definition"
        font.pixelSize: Math.round(17 * fonts.scale)
        Accessible.name: "Answer"
        Keys.onPressed: (e) => {
            if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !(e.modifiers & Qt.ShiftModifier)) { root.submitted(); e.accepted = true }
        }
        Keys.onTabPressed: (e) => { root.turnTo(false, true); e.accepted = true }
    }
    MouseArea {         // the whole card takes the tap, not only its lines of text
        anchors.fill: parent
        z: -1
        cursorShape: Qt.IBeamCursor
        onClicked: root.focusInput()
    }
}
