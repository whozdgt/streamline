import QtQuick

Rectangle {
    id: root
    property string view
    property bool streamOpen: false
    property bool drawer: false          // phone: slides over the page, so it needs a solid background
    signal select(string v)
    signal profileClicked()
    signal sourceSelected(string id)       // "" = all sources, "local", or a server id
    signal addServerRequested()
    signal updateClicked()
    readonly property color pri: settings.ink
    readonly property bool hasServers: servers.count > 0

    color: settings.round ? Qt.rgba(0.11, 0.11, 0.12, 0.85) : drawer ? settings.ground : Qt.rgba(1, 1, 1, 0.28)
    radius: settings.round ? 22 : 0            // Midnight: a rounded panel standing a little off the edges
    border.width: settings.round ? 1 : 0
    border.color: Qt.rgba(1, 1, 1, 0.08)
    Rectangle { visible: !settings.round; anchors.right: parent.right; width: 1; height: parent.height; color: Qt.rgba(1, 1, 1, 0.55) }

    Flickable {
        id: flick
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: chip.top; leftMargin: 16; rightMargin: 16; topMargin: 26 }
        contentWidth: width
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            width: flick.width
            Item {
                width: parent.width
                height: 60
                Row {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Avatar { width: 34; height: 34; source: account.signedIn ? account.avatarUrl : "" }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            width: 140; elide: Text.ElideRight
                            text: account.signedIn ? (account.displayName || account.username) : "Guest"
                            font.pixelSize: Math.round(14 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
                        }
                        Text {
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            width: 140; elide: Text.ElideRight
                            text: account.signedIn ? "@" + account.username : "Not signed in"
                            font.pixelSize: Math.round(10 * fonts.scale); color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
                        }
                    }
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.profileClicked() }
            }
            NavItem {
                width: parent.width; text: "Home"
                active: root.view === "home" || root.view === "friends" || root.view === "user" || root.view === "friendpl"
                onClicked: root.select("home")
                Rectangle {      // follow requests waiting for you
                    visible: social.requestCount > 0
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: Math.max(18, cnt.implicitWidth + 10); height: 18
                    color: settings.accent
                    Text { font.family: fonts.family; textFormat: Text.PlainText; id: cnt; anchors.centerIn: parent; text: social.requestCount; font.pixelSize: Math.round(11 * fonts.scale); color: settings.onInk }
                }
            }
            NavItem { width: parent.width; sub: true; text: "Songs"; active: root.view === "songs"; onClicked: root.select("songs") }
            NavItem { width: parent.width; sub: true; text: "Albums"; active: root.view === "albums"; onClicked: root.select("albums") }
            NavItem { width: parent.width; sub: true; text: "Artists"; active: root.view === "artists"; onClicked: root.select("artists") }
            NavItem { width: parent.width; sub: true; text: "Playlists"; active: root.view === "playlists"; onClicked: root.select("playlists") }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                text: "STUDY"
                font.pixelSize: Math.round(11 * fonts.scale)
                font.letterSpacing: 1
                color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
                leftPadding: 12
                topPadding: 22
                bottomPadding: 6
            }
            NavItem {
                width: parent.width; text: "Flashcards"
                active: root.view === "flashcards"
                onClicked: root.select("flashcards")
                Rectangle {      // cards waiting to be studied today
                    readonly property int todo: { flashcards.revision; return flashcards.todoTotal() }
                    visible: todo > 0
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: Math.max(18, todoText.implicitWidth + 10); height: 18
                    radius: settings.round ? 9 : 0
                    color: settings.accent
                    Text { font.family: fonts.family; textFormat: Text.PlainText; id: todoText; anchors.centerIn: parent; text: parent.todo; font.pixelSize: Math.round(11 * fonts.scale); color: settings.onInk }
                }
            }
            NavItem { width: parent.width; text: "Pods"; active: root.view === "pods"; onClicked: root.select("pods") }
            NavItem { width: parent.width; text: "Notes"; active: root.view === "notes"; onClicked: root.select("notes") }
            NavItem {
                width: parent.width; text: "To-dos"
                active: root.view === "todos"
                onClicked: root.select("todos")
                Rectangle {      // to-dos due today or overdue
                    readonly property int due: { todos.revision; return todos.attention() }
                    visible: due > 0
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    width: Math.max(18, dueText.implicitWidth + 10); height: 18
                    radius: settings.round ? 9 : 0
                    color: settings.accent
                    Text { font.family: fonts.family; textFormat: Text.PlainText; id: dueText; anchors.centerIn: parent; text: parent.due; font.pixelSize: Math.round(11 * fonts.scale); color: settings.onInk }
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                text: "SOURCES"
                font.pixelSize: Math.round(11 * fonts.scale)
                font.letterSpacing: 1
                color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
                leftPadding: 12
                topPadding: 22
                bottomPadding: 6
            }
            NavItem {
                visible: root.hasServers
                width: parent.width; text: "All sources"
                active: library.source === ""
                onClicked: root.sourceSelected("")
            }
            NavItem {
                width: parent.width; text: Qt.platform.os === "ios" ? "This iPad" : settings.mobile ? "This phone" : "This computer"
                active: library.source === "local" || (!root.hasServers && library.source === "")
                onClicked: root.sourceSelected("local")
            }
            Repeater {
                model: { servers.revision; return servers.list() }
                NavItem {
                    id: srvItem
                    required property var modelData
                    width: col.width
                    text: modelData.name
                    dim: !modelData.enabled
                    active: library.source === modelData.id
                    onClicked: root.sourceSelected(modelData.id)
                    Rectangle {      // sign-in / sync state: green = ready, amber = loading, red = a problem
                        width: 8; height: 8
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        color: srvItem.modelData.state === "ok" ? settings.accent
                             : srvItem.modelData.state === "syncing" ? "#d97706"
                             : srvItem.modelData.state === "error" ? "#b91c1c"
                             : Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                    }
                }
            }
            NavItem { width: parent.width; text: "Add a server…"; onClicked: root.addServerRequested() }
            NavItem { width: parent.width; text: "Streaming services"; chevron: true; open: root.streamOpen; onClicked: root.streamOpen = !root.streamOpen }
            Column {
                width: parent.width
                visible: root.streamOpen
                NavItem { width: parent.width; sub: true; dim: true; text: "Spotify (soon)" }
                NavItem { width: parent.width; sub: true; dim: true; text: "YouTube Music (soon)" }
            }
        }
    }

    // Shows only when a newer release is out.
    Item {
        id: chip
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: updater.available ? 56 : 0
        visible: updater.available
        Rectangle {
            anchors { fill: parent; leftMargin: 16; rightMargin: 16; topMargin: 8; bottomMargin: 8 }
            color: settings.accent
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                anchors { left: parent.left; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                text: "Update available · v" + updater.latest
                elide: Text.ElideRight
                font.pixelSize: Math.round(13 * fonts.scale)
                color: settings.onInk
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.updateClicked() }
        }
    }
}
