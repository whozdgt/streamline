import QtQuick

// Your points: the total and level, the streak, badges, how points are earned, and what earned them lately.
Rectangle {
    id: root
    signal back()
    signal petsRequested()
    property real topInset: 0
    property real bottomInset: 0
    color: settings.ground
    clip: true

    readonly property real through: points.levelEnd > points.levelStart
                                    ? (points.lifetime - points.levelStart) / (points.levelEnd - points.levelStart) : 0
    readonly property var badgeList: { points.total; points.bestStreak; return visible ? points.badges() : [] }
    readonly property var recentList: { points.total; return visible ? points.recent(25) : [] }
    readonly property var rules: [
        { p: "+10 to +45", t: "Finish a to-do early: 10, plus 5 for each day early (up to a week)" },
        { p: "+10", t: "Finish a to-do on the day it's due" },
        { p: "+5", t: "Finish a to-do without a date" },
        { p: "−5 a day", t: "Finish a to-do late (up to −20)" },
        { p: "+1", t: "Each flashcard you review (up to 60 a day)" },
        { p: "+10", t: "Finish a study session of 5 cards or more" },
        { p: "+5 a day", t: "Keep your streak going: 5 for each day in a row, up to 50" },
        { p: "+1 a min", t: "Focus mode: each minute (up to 4 hours a day), and 10 more for finishing 15 minutes or longer" },
        { p: "−100", t: "Open a crate. Your level follows every point you've earned, so spending never lowers it" }
    ]

    MouseArea { anchors.fill: parent }      // nothing behind it takes clicks

    component Label: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        font.pixelSize: Math.round(11 * fonts.scale)
        font.letterSpacing: 1.2
        font.weight: Font.Bold
        color: settings.inkSoft
    }
    component Box: Rectangle {
        default property alias content: inner.data
        width: parent ? parent.width : 0
        height: inner.implicitHeight + 28
        radius: settings.round ? 16 : 0
        color: settings.boxFill
        border.width: settings.round ? 0 : 1
        border.color: settings.boxLine
        Column { id: inner; x: 16; y: 14; width: parent.width - 32; spacing: 10 }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: col.y + col.implicitHeight + 32 + root.bottomInset
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: Math.min(root.width - 48, 560)
            x: (root.width - width) / 2
            y: root.topInset + 20
            spacing: 18

            Item {      // Back
                width: backRow.width + 8; height: 44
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
                spacing: 4
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    text: points.total.toLocaleString(Qt.locale(), "f", 0) + " points"
                    font.pixelSize: Math.round(34 * fonts.scale)
                    font.weight: Font.Black
                    color: settings.ink
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    text: "Level " + points.level + " · " + (points.levelEnd - points.lifetime) + " to level " + (points.level + 1)
                    font.pixelSize: Math.round(14 * fonts.scale)
                    color: settings.inkSoft
                }
            }
            Rectangle {
                width: parent.width
                height: 8
                radius: settings.round ? 4 : 0
                color: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.13)
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, root.through))
                    height: parent.height
                    radius: parent.radius
                    color: settings.accent
                }
            }

            Btn {
                width: parent.width
                large: true
                label: points.freeCrates > 0 ? "Your pets and crates · " + points.freeCrates + " free" : "Your pets and crates"
                onClicked: root.petsRequested()
            }

            Box {
                Row {
                    spacing: 10
                    Icon { name: "flame"; size: 28; color: points.activeToday ? "#ff5a1f" : settings.inkSoft; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            text: points.streak === 0 ? "No streak yet... maybe its time to start one though 🤔" : points.streak + (points.streak === 1 ? " day" : " days") + " in a row"
                            font.pixelSize: Math.round(16 * fonts.scale)
                            font.weight: Font.Bold
                            color: settings.ink
                        }
                        Text {
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            text: "Best: " + points.bestStreak + (points.bestStreak === 1 ? " day" : " days")
                            font.pixelSize: Math.round(12 * fonts.scale)
                            color: settings.inkSoft
                        }
                    }
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: settings.inkSoft
                    text: points.activeToday ? "Today counts!!!! Come back tomorrow to keep it going!"
                          : points.streak > 0 ? "Finish a to-do or review a flashcard today to keep it going."
                          : "Finish a to-do or review a flashcard to start one."
                }
            }

            Label { text: "BADGES" }
            Grid {
                id: badgeGrid
                width: parent.width
                columns: width < 440 ? 2 : 4
                columnSpacing: 10
                rowSpacing: 10
                Repeater {
                    model: root.badgeList
                    Rectangle {
                        id: badge
                        required property var modelData
                        width: (badgeGrid.width - (badgeGrid.columns - 1) * 10) / badgeGrid.columns
                        height: Math.max(96, bcol.implicitHeight + 24)
                        radius: settings.round ? 14 : 0
                        color: settings.boxFill
                        border.width: settings.round ? 0 : 1
                        border.color: settings.boxLine
                        opacity: modelData.got ? 1 : 0.55
                        Accessible.role: Accessible.StaticText
                        Accessible.name: modelData.name + (modelData.got ? ", earned!!" : ", not yet") + ". " + modelData.blurb
                        Column {
                            id: bcol
                            x: 12; y: 12
                            width: parent.width - 24
                            spacing: 6
                            Rectangle {
                                width: 28; height: 28; radius: 14
                                color: badge.modelData.got ? settings.accent : "transparent"
                                border.width: 2
                                border.color: badge.modelData.got ? settings.accent : settings.inkSoft
                                Text {
                                    anchors.centerIn: parent
                                    visible: badge.modelData.got
                                    font.family: fonts.family
                                    textFormat: Text.PlainText
                                    text: "✓"
                                    font.pixelSize: Math.round(14 * fonts.scale)
                                    font.bold: true
                                    color: settings.onInk
                                }
                            }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: badge.modelData.name
                                font.pixelSize: Math.round(13 * fonts.scale)
                                font.weight: Font.Bold
                                color: settings.ink
                            }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                width: parent.width
                                wrapMode: Text.Wrap
                                text: badge.modelData.blurb
                                font.pixelSize: Math.round(11 * fonts.scale)
                                color: settings.inkSoft
                            }
                        }
                    }
                }
            }

            Label { text: "HOW TO EARN THEM!" }
            Box {
                Repeater {
                    model: root.rules
                    Row {
                        required property var modelData
                        width: parent.width
                        spacing: 12
                        Text {
                            width: 86
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            text: parent.modelData.p
                            font.pixelSize: Math.round(13 * fonts.scale)
                            font.weight: Font.Bold
                            color: parent.modelData.p.indexOf("−") === 0 ? "#e5484d" : settings.ink
                        }
                        Text {
                            width: parent.width - 98
                            wrapMode: Text.Wrap
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            text: parent.modelData.t
                            font.pixelSize: Math.round(13 * fonts.scale)
                            color: settings.inkSoft
                        }
                    }
                }
            }

            Label { text: "LATELY"; visible: root.recentList.length > 0 }
            Box {
                visible: root.recentList.length > 0
                Repeater {
                    model: root.recentList
                    Item {
                        required property var modelData
                        width: parent.width
                        height: Math.max(22, why.implicitHeight)
                        Text {
                            id: why
                            width: parent.width - 70
                            wrapMode: Text.Wrap
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            text: parent.modelData.when + " · " + parent.modelData.why
                            font.pixelSize: Math.round(13 * fonts.scale)
                            color: settings.ink
                        }
                        Text {
                            anchors.right: parent.right
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            text: parent.modelData.points > 0 ? "+" + parent.modelData.points : parent.modelData.points < 0 ? "−" + (-parent.modelData.points) : ""
                            font.pixelSize: Math.round(13 * fonts.scale)
                            font.weight: Font.Bold
                            color: parent.modelData.points < 0 ? "#e5484d" : settings.ink
                        }
                    }
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.Wrap
                font.pixelSize: Math.round(12 * fonts.scale)
                color: settings.inkSoft
                text: points.syncNote !== "" ? points.syncNote
                      : account.signedIn ? "Your points and pets are saved to your account. Turn points off in Settings › To-dos."
                      : "Points and pets are kept on this device until you sign in, then they move to your account. Turn points off in Settings › To-dos."
            }
        }
    }
}
