import QtQuick

// The tutorial: what the less obvious parts of Streamline do, one topic open at a time.
// Opening it counts as having seen it: the notes and tip boxes that explain these features stop showing in the app.
Rectangle {
    id: root
    signal back()
    property real topInset: 0
    property real bottomInset: 0
    property real t: 10                     // seconds since it opened, for the intro (10 = settled)
    property string open: "pods"
    property bool settled: false            // a topic opened by hand shows its text at once
    color: settings.ground
    clip: true

    readonly property var topics: [
        { id: "pods", title: "Pods", body: "Point a \"pod\" at a folder of your unorganised work, and Streamline will sort the documents into topics for you. this system won't change your files unless you press “Move the files into topic folders”." },
        { id: "spec", title: "Specification finder", body: "Pick your exam board and course, and a pod sorts your notes by the points in its specification, so you can see what you have covered and what is missing." },
        { id: "ai", title: "Meaning and writer models", body: "Two free AI models that run locally on your device. The meaning LLM groups documents that are about the same thing; the writer names each topic. Without them, pods sort basically by key words." },
        { id: "cards", title: "Flashcards", body: "Rate each card as you study. Cards you find hard will come back quicker, easy ones later, so you only see a card just before you would forget it." },
        { id: "todo", title: "To-dos, steps and reminders", body: "Give the to-do list a subject and steps to tick off as you go. Its priority follows the due date (a flame when it's close) unless you set one. A repeating to-do moves on to its next date when you tick it off. On Android, Streamline reminds you each morning of what's due and the day before it's due, and has two home-screen widgets: your to-dos, and the song that's playing." },
        { id: "record", title: "Spinning record", body: "Turn it on in Settings, Look. In the full-screen player, spin the record clockwise to speed the song up and anticlockwise to slow it down; let go and it eases back." },
        { id: "tops", title: "Top artists", body: "Counted from what you play, on all your devices when you are signed in. Your profile page chooses who else sees them: everyone, friends or nobody." },
        { id: "code", title: "Recovery code", body: "Shown once when you make an account. It is the only way to reset a forgotten password, so for the love of GOD please keep it somewhere safe." }
    ]

    function rise(d) { const p = Math.max(0, Math.min(1, (t - d) / 0.7)); return 1 - Math.pow(1 - p, 4) }
    function play() {
        settled = false
        open = "pods"
        flick.contentY = 0
        if (settings.screenshot === true) return
        intro.restart()
    }
    onVisibleChanged: if (visible) { settings.tutorialSeen = true; play() }
    Component.onCompleted: if (visible) { settings.tutorialSeen = true; play() }

    NumberAnimation { id: intro; target: root; property: "t"; from: 0; to: 2.4; duration: 2400 }

    MouseArea { anchors.fill: parent }      // nothing behind it takes clicks
    IntroGlow { t: root.t }

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.y + col.implicitHeight + 32 + root.bottomInset
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: Math.min(root.width - 48, 560)
            x: (root.width - width) / 2
            y: root.topInset + 20
            spacing: 14

            Item {      // Back
                width: backRow.width + 8; height: 44
                opacity: root.rise(0.3)
                transform: Translate { y: 18 * (1 - root.rise(0.3)) }
                Accessible.role: Accessible.Button
                Accessible.name: "Back"
                Accessible.onPressAction: root.back()
                Row {
                    id: backRow
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Icon { name: "back"; size: 18; color: settings.ink; anchors.verticalCenter: parent.verticalCenter }
                    Text { font.family: fonts.family; textFormat: Text.PlainText; text: "Back"; font.pixelSize: Math.round(14 * fonts.scale); color: settings.ink; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.back() }
            }

            Column {
                width: parent.width
                spacing: 6
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "Tutorial"
                    font.pixelSize: Math.round(26 * fonts.scale)
                    font.weight: Font.Black
                    color: settings.ink
                    opacity: root.rise(0.45)
                    transform: Translate { y: 18 * (1 - root.rise(0.45)) }
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.2
                    text: "What the less obvious parts of Streamline do. Tap one to read it; skip any you like, everything (except the app) is optional."
                    font.pixelSize: Math.round(13 * fonts.scale)
                    color: settings.inkSoft
                    opacity: root.rise(0.58)
                    transform: Translate { y: 18 * (1 - root.rise(0.58)) }
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.2
                    text: "Since you've opened the tutorial, the tip boxes that explain these features won't pop up inside of the app."
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: settings.inkSoft
                    opacity: root.rise(0.68)
                    transform: Translate { y: 18 * (1 - root.rise(0.68)) }
                }
            }

            Column {
                width: parent.width
                spacing: 8
                Repeater {
                    model: root.topics
                    Rectangle {
                        id: topic
                        required property var modelData
                        required property int index
                        readonly property bool isOpen: root.open === modelData.id
                        readonly property real p: root.rise(0.8 + index * 0.08)
                        width: parent.width
                        height: 48 + bodyBox.height
                        radius: settings.round ? 14 : 0
                        color: settings.boxFill
                        border.width: settings.round ? 0 : 1
                        border.color: settings.boxLine
                        clip: true
                        opacity: p
                        transform: Translate { y: 18 * (1 - topic.p) }

                        Item {
                            width: parent.width; height: 48
                            Accessible.role: Accessible.Button
                            Accessible.name: topic.modelData.title
                            Accessible.onPressAction: { root.settled = true; root.open = topic.isOpen ? "" : topic.modelData.id }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                x: 14; width: parent.width - 52
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: topic.modelData.title
                                font.pixelSize: Math.round(14 * fonts.scale); font.weight: Font.DemiBold
                                color: settings.ink
                            }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                text: topic.isOpen ? "−" : "+"
                                font.pixelSize: Math.round(16 * fonts.scale)
                                color: settings.inkSoft
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.settled = true; root.open = topic.isOpen ? "" : topic.modelData.id } }
                        }
                        Item {
                            id: bodyBox
                            y: 48
                            width: parent.width
                            height: topic.isOpen ? bodyText.implicitHeight + 14 : 0
                            Behavior on height { enabled: root.settled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            Text {
                                id: bodyText
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                x: 14; width: parent.width - 28
                                wrapMode: Text.Wrap
                                lineHeight: 1.25
                                text: topic.modelData.body
                                font.pixelSize: Math.round(12.5 * fonts.scale)
                                color: settings.inkSoft
                                opacity: topic.isOpen ? (root.settled ? 1 : root.rise(1.0 + topic.index * 0.08)) : 0
                                Behavior on opacity { enabled: root.settled; NumberAnimation { duration: 250 } }
                            }
                        }
                    }
                }
            }
        }
    }
}
