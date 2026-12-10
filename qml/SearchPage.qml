import QtQuick

// Search everything: songs, albums, artists, playlists, to-dos, flashcards and pods. Blank until you type.
// Songs use the library's own search (library.search filters the song list), so tapping one plays it with the other
// matches queued after it; everything else comes from each part's search().
Item {
    id: root
    property int gutter: 36
    property real bottomMargin: 0
    property alias contentY: flick.contentY
    readonly property alias scrolling: flick.moving
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    readonly property string q: field.text.trim()
    readonly property bool typing: q.length > 0
    signal pick(string kind, string key, string name)          // an album or an artist
    signal openPlaylist(string key, string name)
    signal openTodo(string id)
    signal openDeck(string id)
    signal openPod(string podId, string path)

    function focusField() { field.forceActiveFocus() }
    onVisibleChanged: {
        library.search = visible ? q : ""
        if (visible) focusTimer.start()
    }
    Timer { id: focusTimer; interval: 50; onTriggered: field.forceActiveFocus() }
    Component.onCompleted: if (settings.startSearch) field.text = String(settings.startSearch)      // CI's pictures: --set startSearch=…

    // what matches (recomputed as you type, and when any part changes)
    readonly property var albums: { library.revision; return typing ? library.suggest("album", q, 4) : [] }
    readonly property var artists: { library.revision; return typing ? library.suggest("artist", q, 4) : [] }
    readonly property var lists: { playlists.revision; return typing ? playlists.suggest(q, 4) : [] }
    readonly property var todoHits: {
        todos.revision
        if (!typing) return []
        return todos.open("all", "", q, "", "").concat(todos.done("all", q, "", "")).slice(0, 5)
    }
    readonly property var cardHits: { flashcards.revision; return typing ? flashcards.search(q, 6) : [] }
    readonly property var podHits: { pods.revision; return typing ? pods.search(q, 6) : [] }
    readonly property int songCount: typing ? songList.count : 0
    readonly property bool nothing: typing && songCount === 0 && albums.length === 0 && artists.length === 0
        && lists.length === 0 && todoHits.length === 0 && cardHits.length === 0 && podHits.length === 0

    // the box: fixed at the top, on the page's own background, so nothing scrolls into it
    Rectangle {
        id: head
        z: 2
        width: parent.width
        height: box.height + 16
        color: settings.ground
        Rectangle {
            id: box
            x: root.gutter
            y: 4
            width: Math.min(parent.width - 2 * root.gutter, 760)
            height: 48
            radius: settings.round ? height / 2 : 0
            color: settings.boxFill
            border.width: 1
            border.color: field.activeFocus ? settings.accent : settings.boxLine
            Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 18; color: root.pri }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: field.text.length === 0
                anchors { left: parent.left; leftMargin: 46; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                elide: Text.ElideRight
                text: "Songs, artists, to-dos, flashcards, pods…"
                font.pixelSize: Math.round(15 * fonts.scale); color: root.muted
            }
            TextInput {
                id: field
                font.family: fonts.family
                anchors { left: parent.left; leftMargin: 46; right: clearBtn.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                font.pixelSize: Math.round(15 * fonts.scale)
                color: root.pri
                clip: true
                selectByMouse: true
                inputMethodHints: Qt.ImhNoPredictiveText
                onTextChanged: library.search = text.trim()
                Keys.onEscapePressed: text = ""
                Accessible.role: Accessible.EditableText
                Accessible.name: "Search"
            }
            IconButton {
                id: clearBtn
                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                visible: field.text.length > 0
                width: visible ? 40 : 0
                name: "close"; box: 40; iconSize: 16
                Accessible.name: "Clear the search"
                onClicked: { field.text = ""; field.forceActiveFocus() }
            }
        }
    }

    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: parent.bottom }
        contentWidth: width
        contentHeight: col.implicitHeight + root.bottomMargin + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // typing and scrolling: put the keyboard away so the results show
        onMovementStarted: if (settings.mobile) field.focus = false

        Column {
            id: col
            x: root.gutter
            y: 8
            width: Math.min(flick.width - 2 * root.gutter, 760)
            spacing: 6

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.nothing
                width: parent.width; wrapMode: Text.Wrap
                topPadding: 24
                text: "Nothing matches “" + root.q + "”."
                font.pixelSize: Math.round(14 * fonts.scale); color: root.muted
            }

            // ---- songs (the library's own list, searched)
            SectionLabel { visible: root.songCount > 0; text: "SONGS" }
            ListView {
                id: songList
                visible: root.typing && count > 0
                width: parent.width
                height: root.typing ? Math.min(count, 8) * 56 : 0
                interactive: false
                clip: true
                model: library
                delegate: Rectangle {
                    id: srow
                    required property int index
                    required property string path
                    required property string title
                    required property string artist
                    required property string duration
                    readonly property bool current: player.path === path
                    width: ListView.view.width
                    height: 56
                    radius: settings.round ? 12 : 0
                    color: current ? settings.hiSel : (sma.containsMouse ? settings.hiHover : "transparent")
                    Column {
                        anchors { left: parent.left; leftMargin: 12; right: sdur.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text { font.family: fonts.family; textFormat: Text.PlainText; width: parent.width; text: srow.title; elide: Text.ElideRight; font.pixelSize: Math.round(14 * fonts.scale); font.weight: Font.Medium; color: root.pri }
                        Text { font.family: fonts.family; textFormat: Text.PlainText; width: parent.width; text: srow.artist; elide: Text.ElideRight; font.pixelSize: Math.round(12 * fonts.scale); color: root.muted }
                    }
                    Text { font.family: fonts.family; textFormat: Text.PlainText; id: sdur; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } text: srow.duration; font.pixelSize: Math.round(13 * fonts.scale); color: root.muted }
                    MouseArea { id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: player.playRow(srow.index) }
                    Accessible.role: Accessible.Button
                    Accessible.name: title + ", " + artist
                    Accessible.onPressAction: player.playRow(index)
                }
            }

            // ---- everything else: one kind of row, with a small label saying what it is
            Repeater {
                model: [
                    { key: "artists", label: "ARTISTS" }, { key: "albums", label: "ALBUMS" }, { key: "lists", label: "PLAYLISTS" },
                    { key: "todoHits", label: "TO-DOS" }, { key: "cardHits", label: "FLASHCARDS" }, { key: "podHits", label: "PODS" }
                ]
                Column {
                    id: section
                    required property var modelData
                    readonly property var rows: root[modelData.key]
                    visible: rows.length > 0
                    width: col.width
                    spacing: 0
                    SectionLabel { text: section.modelData.label }
                    Repeater {
                        model: section.rows
                        Rectangle {
                            id: hrow
                            required property var modelData
                            readonly property string line1: section.modelData.key === "todoHits" ? (modelData.title || "") : (modelData.name || "")
                            readonly property string line2: section.modelData.key === "todoHits" ? (modelData.done ? "Done" : (modelData.dueLabel || "To-do"))
                                : section.modelData.key === "cardHits" ? (modelData.kind === "deck" ? "Deck · " + modelData.sub : "Card in " + modelData.sub)
                                : section.modelData.key === "podHits" ? (modelData.kind === "pod" ? "Pod · " + modelData.sub : modelData.kind === "topic" ? "Topic in " + modelData.sub : "Document in " + modelData.sub)
                                : (modelData.sub || "")
                            width: col.width
                            height: 56
                            radius: settings.round ? 12 : 0
                            color: hma.containsMouse ? settings.hiHover : "transparent"
                            Column {
                                anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                                spacing: 2
                                Text { font.family: fonts.family; textFormat: Text.PlainText; width: parent.width; text: hrow.line1; elide: Text.ElideRight; font.pixelSize: Math.round(14 * fonts.scale); font.weight: Font.Medium; color: root.pri }
                                Text { font.family: fonts.family; textFormat: Text.PlainText; visible: text !== ""; width: parent.width; text: hrow.line2; elide: Text.ElideRight; font.pixelSize: Math.round(12 * fonts.scale); color: root.muted }
                            }
                            function go() {
                                const k = section.modelData.key, m = hrow.modelData
                                if (k === "artists") root.pick("artist", m.key, m.name)
                                else if (k === "albums") root.pick("album", m.key, m.name)
                                else if (k === "lists") root.openPlaylist(m.key, m.name)
                                else if (k === "todoHits") root.openTodo(m.id)
                                else if (k === "cardHits") root.openDeck(m.deckId)
                                else if (k === "podHits") root.openPod(m.podId, m.kind === "doc" ? m.path : "")
                            }
                            MouseArea { id: hma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: hrow.go() }
                            Accessible.role: Accessible.Button
                            Accessible.name: line1 + ", " + line2
                            Accessible.onPressAction: go()
                        }
                    }
                }
            }
        }
    }
}
