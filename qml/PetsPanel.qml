import QtQuick
import QtQuick.Shapes

// Your study pets: crates to open (with points, or free from a new level), what's inside them, the collection with
// the ones still to find as faint shapes, and the moment a crate opens.
Rectangle {
    id: root
    signal back()
    property real topInset: 0
    property real bottomInset: 0
    property var reveal: null                 // what the last crate gave (Points::openCrate), while it's shown
    property string picked: points.activePet  // the pet described under the collection
    property string note: ""
    color: settings.ground
    clip: true

    readonly property var petList: { points.total; points.activePet; points.found; return visible ? points.pets() : [] }
    readonly property var oddsList: { points.found; return visible ? points.odds() : [] }
    readonly property var pickedInfo: { points.total; points.activePet; return picked !== "" ? points.pet(picked) : ({}) }

    function tint(c, a) { const k = Qt.lighter(c, 1.0); return Qt.rgba(k.r, k.g, k.b, a) }
    function open(free) {
        if (shake.running) return
        note = ""
        shake.free = free
        shake.start()
    }
    // CI pictures: open a free crate as soon as the page shows (STREAMLINE_CRATE picks what's inside)
    Timer {
        running: root.visible && settings.startCrate === true && root.reveal === null
        interval: 50
        onTriggered: { const r = points.openCrate(true); if (r.ok) root.reveal = r }
    }
    onVisibleChanged: if (!visible) { reveal = null; note = "" }
    Timer {         // CI pictures: the collection
        running: root.visible && settings.startPetsScroll === true
        interval: 300
        onTriggered: flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, grid.mapToItem(col, 0, 0).y + col.y - 60))
    }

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
    component Words: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        font.pixelSize: Math.round(13 * fonts.scale)
        color: settings.ink
        wrapMode: Text.Wrap
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.y + col.implicitHeight + 32 + root.bottomInset
        boundsBehavior: Flickable.StopAtBounds
        visible: root.reveal === null

        Column {
            id: col
            width: Math.min(root.width - 40, 620)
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

            Column {
                width: parent.width
                spacing: 8
                Words { text: "Your pets"; font.pixelSize: Math.round(34 * fonts.scale); font.weight: Font.Black }
                Item {
                    width: parent.width; height: 18
                    Words { text: points.found + " of " + points.petCount + " found"; font.weight: Font.Bold }
                    Words {
                        anchors.right: parent.right
                        text: Math.round(100 * points.found / points.petCount) + "%"
                        color: settings.inkSoft
                    }
                }
                Rectangle {
                    width: parent.width; height: 8
                    radius: settings.round ? 4 : 0
                    color: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.13)
                    Rectangle {
                        width: parent.width * points.found / points.petCount
                        height: parent.height; radius: parent.radius
                        color: settings.accent
                    }
                }
            }

            // ---- crates ----
            Box {
                Item {
                    width: parent.width; height: 44
                    Column {
                        spacing: 2
                        Words { text: points.total.toLocaleString(Qt.locale(), "f", 0); font.pixelSize: Math.round(24 * fonts.scale); font.weight: Font.Black }
                        Words { text: "points to spend"; font.pixelSize: Math.round(12 * fonts.scale); color: settings.inkSoft }
                    }
                    Column {
                        anchors.right: parent.right
                        spacing: 2
                        Words { anchors.right: parent.right; text: "Level " + points.level; font.weight: Font.Bold; font.pixelSize: Math.round(15 * fonts.scale) }
                        Words { anchors.right: parent.right; text: points.streak + (points.streak === 1 ? " day streak" : " day streak"); font.pixelSize: Math.round(12 * fonts.scale); color: settings.inkSoft }
                    }
                }
                Item {
                    width: parent.width; height: 170
                    Shape {         // a soft glow behind the crate, fading to nothing before the edge of its box so it never shows a hard line
                        anchors.centerIn: parent
                        width: 170; height: 170
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: -1
                            fillGradient: RadialGradient {
                                centerX: 85; centerY: 85; centerRadius: 84; focalX: 85; focalY: 85
                                GradientStop { position: 0; color: Qt.rgba(settings.accent.r, settings.accent.g, settings.accent.b, 0.30) }
                                GradientStop { position: 1; color: Qt.rgba(settings.accent.r, settings.accent.g, settings.accent.b, 0) }
                            }
                            PathRectangle { x: 0; y: 0; width: 170; height: 170 }
                        }
                    }
                    Image {
                        id: crateImg
                        anchors.centerIn: parent
                        width: 150; height: 150
                        source: "qrc:/pets/crate.png"
                        sourceSize: Qt.size(512, 512)
                        smooth: true; mipmap: true
                        transformOrigin: Item.Bottom
                        Accessible.role: Accessible.Graphic
                        Accessible.name: "A study crate"
                    }
                    SequentialAnimation {      // a wobble, then it opens
                        id: shake
                        property bool free: false
                        loops: 1
                        RotationAnimation { target: crateImg; to: -8; duration: 90 }
                        RotationAnimation { target: crateImg; to: 8; duration: 120 }
                        RotationAnimation { target: crateImg; to: -6; duration: 110 }
                        RotationAnimation { target: crateImg; to: 6; duration: 110 }
                        RotationAnimation { target: crateImg; to: 0; duration: 90 }
                        NumberAnimation { target: crateImg; property: "scale"; to: 1.12; duration: 140 }
                        ScriptAction {
                            script: {
                                crateImg.scale = 1
                                const r = points.openCrate(shake.free)
                                if (r.ok) root.reveal = r
                                else root.note = r.why
                            }
                        }
                    }
                }
                Btn {
                    width: parent.width
                    large: true
                    enabled: points.total >= points.crateCost
                    label: points.total >= points.crateCost ? "Open a crate · " + points.crateCost
                                                            : "Open a crate · " + (points.crateCost - points.total) + " more points"
                    onClicked: root.open(false)
                }
                Btn {
                    visible: points.freeCrates > 0
                    width: parent.width
                    large: true
                    primary: false
                    label: "Open free crate · " + points.freeCrates + " waiting"
                    onClicked: root.open(true)
                }
                Words {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: root.note !== "" ? "#e5484d" : settings.inkSoft
                    text: root.note !== "" ? root.note : "Every new level gives you a free crate! Spending points never lowers your level, but it will lower your point count (obviously)"
                }
            }

            Label { text: "WHAT'S INSIDE · CHANCE PER CRATE" }
            Box {
                Repeater {
                    model: root.oddsList
                    Item {          // the rarity and how many of its pets you've found; on the right, its chance
                        id: oddsRow
                        required property var modelData
                        width: parent.width
                        height: oddsCol.implicitHeight
                        Accessible.role: Accessible.StaticText
                        Accessible.name: modelData.name + ": " + modelData.percent + " of crates. You've found " + modelData.found + " of its " + modelData.of + " pets"
                        Rectangle { y: 5; width: 10; height: 10; radius: 5; color: oddsRow.modelData.color }
                        Column {
                            id: oddsCol
                            x: 20
                            width: parent.width - 100
                            spacing: 1
                            Words { text: oddsRow.modelData.name; font.weight: Font.Bold; color: oddsRow.modelData.color; wrapMode: Text.NoWrap }
                            Words {
                                text: oddsRow.modelData.found === oddsRow.modelData.of ? "All " + oddsRow.modelData.of + " found"
                                      : oddsRow.modelData.found + " of " + oddsRow.modelData.of + " found"
                                font.pixelSize: Math.round(11.5 * fonts.scale)
                                color: settings.inkSoft
                                wrapMode: Text.NoWrap
                            }
                        }
                        Words { anchors.right: parent.right; text: oddsRow.modelData.percent; font.weight: Font.Bold; wrapMode: Text.NoWrap }
                    }
                }
            }

            Label { text: "COLLECTION · TAP ONE TO MAKE IT YOUR PET!" }
            Grid {
                id: grid
                width: parent.width
                columns: width < 520 ? 4 : 6
                spacing: 8
                Repeater {
                    model: root.petList
                    Rectangle {
                        id: cell
                        required property var modelData
                        width: (grid.width - (grid.columns - 1) * 8) / grid.columns
                        height: cellCol.implicitHeight + 16
                        radius: settings.round ? 14 : 0
                        color: settings.boxFill
                        border.width: modelData.active ? 2 : (settings.round ? 0 : 1)
                        border.color: modelData.active ? settings.accent : settings.boxLine
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.got ? modelData.name + ", " + modelData.tierName + ", level " + modelData.level + (modelData.active ? ", your pet!" : "")
                                                       : modelData.tierName + " pet, not found yet"
                        Column {
                            id: cellCol
                            y: 8
                            width: parent.width
                            spacing: 3
                            PetImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                size: Math.min(64, cell.width - 16)
                                pet: cell.modelData.id
                                hidden: !cell.modelData.got
                            }
                            Words {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                wrapMode: Text.NoWrap
                                font.pixelSize: Math.round(11.5 * fonts.scale)
                                font.weight: Font.Bold
                                color: cell.modelData.got ? settings.ink : settings.inkSoft
                                text: cell.modelData.got ? cell.modelData.name : "???"
                            }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 4
                                Rectangle { width: 6; height: 6; radius: 3; color: cell.modelData.color; anchors.verticalCenter: parent.verticalCenter }
                                Words {
                                    width: Math.min(implicitWidth, cell.width - 16)
                                    elide: Text.ElideRight
                                    wrapMode: Text.NoWrap
                                    font.pixelSize: Math.round(9.5 * fonts.scale)
                                    color: cell.modelData.color
                                    text: cell.modelData.got ? "Lv " + cell.modelData.level : cell.modelData.tierName
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.picked = cell.modelData.id; if (cell.modelData.got) points.setActive(cell.modelData.id) }
                        }
                    }
                }
            }

            Box {           // the pet you tapped
                visible: root.picked !== ""
                Row {
                    width: parent.width
                    spacing: 12
                    PetImage {
                        size: 72
                        pet: root.picked
                        hidden: !root.pickedInfo.got
                    }
                    Column {
                        width: parent.width - 84
                        spacing: 4
                        anchors.verticalCenter: parent.verticalCenter
                        Words { text: root.pickedInfo.got ? root.pickedInfo.name : "Not found yet"; font.pixelSize: Math.round(17 * fonts.scale); font.weight: Font.Black }
                        Words { text: (root.pickedInfo.tierName || "") + (root.pickedInfo.got ? " · level " + root.pickedInfo.level : ""); color: root.pickedInfo.color || settings.inkSoft; font.weight: Font.Bold; font.pixelSize: Math.round(12 * fonts.scale) }
                    }
                }
                Words { visible: !!root.pickedInfo.got; width: parent.width; text: root.pickedInfo.blurb || ""; color: settings.inkSoft }
                Words {
                    width: parent.width
                    font.weight: Font.Bold
                    text: !root.pickedInfo.got ? "Keep opening crates to find it."
                          : "Boosts " + root.pickedInfo.focusLabel + " +" + root.pickedInfo.bonus + "%, and focus minutes too."
                            + (root.pickedInfo.level >= 3 ? " Top level." : " " + root.pickedInfo.toNext + " more for level " + (root.pickedInfo.level + 1) + ".")
                }
                Words {
                    visible: !!root.pickedInfo.got
                    width: parent.width
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: settings.inkSoft
                    text: root.pickedInfo.active ? "This is your pet. It lives on Home and joins you in focus mode." : "Tap it in the collection to make it your pet."
                }
            }

            Words {
                width: parent.width
                font.pixelSize: Math.round(12 * fonts.scale)
                color: settings.inkSoft
                text: points.syncNote !== "" ? points.syncNote
                      : account.signedIn ? "Saved to your account, so your pets follow you to every device."
                      : "Kept on this device. Sign in and your pets move to your account :)"
            }
        }
    }

    // ---- a crate just opened ----
    Item {
        anchors.fill: parent
        visible: root.reveal !== null
        readonly property var r: root.reveal || ({})
        id: rv

        Shape {         // the rarity's glow
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.topInset + 60
            width: 460; height: 460
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeWidth: -1
                fillGradient: RadialGradient {
                    centerX: 230; centerY: 230; centerRadius: 230; focalX: 230; focalY: 230
                    GradientStop { position: 0; color: root.tint(rv.r.color || "#ffffff", 0.45) }
                    GradientStop { position: 1; color: root.tint(rv.r.color || "#ffffff", 0) }
                }
                PathRectangle { x: 0; y: 0; width: 460; height: 460 }
            }
        }
        Column {
            width: Math.min(root.width - 48, 420)
            x: (root.width - width) / 2
            y: root.topInset + 36
            spacing: 12
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: tierText.implicitWidth + 28; height: 30
                radius: 15
                color: "transparent"
                border.width: 1.5
                border.color: rv.r.color || settings.ink
                Text {
                    id: tierText
                    anchors.centerIn: parent
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    text: (rv.r.tierName || "").toUpperCase()
                    font.pixelSize: Math.round(12 * fonts.scale)
                    font.letterSpacing: 2
                    font.weight: Font.Black
                    color: rv.r.color || settings.ink
                }
            }
            Words {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: settings.inkSoft
                font.weight: Font.Bold
                text: rv.r.isNew ? "New pet!" : rv.r.levelUp ? "You already have " + rv.r.name + ", so it levelled up"
                      : rv.r.refund > 0 ? rv.r.name + " is already top level" : "Another " + rv.r.name + "!"
            }
            PetImage {
                id: big
                anchors.horizontalCenter: parent.horizontalCenter
                size: Math.min(236, root.height * 0.3)
                pet: rv.r.id || ""
                mood: "happy"
                bob: true
                Accessible.name: rv.r.name || ""
                scale: rv.visible ? 1 : 0.3
                Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutBack } }
            }
            Words {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: rv.r.name || ""
                font.pixelSize: Math.round(32 * fonts.scale)
                font.weight: Font.Black
            }
            Words {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                color: settings.inkSoft
                text: rv.r.isNew ? (rv.r.blurb || "")
                      : rv.r.levelUp ? "Level " + (rv.r.level - 1) + " → level " + rv.r.level + "."
                                       + (rv.r.level < 3 ? " " + rv.r.toNext + " more and it reaches level 3." : " That's the top level.")
                      : rv.r.refund > 0 ? "So you get " + rv.r.refund + " points back."
                      : rv.r.toNext + " more for level " + (rv.r.level + 1) + "."
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: boostText.implicitWidth + 24; height: 34
                radius: settings.round ? 10 : 0
                color: settings.boxFill
                Text {
                    id: boostText
                    anchors.centerIn: parent
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    font.pixelSize: Math.round(12.5 * fonts.scale)
                    font.weight: Font.Bold
                    color: rv.r.color || settings.ink
                    text: "Boosts " + (rv.r.focusLabel || "") + " " + (rv.r.levelUp ? "+" + rv.r.bonusBefore + "% → +" + rv.r.bonus + "%" : "+" + rv.r.bonus + "%")
                }
            }
        }
        Column {
            width: Math.min(root.width - 48, 420)
            x: (root.width - width) / 2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.bottomInset + 28
            spacing: 10
            Btn {
                width: parent.width
                large: true
                label: rv.r.id && rv.r.id !== points.activePet ? "Make " + rv.r.name + " your pet" : "Nice!"
                onClicked: { if (rv.r.id !== points.activePet) points.setActive(rv.r.id); root.picked = rv.r.id; root.reveal = null }
            }
            Btn {
                visible: points.freeCrates > 0 || points.total >= points.crateCost
                width: parent.width
                large: true
                primary: false
                label: points.freeCrates > 0 ? "Open another · free" : "Open another · " + points.crateCost
                onClicked: { const free = points.freeCrates > 0; root.reveal = null; root.open(free) }
            }
        }
    }
}
