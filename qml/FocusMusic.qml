import QtQuick

// Music without leaving focus: what's playing and its buttons, then a picker (Songs, Albums, Artists, Playlists),
// a search box and the list. Songs play from the library's own list, as on the Search page, so Next and Previous
// carry on through whatever you picked from.
Rectangle {
    id: root
    property string mode: "song"           // song | album | artist | playlist
    property string openKind: ""           // inside one album, artist or playlist: its kind and name
    property string openName: ""
    readonly property string query: field.text.trim()
    property bool touched: false           // this has changed the library's list (so ending focus puts it back)
    readonly property bool showingSongs: mode === "song" || openKind !== ""
    readonly property var modes: [
        { k: "song", t: "Songs", icon: "song" },
        { k: "album", t: "Albums", icon: "album" },
        { k: "artist", t: "Artists", icon: "artist" },
        { k: "playlist", t: "Playlists", icon: "playlist" }
    ]
    radius: settings.round ? 16 : 0
    color: settings.boxFill
    border.width: settings.round ? 0 : 1
    border.color: settings.boxLine
    clip: true

    function modeName(k) { for (const m of modes) if (m.k === k) return m.t; return "" }
    function choose(k) {
        mode = k
        openKind = ""; openName = ""
        field.text = ""
        library.clearFilter()
        syncSearch()
        list.positionViewAtBeginning()
    }
    function openGroup(kind, key, name) {
        field.text = ""
        if (kind === "playlist") library.setPlaylistFilter(key, name, playlists.paths(key))
        else library.setFilter(kind, key, name)
        openKind = kind; openName = name
        syncSearch()
        list.positionViewAtBeginning()
    }
    function closeGroup() { choose(mode) }
    // the song list follows the box; albums, artists and playlists are narrowed down here instead
    function syncSearch() { touched = true; library.search = showingSongs ? query : "" }
    // when focus ends: the library goes back to how the rest of the app expects it
    function reset() {
        if (!touched) return
        field.text = ""; mode = "song"; openKind = ""; openName = ""
        library.search = ""; library.clearFilter()
        touched = false
    }
    onQueryChanged: syncSearch()
    onVisibleChanged: if (visible) choose(mode)        // back from another page: start again from the top of what you had picked

    readonly property var groupsShown: {
        library.revision; playlists.revision
        if (showingSongs) return []
        const all = mode === "playlist" ? playlists.list() : library.groups(mode)
        const q = query.toLowerCase()
        if (q === "") return all
        return all.filter(function(g) { return (g.name || "").toLowerCase().indexOf(q) >= 0 || (g.sub || "").toLowerCase().indexOf(q) >= 0 })
    }

    component Words: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        font.pixelSize: Math.round(13 * fonts.scale)
        color: settings.ink
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }

    // ---- what's playing ----
    Item {
        id: now
        width: parent.width
        height: 60
        Column {
            anchors { left: parent.left; leftMargin: 16; right: musicBtns.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 2
            Words { width: parent.width; font.weight: Font.Bold; text: player.hasTrack ? player.title : "No music playing" }
            Words {
                width: parent.width
                font.pixelSize: Math.round(11.5 * fonts.scale); color: settings.inkSoft
                text: player.hasTrack ? player.artist : "Pick something below to focus to"
            }
        }
        Row {
            id: musicBtns
            visible: player.hasTrack
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            spacing: 2
            Repeater {
                model: [{ i: "prev", t: "Previous song" }, { i: player.playing ? "pause" : "play", t: player.playing ? "Pause" : "Play" }, { i: "next", t: "Next song" }]
                Item {
                    required property var modelData
                    width: 44; height: 44
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.t
                    Accessible.onPressAction: ma.clicked(null)
                    Icon { anchors.centerIn: parent; name: parent.modelData.i; size: 22; color: settings.ink }
                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const i = parent.modelData.i
                            if (i === "prev") player.prev()
                            else if (i === "next") player.next()
                            else player.toggle()
                        }
                    }
                }
            }
        }
        Rectangle { anchors.bottom: parent.bottom; x: 12; width: parent.width - 24; height: 1; color: settings.boxLine }
    }

    // ---- the picker and the search box ----
    Column {
        id: controls
        anchors { top: now.bottom; topMargin: 10; left: parent.left; right: parent.right; leftMargin: 10; rightMargin: 10 }
        spacing: 8
        DropMenu {
            visible: root.openKind === ""
            width: parent.width
            key: "focus-music"
            label: "Show"
            value: root.modeName(root.mode)
            valueIcon: (root.modes.find(function(m) { return m.k === root.mode }) || {}).icon || ""
            current: root.mode
            options: root.modes
            onPicked: (k) => root.choose(k)
        }
        Rectangle {         // inside an album, artist or playlist: back out of it
            visible: root.openKind !== ""
            width: parent.width
            height: 46
            radius: settings.round ? 12 : 0
            color: backMa.containsMouse ? settings.boxHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: "Back to " + root.modeName(root.mode)
            Accessible.onPressAction: root.closeGroup()
            Row {
                anchors { left: parent.left; leftMargin: 6; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 8
                Icon { name: "back"; size: 20; color: settings.ink; anchors.verticalCenter: parent.verticalCenter }
                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 40
                    text: root.openName
                    font.pixelSize: Math.round(15 * fonts.scale)
                    font.weight: Font.Bold
                }
            }
            MouseArea { id: backMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.closeGroup() }
        }
        Field {
            id: field
            width: parent.width
            placeholder: root.openKind !== "" ? "Search " + root.openName
                       : "Search " + root.modeName(root.mode).toLowerCase()
        }
    }

    // ---- the list ----
    ListView {
        id: list
        anchors { top: controls.bottom; topMargin: 6; left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 6 }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.showingSongs ? library : root.groupsShown
        delegate: root.showingSongs ? songRow : groupRow
    }
    Words {
        anchors { horizontalCenter: list.horizontalCenter; top: list.top; topMargin: 18 }
        width: list.width - 40
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        color: settings.inkSoft
        visible: list.count === 0
        text: root.query !== "" ? "Nothing matches “" + root.query + "”."
            : root.mode === "playlist" && root.openKind === "" ? "No playlists yet."
            : "No music yet. Add a music folder in Settings."
    }

    Component {
        id: songRow
        Rectangle {
            id: sr
            required property int index
            required property string path
            required property string title
            required property string artist
            readonly property bool current: player.path === path
            width: ListView.view.width
            height: 52
            color: srMa.containsMouse ? settings.boxHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: "Play " + title + (artist ? ", " + artist : "")
            Accessible.onPressAction: player.playRow(index)
            Column {
                anchors { left: parent.left; leftMargin: 16; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                spacing: 2
                Words { width: parent.width; text: sr.title; font.weight: Font.Bold; color: sr.current ? settings.accent : settings.ink }
                Words { width: parent.width; visible: text !== ""; text: sr.artist; font.pixelSize: Math.round(11.5 * fonts.scale); color: settings.inkSoft }
            }
            MouseArea { id: srMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: player.playRow(sr.index) }
        }
    }
    Component {
        id: groupRow
        Rectangle {
            id: gr
            required property var modelData
            width: ListView.view.width
            height: 56
            color: grMa.containsMouse ? settings.boxHover : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: "Open " + (modelData.name || "")
            Accessible.onPressAction: root.openGroup(root.mode, modelData.key, modelData.name)
            Rectangle {
                id: art
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40
                radius: root.mode === "artist" ? 20 : (settings.round ? 8 : 0)
                color: settings.chipFill
                clip: true
                Image {
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: gr.modelData.art || ""
                    sourceSize: Qt.size(80, 80)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Icon {
                    anchors.centerIn: parent
                    visible: !gr.modelData.art
                    name: root.mode
                    size: 20
                    color: settings.inkSoft
                }
            }
            Column {
                anchors { left: art.right; leftMargin: 12; right: chev.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                spacing: 2
                Words { width: parent.width; text: gr.modelData.name || ""; font.weight: Font.Bold }
                Words { width: parent.width; visible: text !== ""; text: gr.modelData.sub || ""; font.pixelSize: Math.round(11.5 * fonts.scale); color: settings.inkSoft }
            }
            Icon { id: chev; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; name: "chevron"; size: 18; color: settings.inkSoft }
            MouseArea { id: grMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openGroup(root.mode, gr.modelData.key, gr.modelData.name) }
        }
    }
}
