import QtQuick
import QtQuick.Shapes

// Focus mode: a timer with your study pet beside you. On a phone it pins Streamline to the screen (other apps and the
// notification shade can't open), turns on Do Not Disturb if you've allowed it, and keeps the screen awake. One point
// a minute, plus your pet's boost, and 10 more for finishing 15 minutes or longer. Leaving early keeps the minutes.
Rectangle {
    id: root
    signal back()
    signal toolRequested(string k)            // notes | camera | cards | todos | music: open that part of Streamline, focus keeps running
    property real topInset: 0
    property real bottomInset: 0
    property string stage: "setup"            // setup | running | done
    property bool confirming: false           // "End early?" showing
    property int minutes: 25
    property double startedAt: 0
    property int elapsed: 0                   // seconds so far
    property bool wasPinned: false
    property int earned: 0
    property bool finishedAll: false
    property bool away: false                 // the camera app is open for a photo: not leaving
    property string sessionNote: ""           // the note the camera's photos go into this session
    color: settings.ground
    clip: true

    readonly property bool running: stage === "running"
    readonly property int remaining: Math.max(0, minutes * 60 - elapsed)
    readonly property var info: { points.total; return points.activePet !== "" ? points.pet(points.activePet) : ({}) }
    readonly property bool hasPet: points.activePet !== ""
    readonly property int bonus: { points.total; return points.focusBonus() }
    readonly property int sofar: Math.round(Math.floor(elapsed / 60) * (100 + bonus) / 100)

    function clock(s) {
        const m = Math.floor(s / 60), r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }
    function start() {
        startedAt = Date.now()
        elapsed = 0
        wasPinned = false
        confirming = false
        sessionNote = ""
        stage = "running"
        focusMode.start(settings.focusQuiet !== false)
    }
    function finish(all) {
        if (!running) return
        focusMode.stop()
        finishedAll = all
        const m = all ? minutes : Math.floor(elapsed / 60)
        earned = points.focusDone(m, all)
        elapsed = all ? minutes * 60 : elapsed
        confirming = false
        stage = "done"
    }
    // Back: while it runs, ask before ending; otherwise close. True when it was handled here.
    function goBack() {
        if (running) { confirming = true; return true }
        stage = "setup"
        return false
    }

    Component.onCompleted: {          // CI pictures: the timer part-way through, or the end
        if (settings.focusShot === "running" || settings.focusShot === "pill") { minutes = 25; startedAt = Date.now() - 754000; elapsed = 754; stage = "running" }
        else if (settings.focusShot === "done") { minutes = 25; elapsed = 1500; earned = 38; finishedAll = true; stage = "done" }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.running && settings.focusShot === undefined
        onTriggered: {
            root.elapsed = Math.floor((Date.now() - root.startedAt) / 1000)
            if (focusMode.supported && !root.away) {     // left with Back and Overview: the session ends there
                const p = focusMode.pinned()
                if (p) root.wasPinned = true
                else if (root.wasPinned) { root.finish(false); return }
            }
            if (root.remaining <= 0) root.finish(true)
        }
    }

    MouseArea { anchors.fill: parent }      // nothing behind it takes clicks

    component Words: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        font.pixelSize: Math.round(13 * fonts.scale)
        color: settings.ink
        wrapMode: Text.Wrap
    }
    component RoundButton: Rectangle {
        property string glyph
        signal clicked()
        width: 52; height: 52
        radius: settings.round ? 26 : 0
        color: settings.boxFill
        border.width: settings.round ? 0 : 1
        border.color: settings.boxLine
        Accessible.role: Accessible.Button
        Accessible.onPressAction: clicked()
        Words { anchors.centerIn: parent; text: parent.glyph; font.pixelSize: Math.round(26 * fonts.scale); font.weight: Font.Bold; wrapMode: Text.NoWrap }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked(); onPressAndHold: parent.clicked() }
    }

    // ---- choosing how long ----
    Flickable {
        anchors.fill: parent
        visible: root.stage === "setup"
        contentHeight: setup.y + setup.implicitHeight + 32 + root.bottomInset
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: setup
            width: Math.min(root.width - 48, 460)
            x: (root.width - width) / 2
            y: root.topInset + 20
            spacing: 16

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
                    Words { text: "Back"; font.pixelSize: Math.round(14 * fonts.scale); anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.back() }
            }
            Words { text: "Focus"; font.pixelSize: Math.round(34 * fonts.scale); font.weight: Font.Black }
            Words {
                width: parent.width
                color: settings.inkSoft
                text: focusMode.supported
                      ? "Your phone stays on Streamline with " + (root.hasPet ? root.info.name : "a timer") + " until the time's up. Other apps won't open and notifications stay quiet."
                      : "A timer with " + (root.hasPet ? root.info.name : "you") + " beside you. On your phone, focus mode also keeps other apps and notifications away."
            }
            PetImage {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.hasPet
                size: 150
                pet: points.activePet
                bob: true
                Accessible.name: root.info.name || ""
            }
            Row {           // how long
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 22
                RoundButton { glyph: "−"; Accessible.name: "5 minutes less"; anchors.verticalCenter: parent.verticalCenter; onClicked: root.minutes = Math.max(5, root.minutes - 5) }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Words { anchors.horizontalCenter: parent.horizontalCenter; text: root.minutes; font.pixelSize: Math.round(56 * fonts.scale); font.weight: Font.Black; wrapMode: Text.NoWrap }
                    Words { anchors.horizontalCenter: parent.horizontalCenter; text: "minutes"; color: settings.inkSoft; wrapMode: Text.NoWrap }
                }
                RoundButton { glyph: "+"; Accessible.name: "5 minutes more"; anchors.verticalCenter: parent.verticalCenter; onClicked: root.minutes = Math.min(180, root.minutes + 5) }
            }
            Words {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.weight: Font.Bold
                text: "Earns about " + (Math.round(root.minutes * (100 + root.bonus) / 100) + (root.minutes >= 15 ? 10 : 0)) + " points"
                      + (root.bonus > 0 ? " (" + root.info.name + " adds " + root.bonus + "%)" : "")
            }
            Rectangle {     // Do Not Disturb
                visible: focusMode.supported
                width: parent.width
                height: quietCol.implicitHeight + 28
                radius: settings.round ? 16 : 0
                color: settings.boxFill
                border.width: settings.round ? 0 : 1
                border.color: settings.boxLine
                Column {
                    id: quietCol
                    x: 16; y: 14
                    width: parent.width - 32
                    spacing: 10
                    ToggleRow {
                        width: parent.width
                        label: "Silence notifications"
                        checked: settings.focusQuiet !== false
                        onToggled: settings.focusQuiet = !(settings.focusQuiet !== false)
                    }
                    Words {
                        width: parent.width
                        font.pixelSize: Math.round(12 * fonts.scale)
                        color: settings.inkSoft
                        text: focusMode.quietAllowed ? "Do Not Disturb turns on for the session, and back off after. Your own exceptions (like starred contacts) still come through."
                                                     : "Streamline needs your permission to turn on Do Not Disturb."
                    }
                    Btn { visible: !focusMode.quietAllowed && settings.focusQuiet !== false; label: "Allow Do Not Disturb"; onClicked: focusMode.askQuiet() }
                }
            }
            Btn { width: parent.width; large: true; label: "Start focusing"; onClicked: root.start() }
            Words {
                visible: focusMode.supported
                width: parent.width
                font.pixelSize: Math.round(12 * fonts.scale)
                color: settings.inkSoft
                text: "Android will ask to pin Streamline. To leave early, hold Back and Overview together (you keep the minutes so far). Emergency calls always work."
            }
        }
    }

    // ---- the timer ----
    component Tool: Item {
        property string icon
        property string label
        signal clicked()
        width: 72; height: 72
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: clicked()
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 48; height: 48
            radius: settings.round ? 24 : 0
            color: tma.containsMouse ? settings.boxHover : settings.boxFill
            border.width: settings.round ? 0 : 1
            border.color: settings.boxLine
            Icon { anchors.centerIn: parent; name: parent.parent.icon; size: 22; color: settings.ink }
        }
        Words {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            text: parent.label
            wrapMode: Text.NoWrap
            font.pixelSize: Math.round(11 * fonts.scale)
            color: settings.inkSoft
        }
        MouseArea { id: tma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    Item {
        anchors.fill: parent
        visible: root.stage !== "setup"

        Column {
            width: Math.min(root.width - 48, 420)
            x: (root.width - width) / 2
            y: root.topInset + Math.max(16, Math.min(60, (root.height - root.topInset - root.bottomInset - 760) / 2))
            spacing: 12

            Item {          // the ring, with the pet inside
                id: ring
                anchors.horizontalCenter: parent.horizontalCenter
                readonly property int d: root.height < 760 ? 190 : 230
                width: d; height: d
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: 10
                        strokeColor: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.13)
                        fillColor: "transparent"
                        PathAngleArc { centerX: ring.d / 2; centerY: ring.d / 2; radiusX: ring.d / 2 - 8; radiusY: ring.d / 2 - 8; startAngle: 0; sweepAngle: 360 }
                    }
                    ShapePath {
                        strokeWidth: 10
                        strokeColor: settings.accent
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: ring.d / 2; centerY: ring.d / 2; radiusX: ring.d / 2 - 8; radiusY: ring.d / 2 - 8; startAngle: -90
                            sweepAngle: 360 * Math.min(1, root.elapsed / Math.max(1, root.minutes * 60))
                        }
                    }
                }
                PetImage {
                    anchors.centerIn: parent
                    visible: root.hasPet
                    size: ring.d * 0.64
                    pet: points.activePet
                    mood: root.stage === "done" ? "happy" : "normal"
                    bob: true
                    Accessible.name: root.info.name || ""
                }
                LogoMark { anchors.centerIn: parent; visible: !root.hasPet; size: ring.d * 0.42 }
            }
            Words {
                anchors.horizontalCenter: parent.horizontalCenter
                wrapMode: Text.NoWrap
                text: root.stage === "done" ? (root.earned > 0 ? "+" + root.earned + " points" : "Done") : root.clock(root.remaining)
                font.pixelSize: Math.round(52 * fonts.scale)
                font.weight: Font.Black
                Accessible.role: Accessible.StaticText
                Accessible.name: root.stage === "done" ? text : Math.ceil(root.remaining / 60) + " minutes left"
            }
            Words {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: settings.inkSoft
                text: root.stage === "done"
                      ? (root.finishedAll ? "You focused for " + root.minutes + " minutes" + (root.hasPet ? " with " + root.info.name : "") + ". Lovely work."
                                          : "You focused for " + Math.floor(root.elapsed / 60) + " minutes before leaving.")
                      : (root.hasPet ? root.info.name + " is focusing with you" + (root.bonus > 0 ? " · +" + root.bonus + "%" : "") : "Focusing")
                        + " · " + root.sofar + " points so far"
            }

            Row {           // what you can use without leaving focus
                visible: root.running && !root.confirming
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                Tool { icon: "doc"; label: "Notes"; onClicked: root.toolRequested("notes") }
                Tool { visible: focusMode.supported; icon: "camera"; label: "Camera"; onClicked: root.toolRequested("camera") }
                Tool { icon: "cards"; label: "Cards"; onClicked: root.toolRequested("cards") }
                Tool { icon: "checklist"; label: "To-dos"; onClicked: root.toolRequested("todos") }
            }

            Rectangle {     // music
                visible: root.running && !root.confirming
                width: parent.width
                height: 60
                radius: settings.round ? 16 : 0
                color: settings.boxFill
                border.width: settings.round ? 0 : 1
                border.color: settings.boxLine
                Column {
                    anchors { left: parent.left; leftMargin: 16; right: musicBtns.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Words { width: parent.width; wrapMode: Text.NoWrap; elide: Text.ElideRight; font.weight: Font.Bold; text: player.hasTrack ? player.title : "No music playing" }
                    Words {
                        width: parent.width; wrapMode: Text.NoWrap; elide: Text.ElideRight
                        font.pixelSize: Math.round(11.5 * fonts.scale); color: settings.inkSoft
                        text: player.hasTrack ? player.artist : "Pick something to focus to"
                    }
                }
                Row {
                    id: musicBtns
                    anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 2
                    Repeater {
                        model: player.hasTrack ? [{ i: "prev", t: "Previous song" }, { i: player.playing ? "pause" : "play", t: player.playing ? "Pause" : "Play" }, { i: "next", t: "Next song" }]
                                               : [{ i: "song", t: "Choose music" }]
                        Item {
                            required property var modelData
                            width: 44; height: 44
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData.t
                            Icon { anchors.centerIn: parent; name: parent.modelData.i; size: 22; color: settings.ink }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const i = parent.modelData.i
                                    if (i === "prev") player.prev()
                                    else if (i === "next") player.next()
                                    else if (i === "song") root.toolRequested("music")
                                    else player.toggle()
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {            // End early, emergency call / Done
            width: Math.min(root.width - 48, 420)
            x: (root.width - width) / 2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.bottomInset + 24
            spacing: 10

            Rectangle {     // "End early?"
                visible: root.confirming
                width: parent.width
                height: confirmCol.implicitHeight + 28
                radius: settings.round ? 16 : 0
                color: settings.boxFill
                border.width: settings.round ? 0 : 1
                border.color: settings.boxLine
                Column {
                    id: confirmCol
                    x: 16; y: 14
                    width: parent.width - 32
                    spacing: 10
                    Words { width: parent.width; font.weight: Font.Bold; text: "End now? You keep " + root.sofar + " points, but miss the bonus for finishing." }
                    Row {
                        spacing: 8
                        Btn { label: "Keep going"; onClicked: root.confirming = false }
                        Btn { primary: false; label: "End now"; onClicked: root.finish(false) }
                    }
                }
            }
            Row {
                visible: root.running && !root.confirming
                width: parent.width
                spacing: 10
                Btn {
                    width: focusMode.supported ? (parent.width - 10) / 2 : parent.width
                    large: true
                    primary: false
                    label: "End early"
                    onClicked: root.confirming = true
                }
                Btn {
                    visible: focusMode.supported
                    width: (parent.width - 10) / 2
                    large: true
                    primary: false
                    label: "Emergency call"
                    onClicked: { root.finish(false); focusMode.emergency() }
                }
            }
            Btn {
                visible: root.stage === "done"
                width: parent.width
                large: true
                label: "Done"
                onClicked: { root.stage = "setup"; root.back() }
            }
        }
    }
}
