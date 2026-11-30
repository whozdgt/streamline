import QtQuick

// The first time Streamline opens: a welcome, then four optional parts in one card (the tutorial, an account,
// the free on-device AI and the look), and Start. Nothing has to be chosen, and everything can be changed later.
Rectangle {
    id: root
    signal done()
    signal signInRequested(bool creating)
    property real topInset: 0                // the phone's status bar and gesture bar, which this screen reaches under
    property real bottomInset: 0
    property real t: 10                      // seconds since it appeared, for the intro (10 = settled)
    property string open: ""                 // the part that's unfolded: "account", "ai", "look" or none
    property bool settled: false             // after the first tap, parts open without waiting for the intro
    property bool slidersOpen: false
    property alias tutorialOpen: tutorial.visible
    color: settings.ground
    clip: true

    readonly property bool narrow: width < 640
    readonly property var list: { ai.revision; return ai.models() }
    property bool wantMeaning: true
    property bool wantWriter: !settings.mobile          // the big one: ticked on a computer, a choice on a phone
    readonly property real total: (wantMeaning ? list[0].size : 0) + (wantWriter ? list[1].size : 0)
    // the same ready-made accents as Settings › Look › Theme colours
    readonly property var accents: [["#16a34a", "Green"], ["#2563eb", "Blue"], ["#ea580c", "Orange"], ["#db2777", "Pink"], ["#7c3aed", "Purple"]]
    readonly property string accentHex: settings.accent.toString()
    readonly property string accentName: {
        for (const a of accents) if (a[0] === accentHex) return a[1]
        return accentHex
    }

    function rise(d) { const p = Math.max(0, Math.min(1, (t - d) / 0.7)); return 1 - Math.pow(1 - p, 4) }
    function play() { if (settings.screenshot !== true) intro.restart() }
    function toggle(k) { settled = true; open = open === k ? "" : k }
    // the phone's Back button: out of the tutorial first. False = nothing to close here.
    function goBack() { if (tutorialOpen) { tutorialOpen = false; return true } return false }
    onVisibleChanged: if (visible) play()
    Component.onCompleted: {
        if (settings.startPanel === "tutorial") tutorialOpen = true
        else if (["account", "ai", "look", "sliders"].indexOf(settings.startPanel) >= 0) {
            open = settings.startPanel === "sliders" ? "look" : settings.startPanel
            slidersOpen = settings.startPanel === "sliders"
        }
        if (visible) play()
    }

    NumberAnimation { id: intro; target: root; property: "t"; from: 0; to: 2.2; duration: 2200 }

    MouseArea { anchors.fill: parent }      // nothing behind it takes clicks
    IntroGlow { t: root.t }

    // One heading in the card: its name, a short summary on the right, and + / − (or › for the tutorial).
    component Head: Item {
        id: head
        property string label
        property string summary
        property bool chevron: false
        property bool isOpen: false
        property real p: 1                   // how far its intro has got
        signal tapped()
        width: parent ? parent.width : 0
        height: Math.max(54, name.implicitHeight + 24)
        opacity: p
        transform: Translate { y: 18 * (1 - head.p) }
        Accessible.role: Accessible.Button
        Accessible.name: label + ", " + summary
        Accessible.onPressAction: tapped()
        Text {
            id: name
            font.family: fonts.family
            textFormat: Text.PlainText
            x: 16
            width: Math.max(0, sum.x - 26)
            anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.Wrap          // a long name on a phone goes onto a second line rather than being cut off
            lineHeight: 1.15
            text: head.label
            font.pixelSize: Math.round(14 * fonts.scale)
            font.weight: Font.Black
            font.letterSpacing: 1
            color: settings.ink
        }
        Text {
            id: sum
            font.family: fonts.family
            textFormat: Text.PlainText
            anchors { right: mark.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, head.width * 0.45)
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignRight
            text: head.summary
            font.pixelSize: Math.round(11 * fonts.scale)
            color: settings.inkSoft
        }
        Item {
            id: mark
            width: 16; height: 16
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            Icon { visible: head.chevron; name: "chevron"; size: 16; color: settings.inkSoft; anchors.centerIn: parent }
            Text {
                visible: !head.chevron
                anchors.centerIn: parent
                font.family: fonts.family
                textFormat: Text.PlainText
                text: head.isOpen ? "−" : "+"
                font.pixelSize: Math.round(16 * fonts.scale)
                color: settings.inkSoft
            }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: head.tapped() }
    }

    // What a part shows when unfolded: it grows open and fades in.
    component Fold: Item {
        id: fold
        property bool isOpen: false
        property bool animate: true
        default property alias content: inner.data
        width: parent ? parent.width : 0
        height: isOpen ? inner.implicitHeight + 16 : 0
        clip: true
        visible: height > 0
        Behavior on height { enabled: fold.animate; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        Column {
            id: inner
            x: 16
            width: parent.width - 32
            spacing: 10
            opacity: fold.isOpen ? 1 : 0
            Behavior on opacity { enabled: fold.animate; NumberAnimation { duration: 260 } }
        }
    }

    component Line: Rectangle { x: 16; width: parent ? parent.width - 32 : 0; height: 1; color: settings.boxLine }

    component Note: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        width: parent ? parent.width : 0
        wrapMode: Text.Wrap
        lineHeight: 1.2
        font.pixelSize: Math.round(12 * fonts.scale)
        color: settings.inkSoft
    }

    Flickable {
        id: flick
        anchors.fill: parent
        visible: !root.tutorialOpen
        contentHeight: bottomPart.y + bottomPart.height + 24 + root.bottomInset
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: topPart
            width: Math.min(root.width - 48, 560)
            x: (root.width - width) / 2
            // a phone: from the top, with Start at the bottom; a computer: the whole thing in the middle
            y: root.narrow ? root.topInset + 28
                           : Math.max(root.topInset + 32, (root.height - implicitHeight - bottomPart.height - 28) / 2)
            spacing: 18

            Item {      // the app's mark; tap it to see the intro again
                width: 44; height: 44
                opacity: root.rise(0.35)
                transform: Translate { y: 18 * (1 - root.rise(0.35)) }
                Accessible.role: Accessible.Button
                Accessible.name: "Play the intro again"
                Accessible.onPressAction: root.play()
                Repeater {
                    model: [[3, 3, 7, 7], [14, 3, 7, 5], [3, 14, 7, 7], [14, 12, 7, 9]]
                    Rectangle {
                        required property var modelData
                        x: 4 + modelData[0] * 1.5; y: 4 + modelData[1] * 1.5
                        width: modelData[2] * 1.5; height: modelData[3] * 1.5
                        radius: settings.round ? 2.25 : 0
                        color: "transparent"
                        border.width: 3
                        border.color: settings.ink
                    }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.play() }
            }

            Column {
                width: parent.width
                spacing: 8
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "Welcome to Streamline!"
                    font.pixelSize: Math.round((root.narrow ? 28 : 34) * fonts.scale)
                    font.weight: Font.Black
                    font.letterSpacing: settings.round ? -0.5 : 0
                    color: settings.ink
                    opacity: root.rise(0.5)
                    transform: Translate { y: 18 * (1 - root.rise(0.5)) }
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.2
                    text: "A music, flashcard, to-do and organisational application!!. Everything listed below is completely optional."
                    font.pixelSize: Math.round(13 * fonts.scale)
                    color: settings.inkSoft
                    opacity: root.rise(0.64)
                    transform: Translate { y: 18 * (1 - root.rise(0.64)) }
                }
            }

            Rectangle {      // one card holding the four parts
                width: parent.width
                height: card.implicitHeight
                radius: settings.round ? 18 : 0
                color: settings.boxFill
                border.width: settings.round ? 0 : 1
                border.color: settings.boxLine
                clip: true
                opacity: root.rise(0.72)

                Column {
                    id: card
                    width: parent.width

                    Head {
                        label: "Tutorial"
                        summary: settings.tutorialSeen === true ? "Seen" : "Optional"
                        chevron: true
                        p: root.rise(0.82)
                        onTapped: root.tutorialOpen = true
                    }
                    Line {}

                    Head {
                        label: "Account creation/sign in"
                        summary: account.signedIn ? "Signed in" : "Optional"
                        isOpen: root.open === "account"
                        p: root.rise(0.92)
                        onTapped: root.toggle("account")
                    }
                    Fold {
                        isOpen: root.open === "account"
                        animate: root.settled
                        Note {
                            text: account.signedIn ? "Signed in as " + (account.displayName || account.username) + ". Your playlists, to-dos and top artists will stay in step on all your devices."
                                                   : "Keeps your playlists, to-dos and top artists on all your devices, and lets you follow friends."
                        }
                        Row {
                            visible: !account.signedIn
                            width: parent.width
                            spacing: 10
                            Btn { large: true; primary: false; width: (parent.width - 10) / 2; label: "Sign in"; onClicked: root.signInRequested(false) }
                            Btn { large: true; primary: false; width: (parent.width - 10) / 2; label: "Create account"; onClicked: root.signInRequested(true) }
                        }
                    }
                    Line {}

                    Head {
                        label: "AI"
                        summary: root.total > 0 ? ai.sizeLabel(root.total) : "Optional"
                        isOpen: root.open === "ai"
                        p: root.rise(1.02)
                        onTapped: root.toggle("ai")
                    }
                    Fold {
                        isOpen: root.open === "ai"
                        animate: root.settled
                        Note { text: "Free models that sort your Pods by topic. They run on this " + (settings.mobile ? "phone" : "computer") + ": nothing is uploaded." }
                        AiModelRow {
                            width: parent.width
                            info: root.list[0]
                            selectable: true
                            selected: root.wantMeaning
                            onToggled: root.wantMeaning = !root.wantMeaning
                        }
                        AiModelRow {
                            width: parent.width
                            info: root.list[1]
                            selectable: true
                            selected: root.wantWriter
                            onToggled: root.wantWriter = !root.wantWriter
                        }
                        Note {
                            font.pixelSize: Math.round(11 * fonts.scale)
                            text: root.total > 0 ? "Downloads " + ai.sizeLabel(root.total) + " in the background." + (settings.mobile ? " Best on Wi-Fi." : "")
                                                 : "Nothing to download. Pods sort by key words."
                        }
                    }
                    Line {}

                    Head {
                        label: "Design + colours"
                        summary: (settings.theme === "classic" ? "Classic" : "Midnight") + " · " + root.accentName
                        isOpen: root.open === "look"
                        p: root.rise(1.12)
                        onTapped: root.toggle("look")
                    }
                    Fold {
                        isOpen: root.open === "look"
                        animate: root.settled
                        Row {      // the two themes
                            width: parent.width
                            spacing: 10
                            Repeater {
                                model: [{ k: "midnight", t: "Midnight" }, { k: "classic", t: "Classic" }]
                                Rectangle {
                                    id: themeCard
                                    required property var modelData
                                    readonly property bool on: settings.theme === modelData.k
                                    readonly property bool dark: modelData.k === "midnight"
                                    width: (parent.width - 10) / 2
                                    height: 64
                                    radius: dark ? 14 : 0
                                    color: dark ? "#000000" : "#f0eef4"
                                    border.width: on ? 3 : 1
                                    border.color: on ? (settings.round ? settings.accent : settings.ink) : "#3a3a3e"
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: modelData.t
                                    Accessible.checked: on
                                    Accessible.onPressAction: settings.theme = modelData.k
                                    Text {
                                        x: 12; y: 10
                                        font.family: fonts.family
                                        textFormat: Text.PlainText
                                        text: themeCard.modelData.t
                                        font.pixelSize: Math.round(13 * fonts.scale)
                                        font.weight: Font.Black
                                        color: themeCard.dark ? settings.accent : "#111111"
                                    }
                                    Rectangle {
                                        x: 12; y: parent.height - 16
                                        width: 60; height: 6
                                        radius: themeCard.dark ? 3 : 0
                                        color: settings.accent
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: settings.theme = themeCard.modelData.k }
                                }
                            }
                        }
                        SectionLabel { text: "ACCENT"; topPadding: 4 }
                        Row {
                            spacing: Math.max(0, (parent.width - 5 * (settings.mobile ? 48 : 40)) / 4)
                            Repeater {
                                model: root.accents
                                Swatch {
                                    required property var modelData
                                    swatch: modelData[0]
                                    name: modelData[1]
                                    selected: root.accentHex === modelData[0]
                                    onPicked: settings.accent = Qt.color(modelData[0])
                                }
                            }
                        }
                        Row {
                            spacing: 16
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                text: "Hex"
                                font.pixelSize: Math.round(14 * fonts.scale)
                                color: settings.inkSoft
                            }
                            HexField { width: 130; hex: root.accentHex; onPicked: (h) => settings.accent = Qt.color(h) }
                        }
                        Item {      // Colour sliders: folded away
                            width: parent.width
                            height: Math.max(52, sliderText.implicitHeight + 16)
                            Accessible.role: Accessible.Button
                            Accessible.name: "Colour sliders"
                            Accessible.onPressAction: root.slidersOpen = !root.slidersOpen
                            Column {
                                id: sliderText
                                width: parent.width - 30
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text { font.family: fonts.family; textFormat: Text.PlainText; text: "Colour sliders"; font.pixelSize: Math.round(14 * fonts.scale); font.weight: Font.DemiBold; color: settings.ink }
                                Note { font.pixelSize: Math.round(11 * fonts.scale); text: "Custom pick any colour you feel like." }
                            }
                            Icon {
                                name: "chevron"; size: 16; color: settings.ink
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                rotation: root.slidersOpen ? 90 : 0
                                Behavior on rotation { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.slidersOpen = !root.slidersOpen }
                        }
                        ColorEditor {
                            visible: root.slidersOpen
                            width: parent.width
                            title: "Accent"
                            value: settings.accent
                            onEdited: (c) => settings.accent = c
                        }
                    }
                }
            }
        }

        Column {
            id: bottomPart
            width: topPart.width
            x: topPart.x
            y: root.narrow ? Math.max(topPart.y + topPart.height + 24, flick.height - root.bottomInset - 24 - height)
                           : topPart.y + topPart.height + 28
            spacing: 10
            opacity: root.rise(1.34)
            transform: Translate { y: 18 * (1 - root.rise(1.34)) }

            Btn {
                width: parent.width
                large: true
                label: root.total > 0 ? "Download and start" : "Start"
                onClicked: {
                    if (root.wantMeaning) ai.download("meaning")
                    if (root.wantWriter) ai.download("writer")
                    ai.offered = true
                    root.done()
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                text: "Again, everything is changeable post download :)"
                font.pixelSize: Math.round(11 * fonts.scale)
                color: settings.inkSoft
            }
        }
    }

    TutorialPage {
        id: tutorial
        anchors.fill: parent
        visible: false
        topInset: root.topInset
        bottomInset: root.bottomInset
        onBack: visible = false
    }
}
