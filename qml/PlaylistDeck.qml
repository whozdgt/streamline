import QtQuick
import QtQuick.Effects

// The Library's Playlists, under the CD rack: the player's display (which playlist is in it, out of how
// many), a row of the playlists' CDs and the + New playlist button. Swipe the row sideways to browse; swipe the CD in
// the middle up, or tap it, and it flies up into the player (inserted). Tap the name under it to open the playlist.
Item {
    id: root
    property var discs: []                  // [{ key, name, sub, colour }]
    property int playing: 0                 // the disc in the player
    property int browse: 0                  // the CD in the middle of the row
    signal inserted(int i)
    signal openRequested(int i)
    signal addRequested()
    property bool compact: false            // not much room: the display on one line
    property bool wide: false               // a computer or a tablet: more of the CDs show either side of the middle one
    property bool tight: false              // the smallest window: everything a little closer together
    property bool rolls: wide                // the mouse wheel goes along the CDs (not when the page itself scrolls)
    property real disc: 72                  // how big the CD in the middle is
    readonly property real k: disc / 72
    readonly property int reach: wide ? Math.max(2, Math.min(5, Math.floor((width / 2 - disc / 2) / (70 * k)))) : 2
    readonly property bool mouse: wide && !settings.mobile
    function go(step) { browse = Math.max(0, Math.min(count - 1, browse + step)) }
    readonly property int count: discs.length
    implicitHeight: col.implicitHeight
    // how tall it is with the display on three lines, worked out without asking how it's showing now: that depends on this
    readonly property real fullHeight: tall.implicitHeight + 20 + row.height + addButton.height + 2 * col.spacing
                                       + (count > 0 ? names.implicitHeight + col.spacing : 0)
    readonly property bool midnight: settings.round
    readonly property var bezierSoft: [0.2, 0.85, 0.25, 1, 1, 1]
    function two(n) { return (n < 10 ? "0" : "") + n }
    property bool flying: false
    function insert() {
        if (count === 0 || flying) return
        const it = cds.itemAt(browse)
        if (it) it.fly()
    }
    onCountChanged: browse = Math.max(0, Math.min(browse, count - 1))

    Column {
        id: col
        width: parent.width
        spacing: root.tight ? 4 : 8

        Rectangle {      // the display: dark with green digits on Midnight; on Classic it blends into the page
            id: display
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.midnight ? (root.compact ? line : tall).implicitWidth + 24 : root.wide ? Math.min(parent.width, 360) : parent.width
            height: root.compact ? line.implicitHeight + 10 : tall.implicitHeight + 20
            radius: root.midnight ? 8 : 0
            color: root.midnight ? "#0f0e15" : "transparent"
            border.width: 1
            border.color: root.midnight ? "#22222b" : settings.boxLine
            readonly property color digits: root.midnight ? settings.accent : Qt.darker(settings.accent, 1.2)
            Row {
                id: line
                anchors.centerIn: parent
                visible: root.compact
                spacing: 7
                Text { anchors.verticalCenter: parent.verticalCenter; font.family: fonts.family; textFormat: Text.PlainText; text: "PLAYLIST"; font.pixelSize: 9; font.weight: Font.DemiBold; font.letterSpacing: 1.5; color: display.digits }
                Text { anchors.verticalCenter: parent.verticalCenter; font.family: fonts.family; textFormat: Text.PlainText; text: root.two(root.count ? root.playing + 1 : 0); font.pixelSize: 16; font.weight: Font.ExtraBold; font.letterSpacing: 1; color: display.digits }
                Text { anchors.verticalCenter: parent.verticalCenter; font.family: fonts.family; textFormat: Text.PlainText; text: "OF " + root.two(root.count); font.pixelSize: 9; font.weight: Font.DemiBold; font.letterSpacing: 1; color: settings.inkSoft }
            }
            Column {
                id: tall
                anchors.centerIn: parent
                visible: !root.compact
                spacing: 2
                Text { anchors.horizontalCenter: parent.horizontalCenter; font.family: fonts.family; textFormat: Text.PlainText; text: "PLAYLIST"; font.pixelSize: 9; font.weight: Font.DemiBold; font.letterSpacing: 1.5; color: display.digits }
                Text { anchors.horizontalCenter: parent.horizontalCenter; font.family: fonts.family; textFormat: Text.PlainText; text: root.two(root.count ? root.playing + 1 : 0); font.pixelSize: 26; font.weight: Font.ExtraBold; font.letterSpacing: 1; color: display.digits }
                Text { anchors.horizontalCenter: parent.horizontalCenter; font.family: fonts.family; textFormat: Text.PlainText; text: "OF " + root.two(root.count); font.pixelSize: 9; font.weight: Font.DemiBold; font.letterSpacing: 1; color: settings.inkSoft }
            }
            Accessible.role: Accessible.StaticText
            Accessible.name: root.count ? "Playlist " + (root.playing + 1) + " of " + root.count + " in the player" : "No playlists yet"
        }

        Item {      // the row of CDs
            id: row
            width: parent.width
            height: 84 * root.k
            Repeater {
                id: cds
                model: root.discs
                Item {
                    id: cd
                    required property int index
                    required property var modelData
                    readonly property int o: index - root.browse
                    readonly property int a: Math.abs(o)
                    readonly property bool mid: o === 0
                    x: row.width / 2 - root.disc / 2 + o * 70 * root.k
                    y: 8 + (mid ? -2 : 6)
                    width: root.disc; height: root.disc
                    scale: mid ? 1 : 0.62
                    opacity: a > root.reach ? 0 : mid ? 1 : a === root.reach ? 0.3 : 0.55
                    z: 10 - a
                    visible: a <= root.reach + 1
                    Behavior on x { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierSoft } }
                    Behavior on y { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierSoft } }
                    Behavior on scale { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: root.bezierSoft } }
                    Behavior on opacity { NumberAnimation { duration: 350 } }
                    Item {      // flies up into the player, then a copy settles back into the row
                        id: fx
                        width: root.disc; height: root.disc
                        Rectangle {      // a soft shadow under the CD in the middle
                            x: 2; y: 8; width: root.disc - 4; height: width; radius: width / 2
                            opacity: cd.mid ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 300 } }
                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop { position: 0; color: "#00000000" }
                                GradientStop { position: 1; color: "#00000000" }
                            }
                            color: "transparent"
                            layer.enabled: true
                            layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 24; autoPaddingEnabled: true }
                            Rectangle { anchors.fill: parent; radius: width / 2; color: "#73000000" }
                        }
                        CdDisc {
                            anchors.fill: parent
                            colour: cd.modelData.colour
                            dim: false
                        }
                    }
                    // it flies straight up into the player; once it's in, a copy settles back into the row
                    function fly() { flyA.start() }
                    SequentialAnimation {
                        id: flyA
                        ScriptAction { script: root.flying = true }
                        ParallelAnimation {
                            NumberAnimation { target: fx; property: "y"; to: -130; duration: 500; easing.type: Easing.InCubic }
                            NumberAnimation { target: fx; property: "scale"; to: 0.4; duration: 500; easing.type: Easing.InCubic }
                            NumberAnimation { target: fx; property: "opacity"; to: 0; duration: 500; easing.type: Easing.InQuad }
                        }
                        ScriptAction { script: root.inserted(cd.index) }
                        ParallelAnimation {
                            NumberAnimation { target: fx; property: "y"; from: 16; to: 0; duration: 450; easing.type: Easing.OutBack }
                            NumberAnimation { target: fx; property: "scale"; from: 0.6; to: 1; duration: 450; easing.type: Easing.OutBack }
                            NumberAnimation { target: fx; property: "opacity"; from: 0; to: 1; duration: 300 }
                        }
                        ScriptAction { script: root.flying = false }
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: cd.modelData.name + (mid ? ", put it in the player" : "")
                    Accessible.onPressAction: mid ? root.insert() : root.browse = index
                }
            }
            Icon {      // a nudge above the CD in the middle: swipe it up
                x: row.width / 2 - 8
                y: -8 + nudge.v
                name: "up"
                size: 16
                color: settings.accent
                opacity: root.flying || root.count === 0 ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 300 } }
                QtObject {
                    id: nudge
                    property real t: 0
                    readonly property real v: 2 - 5 * (0.5 - 0.5 * Math.cos(2 * Math.PI * t))
                    NumberAnimation on t { from: 0; to: 1; duration: 1600; loops: Animation.Infinite; running: root.visible && root.count > 0 }
                }
            }
            Text {
                anchors.centerIn: parent
                visible: root.count === 0
                font.family: fonts.family
                textFormat: Text.PlainText
                text: "No playlists yet"
                font.pixelSize: Math.round(14 * fonts.scale)
                color: settings.inkSoft
            }
            MouseArea {      // swipe sideways to browse, up to put the middle CD in; a tap picks one
                anchors.fill: parent
                anchors.topMargin: -10
                preventStealing: true
                cursorShape: root.wide ? Qt.PointingHandCursor : Qt.ArrowCursor
                property real x0: 0
                property real y0: 0
                onPressed: (m) => { x0 = m.x; y0 = m.y }
                onReleased: (m) => {
                    const dx = m.x - x0, dy = m.y - y0
                    if (dy < -28 && Math.abs(dy) > Math.abs(dx)) { root.insert(); return }
                    if (Math.abs(dx) >= 24) {
                        const steps = Math.min(3, Math.max(1, Math.round(Math.abs(dx) / 60)))
                        root.go(dx < 0 ? steps : -steps)
                        return
                    }
                    const o = Math.round((m.x - row.width / 2) / (70 * root.k))
                    if (Math.abs(o) > root.reach) return
                    if (o === 0) root.insert()
                    else root.go(o)
                }
            }
        }

        Column {
            id: names                   // the CD in the middle: its name (tap to open it) and whether it is the one in the player
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 40
            visible: root.count > 0
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: fonts.family
                textFormat: Text.PlainText
                text: root.count ? root.discs[Math.min(root.browse, root.count - 1)].name : ""
                elide: Text.ElideRight
                font.pixelSize: Math.round(16 * fonts.scale)
                font.weight: root.midnight ? Font.ExtraBold : Font.DemiBold
                color: settings.ink
                Accessible.role: Accessible.Button
                Accessible.name: "Open " + text
                Accessible.onPressAction: root.openRequested(root.browse)
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openRequested(root.browse) }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: fonts.family
                textFormat: Text.PlainText
                readonly property bool inPlayer: root.browse === root.playing
                text: inPlayer ? "In the player · " + (root.mouse ? "click" : "tap") + " the name to open it"
                    : (root.count ? root.discs[Math.min(root.browse, root.count - 1)].sub + (root.mouse ? " · click it to play" : " · swipe up to play") : "")
                font.pixelSize: Math.round(11 * fonts.scale)
                fontSizeMode: Text.HorizontalFit      // large text on a narrow phone: smaller rather than off the edge
                minimumPixelSize: 9
                color: inPlayer ? (root.midnight ? settings.accent : Qt.darker(settings.accent, 1.2)) : settings.inkSoft
            }
        }

        Rectangle {      // + New playlist
            id: addButton
            anchors.horizontalCenter: parent.horizontalCenter
            width: 220
            height: root.tight ? 36 : 44
            radius: root.midnight ? height / 2 : 0
            color: settings.accent
            Text {
                anchors.centerIn: parent
                font.family: fonts.family
                textFormat: Text.PlainText
                text: "+ New playlist"
                font.pixelSize: Math.round(14 * fonts.scale)
                font.weight: Font.Bold
                color: settings.onInk
            }
            Accessible.role: Accessible.Button
            Accessible.name: "New playlist"
            Accessible.onPressAction: root.addRequested()
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.addRequested() }
        }
    }

    // a computer: the mouse wheel and the arrow keys go along the row, Enter puts the CD in the middle in the player
    property real rolled: 0
    Timer { id: rollRest; interval: 90 }
    WheelHandler {
        enabled: root.rolls
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (e) => {
            if (rollRest.running) return
            root.rolled += e.angleDelta.y
            if (Math.abs(root.rolled) < 90) return
            root.go(root.rolled < 0 ? 1 : -1)
            root.rolled = 0
            rollRest.restart()
        }
    }
    Keys.onLeftPressed: go(-1)
    Keys.onRightPressed: go(1)
    Keys.onUpPressed: insert()
    Keys.onReturnPressed: insert()
    Keys.onEnterPressed: insert()
    Keys.onShortcutOverride: (e) => { if (e.key === Qt.Key_Left || e.key === Qt.Key_Right) e.accepted = true }
}
