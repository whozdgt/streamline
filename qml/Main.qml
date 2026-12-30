import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

Window {
    id: win
    width: 1040
    height: 640
    minimumWidth: android ? 0 : 860
    minimumHeight: android ? 0 : 520
    visible: true
    flags: settings.edgeToEdge === true ? Qt.Window | Qt.ExpandedClientAreaHint | Qt.NoTitleBarBackgroundHint : Qt.Window
    title: "Streamline"
    color: opaque || settings.round ? settings.ground : "transparent"     // phones and Windows can't blur what is behind the window

    readonly property bool android: settings.mobile
    readonly property bool opaque: android || Qt.platform.os === "windows" || Qt.platform.os === "osx"      // (no blur behind the window there)
    // Settings > Look > Interface size. A bigger size needs a bigger window (a phone down to 300 wide, a computer down to 800),
    // so when the window is too small for it, the size is held back until the window grows.
    // A phone draws the app under its status bar and gesture bar; the app keeps to the space between them.
    readonly property real availW: Math.max(1, width - safeArea.left - safeArea.right)
    readonly property real availH: Math.max(1, height - safeArea.top - safeArea.bottom)
    readonly property real uiS: Math.max(0.8, Math.min(settings.uiScale / 100, Math.max(1, availW / (android ? 300 : 800))))
    readonly property real lw: availW / uiS            // the width and height the app lays itself out in
    readonly property real lh: availH / uiS
    readonly property bool phone: lw < 720             // one column, menu slides in from the left
    readonly property int gutter: phone ? 16 : 36
    // where the page content starts: below the title (and the Library's wheel), and below the row of buttons (sort,
    // New playlist…) when there is one
    readonly property real contentTop: phone ? 56 + (libHeader ? wheel.height + 2 : 0) + (chips.visible && chips.height > 0 ? chips.height + 12 : 4)
                                             : libHeader ? wheel.y + wheel.height + 10 : 90
    // Playlists, Artists, Albums and Songs are one page (Library on a phone, Music on a computer), with a wheel to turn between them
    readonly property var libSections: ["playlists", "artists", "albums", "songs"]
    readonly property bool libHeader: libSections.indexOf(view) >= 0 && library.filterKind === ""
    // Whether a section is open under the wheel (closed, the wheel fills the page)
    property bool libOpen: settings.startLibOpen === true
    readonly property bool libShowsList: !libHeader || (libOpen && view !== "playlists")
    readonly property bool libShowsRack: libHeader && libOpen && view === "playlists"
    // the playlists as CDs: each with its own colour, in the order of the list
    readonly property var rackColours: ["#ff8fd8", "#4cd07a", "#ffc24a", "#b08cff", "#5fd6c4", "#ff8f86"]
    readonly property var rackDiscs: {
        playlists.revision
        return playlists.list().map(function(p, i) { return { key: p.key, name: p.name, sub: p.sub, colour: rackColours[i % rackColours.length] } })
    }
    function rackIndex(key) {
        for (let i = 0; i < rackDiscs.length; ++i) if (rackDiscs[i].key === key) return i
        return 0
    }
    // a CD in the player: the playlist starts from its first song (the Library itself stays as it was)
    function playDisc(i) {
        const d = rackDiscs[i]
        if (!d) return
        settings.rackKey = d.key
        library.setPlaylistFilter(d.key, d.name, playlists.paths(d.key))
        player.playRow(0)
        library.clearFilter()
    }
    property int rackCount: 0
    onRackDiscsChanged: {
        const n = rackDiscs.length
        if (n === rackCount + 1 && rackCount > 0) {      // a new playlist: its disc drops into the next slot
            wheel.rack.fresh = n - 1
            deck.browse = n - 1
        } else {
            wheel.rack.place(rackIndex(settings.rackKey))
            deck.browse = wheel.rack.sel
        }
        rackCount = n
    }
    // the section the Library tab opens on: the one you were on last (Albums to begin with)
    function libHome() { return libSections.indexOf(settings.libSection) >= 0 ? settings.libSection : "albums" }
    // where music can come from, for the sources menu: everything, this device, and each server that's switched on
    readonly property var sourceList: {
        servers.revision
        return [{ id: "", name: "Everything", icon: "wave" },
                { id: "local", name: Qt.platform.os === "ios" ? "This device" : settings.mobile ? "This phone" : "This computer", icon: settings.mobile ? "phone" : "folder" }]
            .concat(servers.list().filter(function(x) { return x.enabled }).map(function(x) { return { id: x.id, name: x.name, icon: "server" } }))
    }
    function sourceEntry(id) {
        for (let i = 0; i < sourceList.length; ++i) if (sourceList[i].id === id) return sourceList[i]
        return id === "" || id === "local" ? sourceList[0] : { id: id, name: servers.sourceName(id), icon: "server" }
    }
    property bool drawerOpen: false

    Item {      // has the keyboard when nothing else does
        id: noKeys
        anchors.fill: parent
        focus: true
    }

    property bool expanded: false
    property bool settingsOpen: false
    property bool sortOpen: false
    property bool searchOpen: false
    property bool authOpen: false
    property bool tutorialOpen: false          // the tutorial, opened again from Settings › About
    property bool pointsOpen: settings.startPoints === true      // the points page (startPoints: CI pictures)
    property bool petsOpen: settings.startPets === true || settings.startCrate === true    // pets and crates
    property bool focusOpen: settings.startFocus === true        // focus mode
    property bool focusMinimized: settings.focusShot === "pill"    // focus runs on while notes, cards or to-dos are open
    property bool addServerOpen: false
    property bool sourceOpen: false         // the "All sources / This computer / <server>" dropdown
    property real srcX: 0
    property real srcY: 0
    property string menuPath: ""
    property real menuX: 0
    property real menuY: 0
    property string promptPath: ""
    property string currentPlaylist: ""
    onSearchOpenChanged: { if (searchOpen) searchBar.open(); else library.search = "" }
    property string view: "home"           // home | library | songs | albums | artists | playlists | profile | friends | user | friendpl | flashcards | pods | todos
    property string backView: ""
    property string userBack: "home"        // where "back" goes from someone's profile
    property string profileMode: "edit"     // edit | preview (your own profile page)
    property string plBack: "friends"        // where "back" goes from a friend's playlist
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)

    // Album-art glow: only while a song plays and "Adapt to album colours" is on.
    property real glowOn: (player.hasTrack && settings.adaptive) ? 1 : 0
    property color glowA: player.glowA
    property color glowB: player.glowB
    Behavior on glowOn { NumberAnimation { duration: 600 } }
    Behavior on glowA { ColorAnimation { duration: 700 } }
    Behavior on glowB { ColorAnimation { duration: 700 } }

    function groupView(v) {
        const grid = phone && settings.phoneGrid
        if (v === "albums") return grid ? albumGrid : albumFlow
        return grid ? artistGrid : artistFlow
    }
    // The phone's Back button / swipe: close the top-most thing, or go up one level. False = nothing left to close, and
    // the app steps into the background. (Called from C++, BackKey in main.cpp, wherever the keyboard is.)
    function handleBack() {
        if (folderPicker.visible) { folderPicker.visible = false; return true }
        if (docPicker.visible) { docPicker.visible = false; return true }
        if (addServerOpen) { addServerOpen = false; return true }
        if (authOpen) { authOpen = false; return true }
        if (signOutPanel.visible) { signOutPanel.close(); return true }
        if (startScreen.visible) return startScreen.goBack()                 // the welcome screen: out of its tutorial, else nothing
        if (tutorialOpen) { tutorialOpen = false; return true }
        if (focusOpen && !focusMinimized) { if (!focusPage.goBack()) focusOpen = false; return true }        // while it runs: "End early?"
        if (petsOpen) { petsOpen = false; return true }
        if (pointsOpen) { pointsOpen = false; return true }
        if (imagePopup.visible) { imagePopup.visible = false; return true }
        if (prompt.visible) { prompt.visible = false; return true }
        if (menuPath !== "") { menuPath = ""; return true }
        if (sourceOpen || sortOpen) { sourceOpen = false; sortOpen = false; return true }
        if (drawerOpen) { drawerOpen = false; return true }
        if (searchOpen) { searchOpen = false; return true }
        if (settingsOpen) { if (!settingsPanel.goBack()) settingsOpen = false; return true }      // a section or a search first, then Settings itself
        if (expanded) { expanded = false; return true }
        if (view === "user" || view === "friendpl") { back(); return true }
        if (library.filterKind !== "") { navigate(backView || "home"); return true }
        if (libHeader && libOpen) { libOpen = false; return true }
        if (view === "flashcards" && flashcardsPage.goBack()) return true
        if (view === "pods" && podsPage.goBack()) return true
        if (view === "notes" && notesPage.goBack()) return true
        if (view === "todos" && todosPage.goBack()) return true
        if (view !== "home") { navigate("home"); return true }
        return false
    }
    onClosing: (close) => { if (android && handleBack()) close.accepted = false }

    // from = the page "back" returns to; left out, it is the list the item came from (albums, artists…)
    function pick(kind, key, label, from) {
        searchOpen = false
        drawerOpen = false
        library.setFilter(kind, key, label)
        backView = from || (kind + "s")
        view = "songs"
    }
    function navigate(v) {
        if (v === "library" && !phone && libHeader && libOpen) { libOpen = false; return }      // Music in the sidebar, already there: back to the wheel
        if (sectionSwap.running || openIn.running) { sectionSwap.stop(); openIn.stop(); libContent.opacity = 1; libShift.x = 0 }      // a wheel turn cut short
        goTo(v)
    }
    function goTo(v) {
        if (v === "library") v = libHome()          // the Library tab: straight to the section you were on
        library.clearFilter(); searchOpen = false; drawerOpen = false; backView = ""; view = v; barsTucked = false
    }
    // Straight to one section's list, open: Home's "See all", and a source picked in the sidebar.
    function showList(v) {
        navigate(v)
        if (!phone && libHeader) libOpen = true
    }
    // A computer: the arrow keys turn the wheel while it's closed, go along the covers or CDs once it's open, and
    // skip through the song in Songs. (The covers take the keyboard themselves as they show.)
    function libKeys() {
        if (phone || !libHeader || expanded) return
        if (!libOpen) wheel.forceActiveFocus()
        else if (view === "playlists") deck.forceActiveFocus()
        else if (view === "songs") noKeys.forceActiveFocus()
    }
    onLibOpenChanged: {
        Qt.callLater(libKeys)
        if (phone || !libOpen) return
        if (sectionSwap.running) {      // a glyph at the side was clicked: it turned and opened at once, so there's no old list to slide away
            sectionSwap.stop()
            libShift.x = 0
            if (libHeader) goTo(sectionSwap.target)
        }
        libContent.opacity = 0
        openIn.restart()
    }
    SequentialAnimation {      // a computer: the list fades in once the wheel is out of its way
        id: openIn
        PauseAnimation { duration: 170 }
        NumberAnimation { target: libContent; property: "opacity"; to: 1; duration: 260; easing.type: Easing.OutCubic }
    }
    onLibHeaderChanged: Qt.callLater(libKeys)
    onExpandedChanged: Qt.callLater(libKeys)
    // The Library's wheel settled on another section. The list slides out the way the wheel turned and fades,
    // and the new one follows it in (Back still goes Home: one section doesn't stack up behind another).
    function switchSection(v, dir) {
        sortOpen = false
        sourceOpen = false
        sectionSwap.target = v
        sectionSwap.dir = dir
        openIn.stop()
        sectionSwap.restart()
    }
    SequentialAnimation {
        id: sectionSwap
        property string target: ""
        property int dir: 1
        ParallelAnimation {
            NumberAnimation { target: libContent; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InQuad }
            NumberAnimation { target: libShift; property: "x"; to: -20 * sectionSwap.dir; duration: 90; easing.type: Easing.InQuad }
        }
        ScriptAction {
            script: {
                if (win.libHeader) win.goTo(sectionSwap.target)
                libShift.x = 26 * sectionSwap.dir
            }
        }
        ParallelAnimation {
            NumberAnimation { target: libContent; property: "opacity"; to: 1; duration: 170; easing.type: Easing.OutCubic }
            NumberAnimation { target: libShift; property: "x"; to: 0; duration: 230; easing.type: Easing.OutCubic }
        }
    }
    // Phones: scrolling down a page tucks the tabs away, scrolling back up (or reaching the top) brings them back.
    property bool barsTucked: false
    property string studyView: "flashcards"
    onViewChanged: {
        if (view === "flashcards" || view === "pods" || view === "notes") studyView = view
        // for the Library tab (an album, artist or playlist shows as "songs" too: that's not the section it was opened from)
        if (libSections.indexOf(view) >= 0 && library.filterKind === "" && settings.libSection !== view) settings.libSection = view
        Qt.callLater(libKeys)
    }
    property real lastScrollY: 0
    // Only the person's own scrolling counts. A list that moves because the bars changed size, or bounces back at its end,
    // isn't scrolling: counting it made the bars tuck and untuck over and over, and the mini player jump about.
    function noteScroll(y, moving) {
        if (!phone) return
        if (!moving || tuckSettle.running) { lastScrollY = y; return }
        const was = barsTucked
        if (y < 40) barsTucked = false
        else if (y > lastScrollY + 14) barsTucked = true
        else if (y < lastScrollY - 14) barsTucked = false
        else return
        lastScrollY = y
        if (barsTucked !== was) tuckSettle.restart()
    }
    Timer { id: tuckSettle; interval: 450 }      // while the bars change size, the list under them settles
    // Phones: which tab is lit, and what tapping one does
    readonly property string currentTab: (searchOpen || view === "search") ? "search"
        : (view === "home" ? "home" : (view === "flashcards" || view === "pods" || view === "notes") ? "study" : view === "todos" ? "todos" : (view === "friends" || view === "user" || view === "friendpl") ? "friends" : "library")
    function openTab(k) {
        if (k === "search") { navigate("search"); return }
        if (k === "study") { navigate(studyView); return }      // the Study tab remembers Flashcards or Pods
        if (k === "todos") { navigate("todos"); return }
        navigate(k)
    }
    readonly property bool albumHeader: settings.round && view === "songs" && library.filterKind !== ""     // Midnight's album/artist/playlist page
    // (the bars' full height, tucked or not: a list's end that moved as they tucked would scroll it, and tuck them again)
    readonly property real dockSpace: phone && !expanded ? dock.fullHeight + 26 : 0
    function openUser(name) {
        searchOpen = false
        if (view !== "user" && view !== "friendpl") userBack = view
        social.openProfile(name, false)
        view = "user"
    }
    function openFriendPlaylist(pid, name, owner, fromUser) {
        searchOpen = false
        if (!fromUser && view !== "friendpl") userBack = view
        plBack = fromUser ? "user" : "friends"
        social.openPlaylist(pid, name, owner)
        view = "friendpl"
    }
    function back() {
        if (view === "friendpl" && plBack === "user") view = "user"
        else navigate(userBack || "home")
    }
    function openPlaylist(key, name, from) {
        searchOpen = false
        drawerOpen = false
        currentPlaylist = key
        library.setPlaylistFilter(key, name, playlists.paths(key))
        backView = from || "playlists"
        view = "songs"
    }
    function openFindPeople() {
        navigate("friends")
        friendsPage.tab = "find"
        Qt.callLater(friendsPage.focusSearch)
    }

    // The Home and Friends pages show what your friends are playing, so keep that fresh while one of them is open.
    readonly property bool watchSocial: account.signedIn && (view === "home" || view === "friends")
    onWatchSocialChanged: social.watch(watchSocial)
    Component.onCompleted: {
        social.watch(watchSocial)
        rackCount = rackDiscs.length
        wheel.rack.place(rackIndex(settings.rackKey))
        deck.browse = wheel.rack.sel
        // --set startView=albums, startSettings=look, startExpanded=true, startPanel=addServer|auth: open on a given screen
        // (for checking the interface)
        if (settings.startView) navigate(settings.startView)
        if (settings.startSources) sourceOpen = true      // --set startSources=true: the Library's sources menu, open
        if (settings.startSettings) { settingsPanel.show(settings.startSettings); settingsOpen = true }
        if (settings.startExpanded) expanded = true
        if (settings.startPanel === "addServer") addServerOpen = true
        if (settings.startPanel === "auth" || settings.startPanel === "reset") authOpen = true
        if (settings.startPanel === "reset") auth.resetting = true
        if (settings.startAlbum || settings.startPlay || settings.startTucked) startTimer.start()
        if (settings.startPod) {      // --set startPod=<folder>: make (or open) a pod for that folder and show it
            navigate("pods")
            const id = pods.create(settings.startPod)
            if (id !== "") podsPage.openPod(id)
            if (id !== "" && settings.startSpec) specTimer.podId = id      // --set startSpec=<file>: then match it to that spec
            if (id !== "" && settings.startFinder) finderTimer.podId = id      // --set startFinder=<search>: the spec finder
            if (id !== "" && settings.startCatalog) catalogTimer.podId = id      // --set startCatalog=<id>: download that spec from its board
        }
    }
    Timer {      // --set startSpec=<file>: once the pod's first sort is done, match it to that spec instead
        id: specTimer
        property string podId: ""
        interval: 300; repeat: true
        running: podId !== ""
        onTriggered: {
            if (pods.pod(podId).busy) return
            const r = pods.readSpecFile("file://" + settings.startSpec)
            if (!r.error) { pods.setSpec(podId, r.name, r.text); pods.resort(podId, 1); podsPage.openPod(podId) }
            podId = ""
        }
    }
    Timer {      // --set startFinder=<search>: once the pod's first sort is done, open the spec finder at that search
        id: finderTimer
        property string podId: ""
        interval: 300; repeat: true
        running: podId !== ""
        onTriggered: {
            if (pods.pod(podId).busy) return
            podsPage.openFinder(settings.startFinder)
            podId = ""
        }
    }
    Timer {      // --set startCatalog=<id>: once the pod's first sort is done, download that spec from its board and match to it
        id: catalogTimer
        property string podId: ""
        interval: 300; repeat: true
        running: podId !== ""
        onTriggered: {
            if (pods.pod(podId).busy) return
            podsPage.openPod(podId)
            pods.setLayout(podId, "spec")
            podsPage.layout = "spec"
            specs.use(podId, settings.startCatalog)
            podId = ""
        }
    }
    Timer {      // --set startAlbum=<name> / startPlay=true: wait for the scan, then open that album or play the first song
        id: startTimer
        interval: 1800
        onTriggered: {
            if (settings.startAlbum) {
                const list = library.groups("album")
                for (let i = 0; i < list.length; ++i)
                    if (list[i].name === settings.startAlbum) { win.pick("album", list[i].key, list[i].name, "albums"); break }
            }
            if (settings.startPlay) player.playRow(0)
            if (settings.startTucked) barsTucked = true      // --set startTucked=true: the player squeezed into the bottom bar
        }
    }

    HomeLayout { id: homeLayout }

    // Everything you see lives on this surface. Settings › Look › Interface size scales it, so text, buttons and spacing all grow or shrink together.
    Item {
        id: ui
        x: safeArea.left
        y: safeArea.top
        width: win.lw
        height: win.lh
        scale: win.uiS
        transformOrigin: Item.TopLeft

        Rectangle {
            anchors.fill: parent
            color: !settings.solid ? Qt.rgba(1, 1, 1, 0.58) : settings.ground
            border.width: win.opaque || settings.round ? 0 : 1
            border.color: Qt.rgba(1, 1, 1, 0.75)

            // The glow covers the whole window, including the strips under the status bar and gesture bar that the app itself keeps out of.
            Shape {
                id: glow
                x: -safeArea.left / win.uiS
                y: -safeArea.top / win.uiS
                width: win.width / win.uiS
                height: win.height / win.uiS
                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: glow.width * 0.18; centerY: glow.height * 0.12
                        centerRadius: glow.width * 0.55
                        focalX: centerX; focalY: centerY
                        GradientStop { position: 0; color: Qt.rgba(win.glowA.r, win.glowA.g, win.glowA.b, 0.5 * win.glowOn) }
                        GradientStop { position: 1; color: Qt.rgba(win.glowA.r, win.glowA.g, win.glowA.b, 0) }
                    }
                    startX: 0; startY: 0
                    PathLine { x: glow.width; y: 0 }
                    PathLine { x: glow.width; y: glow.height }
                    PathLine { x: 0; y: glow.height }
                    PathLine { x: 0; y: 0 }
                }
                ShapePath {
                    strokeColor: "transparent"
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: glow.width * 0.85; centerY: glow.height * 0.92
                        centerRadius: glow.width * 0.6
                        focalX: centerX; focalY: centerY
                        GradientStop { position: 0; color: Qt.rgba(win.glowB.r, win.glowB.g, win.glowB.b, 0.5 * win.glowOn) }
                        GradientStop { position: 1; color: Qt.rgba(win.glowB.r, win.glowB.g, win.glowB.b, 0) }
                    }
                    startX: 0; startY: 0
                    PathLine { x: glow.width; y: 0 }
                    PathLine { x: glow.width; y: glow.height }
                    PathLine { x: 0; y: glow.height }
                    PathLine { x: 0; y: 0 }
                }
            }
        }

        // ---- Library view ----
        Item {
            anchors.fill: parent
            visible: !win.expanded

            Rectangle {      // dims the page while the menu is out
                z: 33
                anchors.fill: parent
                color: "black"
                opacity: win.phone && win.drawerOpen ? 0.35 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
                MouseArea { anchors.fill: parent; onClicked: win.drawerOpen = false }
            }
            Sidebar {
                id: side
                z: 35
                drawer: false
                width: settings.round ? 224 : 230
                x: settings.round ? 12 : 0
                visible: !win.phone             // phones use the tabs along the bottom
                anchors { top: parent.top; bottom: parent.bottom; topMargin: settings.round ? 12 : 0; bottomMargin: settings.round ? 12 : 0 }
                view: win.view
                onSelect: (v) => win.navigate(v)
                onProfileClicked: { win.drawerOpen = false; if (account.signedIn) win.navigate("profile"); else win.authOpen = true }
                onSourceSelected: (id) => {
                    win.drawerOpen = false
                    library.source = id
                    if (win.view === "profile" || win.view === "playlists" || win.view === "friends" || win.view === "user" || win.view === "friendpl" || win.view === "flashcards" || win.view === "pods" || win.view === "notes" || win.view === "todos") win.showList("songs")
                }
                onAddServerRequested: { win.drawerOpen = false; win.addServerOpen = true }
                onUpdateClicked: { win.drawerOpen = false; settingsPanel.show("about"); win.settingsOpen = true }
            }

            Item {
                anchors { left: win.phone ? parent.left : side.right; leftMargin: !win.phone && settings.round ? 8 : 0; right: parent.right; top: parent.top; bottom: win.phone ? parent.bottom : bar.top; bottomMargin: win.phone ? 0 : 12 }

                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    id: title
                    z: 5
                    readonly property bool topLevel: library.filterKind === "" && win.view !== "user" && win.view !== "friendpl"
                    x: win.gutter
                    y: win.phone ? 10 : 26
                    height: win.phone ? 44 : implicitHeight
                    verticalAlignment: Text.AlignVCenter
                        visible: win.view !== "home" && !win.albumHeader
                        text: win.view === "friends" ? (win.phone ? "Friends" : "‹ Friends")
                            : win.view === "user" ? "‹ " + (social.profile.name || social.profile.username || "Profile")
                            : win.view === "friendpl" ? "‹ " + (social.playlist.name || "Playlist")
                            : library.filterKind !== "" ? "‹ " + library.filterName
                            : win.libHeader ? (win.phone ? "Library" : "Music")
                            : win.view === "flashcards" ? "Flashcards"
                            : win.view === "pods" ? "Pods"
                            : win.view === "notes" ? "Notes"
                            : win.view === "todos" ? "To-dos"
                            : win.view === "search" ? "Search"
                            : "Profile"
                        font.pixelSize: Math.round((win.phone ? (topLevel ? 32 : 24) : (settings.round ? 34 : 28)) * fonts.scale)
                        font.weight: settings.round ? Font.Black : Font.DemiBold
                        font.letterSpacing: settings.round ? -1 : 0
                        color: win.pri
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, win.phone ? parent.width - x - 112 : parent.width - 140)
                        MouseArea {
                            anchors.fill: parent
                            enabled: library.filterKind !== "" || win.view === "user" || win.view === "friendpl" || (win.view === "friends" && !win.phone)
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (win.view === "user" || win.view === "friendpl") win.back()
                                else if (win.view === "friends") win.navigate("home")
                                else win.navigate(win.backView || win.libHome())
                            }
                        }
                    }
                LibraryWheel {      // Songs, Albums, Artists and Playlists as big glyphs on a wheel under the page's title
                    id: wheel
                    z: 5
                    visible: win.libHeader
                    width: parent.width
                    y: win.phone ? title.y + title.height + 2 : 8          // a computer: beside the title once it's open
                    height: implicitHeight
                    wide: !win.phone
                    space: parent.height - y
                    titleRoom: title.y + title.height - y
                    current: win.libHeader ? win.view : ""
                    open: win.libOpen
                    rackRoom: deckArea.room - deck.implicitHeight
                    onToggled: (o) => win.libOpen = o
                    onChosen: (v, dir) => win.switchSection(v, dir)
                    discs: win.rackDiscs
                    onRackSwiped: (i) => { deck.browse = i; wheel.rack.go(i); win.playDisc(i) }
                    onRackRolled: (step) => deck.go(step)
                }
                Grid {      // sort, source, share…: on a phone under the title (and the Library's wheel). On a computer beside the title, or one under the other below it, clear of the wheel
                    id: chips
                    z: 5
                    readonly property bool stacked: !win.phone && win.libHeader
                    columns: stacked ? 1 : 9
                    verticalItemAlignment: Grid.AlignVCenter
                    spacing: stacked ? 0 : 12
                    x: win.phone ? win.gutter : stacked ? title.x - 12 : title.x + title.width + 12
                    y: win.phone ? (win.libHeader ? wheel.y + wheel.height : title.y + title.height) + 12
                     : stacked ? title.y + title.height + 4 : title.y + (title.height - height) / 2
                    opacity: win.libHeader ? libContent.opacity : 1         // changing with the list as the wheel turns
                    visible: win.libShowsList
                    Item {   // sort button, next to the "Songs" heading
                        visible: win.view === "songs" && library.filterKind === ""
                        height: 36
                        width: sortRow.implicitWidth + 24
                        Row {
                            id: sortRow
                            anchors.centerIn: parent
                            spacing: 8
                            Icon { name: "sort"; size: 18; color: win.pri }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors.verticalCenter: parent.verticalCenter
                                text: library.sortMode === "newest" ? "Latest to oldest" : library.sortMode === "oldest" ? "Oldest to latest" : "A–Z"
                                font.pixelSize: Math.round(13 * fonts.scale)
                                color: win.pri
                            }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.sortOpen = !win.sortOpen }
                    }
                    Item {   // phone: covers you flick through, or a grid of them
                        visible: win.phone && library.filterKind === "" && (win.view === "albums" || win.view === "artists")
                        height: 36
                        width: gridText.implicitWidth + 24
                        Text {
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            id: gridText
                            anchors.centerIn: parent
                            text: settings.phoneGrid ? "Show as flow" : "Show as grid"
                            font.pixelSize: Math.round(13 * fonts.scale)
                            color: win.pri
                        }
                        MouseArea { anchors.fill: parent; onClicked: settings.phoneGrid = !settings.phoneGrid }
                    }
                    Row {   // phone: the Study tab holds Flashcards and Pods
                        visible: win.phone && (win.view === "flashcards" || win.view === "pods" || win.view === "notes")
                        spacing: 8
                        Repeater {
                            model: [{ k: "flashcards", t: "Flashcards" }, { k: "pods", t: "Pods" }, { k: "notes", t: "Notes" }]
                            Rectangle {
                                required property var modelData
                                readonly property bool sel: win.view === modelData.k
                                width: stTxt.implicitWidth + 28; height: 34
                                radius: settings.round ? height / 2 : 0
                                color: sel ? win.pri : settings.boxFill
                                border.width: settings.round ? 0 : 1
                                border.color: sel ? win.pri : settings.boxLine
                                Text { font.family: fonts.family; textFormat: Text.PlainText; id: stTxt; anchors.centerIn: parent; text: parent.modelData.t; font.pixelSize: Math.round(13 * fonts.scale); color: parent.sel ? settings.onInk : win.pri }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.navigate(parent.modelData.k) }
                            }
                        }
                    }
                    Row {   // Edit | Preview, on your own profile page
                        visible: win.view === "profile" && account.signedIn
                        Repeater {
                            model: [{ k: "edit", t: "Edit" }, { k: "preview", t: "Preview" }]
                            Rectangle {
                                required property var modelData
                                readonly property bool sel: win.profileMode === modelData.k
                                width: 84; height: 32
                                color: sel ? win.pri : "transparent"
                                border.width: 1
                                border.color: win.pri
                                Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; text: parent.modelData.t; font.pixelSize: Math.round(13 * fonts.scale); color: parent.sel ? settings.onInk : win.pri }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.profileMode = parent.modelData.k }
                            }
                        }
                    }
                    Item {   // lets you list a playlist on your public profile
                        visible: win.view === "songs" && library.filterKind === "playlist" && account.signedIn && win.currentPlaylist !== ""
                        height: 36
                        width: shareRow.implicitWidth + 24
                        Row {
                            id: shareRow
                            anchors.centerIn: parent
                            spacing: 8
                            Icon { name: "cloud"; size: 18; color: win.pri }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors.verticalCenter: parent.verticalCenter
                                text: { playlists.revision; return playlists.isShared(win.currentPlaylist) ? "Shared on your profile" : "Share on your profile" }
                                font.pixelSize: Math.round(13 * fonts.scale)
                                color: win.pri
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: playlists.setShared(win.currentPlaylist, !playlists.isShared(win.currentPlaylist))
                        }
                    }
                    Item {   // which source the list shows; only once you have added a server (phones: the button in the top-right corner)
                        id: srcChip
                        visible: !win.phone && servers.count > 0 && library.filterKind === "" && (win.view === "songs" || win.view === "albums" || win.view === "artists")
                        height: 36
                        width: srcRow.implicitWidth + 24
                        Row {
                            id: srcRow
                            anchors.centerIn: parent
                            spacing: 8
                            Icon { name: "cloud"; size: 18; color: win.pri }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors.verticalCenter: parent.verticalCenter
                                text: { servers.revision; return servers.sourceName(library.source) }
                                width: Math.min(implicitWidth, chips.stacked ? wheel.width / 2 - wheel.arrowX - 44 - chips.x - 46 : 200)      // up to the wheel's arrow
                                elide: Text.ElideRight
                                font.pixelSize: Math.round(13 * fonts.scale)
                                color: win.pri
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const p = srcChip.mapToItem(ui, 0, srcChip.height)
                                win.srcX = p.x
                                win.srcY = p.y
                                win.sortOpen = false
                                win.sourceOpen = !win.sourceOpen
                            }
                        }
                    }
                }

                HomePage {
                    id: homePage
                    visible: win.view === "home"
                    layout: homeLayout
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, moving)
                    gutter: win.gutter
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: settings.round ? 4 : (win.phone ? 56 : 18) }
                    onOpenUser: (username) => win.openUser(username)
                    onOpenArtist: (name) => win.pick("artist", name, name, "home")
                    onOpenAlbum: (key, name) => win.pick("album", key, name, "home")
                    onOpenPlaylist: (key, name) => win.openPlaylist(key, name, "home")
                    onShowView: (v) => win.showList(v)
                    onPetsRequested: win.petsOpen = true
                    onFocusRequested: win.focusOpen = true
                    onOpenTodo: (id) => { win.navigate("todos"); if (id !== "") todosPage.openEditor(id) }
                    onMenuRequested: (path, gx, gy) => { win.menuPath = path; const q = ui.mapFromItem(null, gx, gy); win.menuX = q.x; win.menuY = q.y }
                    onOpenProfile: win.navigate("profile")
                    onSignInRequested: win.authOpen = true
                }
                ProfilePage {
                    id: profilePage
                    visible: win.view === "profile"
                    editing: win.profileMode === "edit"
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, moving)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    onSignInRequested: win.authOpen = true
                    onSignOutRequested: signOutPanel.open = true
                    onImageRequested: (kind) => { imagePopup.kind = kind; imagePopup.visible = true }
                }
                ProfilePreview {
                    visible: win.view === "profile" && win.profileMode === "preview" && account.signedIn
                    dirty: profilePage.dirty
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                }
                FriendsPage {
                    id: friendsPage
                    visible: win.view === "friends"
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop; bottomMargin: win.dockSpace }
                    onSignInRequested: win.authOpen = true
                    onOpenUser: (username) => win.openUser(username)
                    onOpenPlaylist: (pid, name, owner) => win.openFriendPlaylist(pid, name, owner, false)
                }
                PublicProfile {
                    visible: win.view === "user"
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, moving)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    onOpenPlaylist: (pid, name, owner) => win.openFriendPlaylist(pid, name, owner, true)
                }
                FriendPlaylist {
                    visible: win.view === "friendpl"
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop; bottomMargin: win.dockSpace }
                }
                FlashcardsPage {
                    id: flashcardsPage
                    onPointsRequested: win.pointsOpen = true
                    visible: win.view === "flashcards"
                    gutter: win.gutter
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, scrolling)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                }
                NotesPage {
                    id: notesPage
                    visible: win.view === "notes"
                    gutter: win.gutter
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, scrolling)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    onCameraStarted: focusPage.away = true
                    onCameraDone: {
                        focusPage.away = false
                        if (focusPage.running) { focusPage.wasPinned = false; focusMode.repin() }      // pinned again for the rest of the session
                    }
                }
                PodsPage {
                    id: podsPage
                    visible: win.view === "pods"
                    gutter: win.gutter
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, scrolling)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    onChooseFolder: docPicker.visible = true
                    onOpenAiSettings: { settingsPanel.show("ai"); win.settingsOpen = true }
                }
                SearchPage {
                    id: searchPage
                    visible: win.view === "search"
                    gutter: win.gutter
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, scrolling)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    onPick: (kind, key, name) => win.pick(kind, key, name, "search")
                    onOpenPlaylist: (key, name) => win.openPlaylist(key, name, "search")
                    onOpenTodo: (id) => { win.navigate("todos"); todosPage.openEditor(id) }
                    onOpenDeck: (id) => { win.navigate("flashcards"); flashcardsPage.openDeck(id) }
                    onOpenPod: (podId, path) => { win.navigate("pods"); podsPage.openPod(podId); if (path !== "") podsPage.pickDoc(path) }
                }
                TodosPage {
                    id: todosPage
                    onPointsRequested: win.pointsOpen = true
                    visible: win.view === "todos"
                    gutter: win.gutter
                    bottomMargin: win.dockSpace
                    onContentYChanged: win.noteScroll(contentY, scrolling)
                    anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    onSignInRequested: win.authOpen = true
                }
                // Playlists open: the player's display, the row of CDs and New playlist, under the rack. The rack makes
                // room for them above the floating bars (rackRoom); on a very small screen they scroll as well.
                Flickable {
                    id: deckArea
                    z: 4
                    visible: win.libShowsRack
                    width: parent.width
                    y: win.contentTop
                    height: Math.max(0, parent.height - y)
                    opacity: libContent.opacity
                    contentWidth: width
                    contentHeight: deck.implicitHeight
                    bottomMargin: win.dockSpace
                    interactive: contentHeight + bottomMargin > height + 1
                    clip: interactive                       // otherwise a CD may fly up out of it, into the rack
                    boundsBehavior: Flickable.StopAtBounds
                    onContentYChanged: win.noteScroll(contentY, moving)
                    onInteractiveChanged: if (!interactive) contentY = 0
                    // what's left for the rack once everything under it has its place
                    readonly property real room: parent.height - (win.phone ? 56 + 6 : wheel.y + 10 + 12) - wheel.below - win.dockSpace
                    PlaylistDeck {
                        id: deck
                        x: (deckArea.width - width) / 2
                        width: win.phone ? deckArea.width - 2 * win.gutter : Math.min(1000, deckArea.width - 2 * win.gutter)
                        wide: !win.phone
                        tight: !win.phone && deckArea.room < 370
                        rolls: !win.phone && !deckArea.interactive
                        disc: win.phone ? 72 : Math.max(72, Math.min(112, 72 + (deckArea.room - 480) * 0.16))
                        compact: deckArea.room - fullHeight < 200
                        discs: win.rackDiscs
                        playing: wheel.rack.sel
                        onInserted: (i) => { wheel.rack.go(i, true); win.playDisc(i) }
                        onOpenRequested: (i) => { const d = win.rackDiscs[i]; if (d) win.openPlaylist(d.key, d.name) }
                        onAddRequested: { win.promptPath = ""; prompt.visible = true }
                    }
                }
                Item {      // the songs, albums and artists lists: they slide and fade as the Library's wheel turns
                    id: libContent
                    anchors.fill: parent
                    visible: win.libShowsList
                    transform: Translate { id: libShift }

                    SongList {
                        visible: win.view === "songs"
                        bottomMargin: win.dockSpace
                        onContentYChanged: win.noteScroll(contentY, moving)
                        onMenuRequested: (path, gx, gy) => { win.menuPath = path; const q = ui.mapFromItem(null, gx, gy); win.menuX = q.x; win.menuY = q.y }
                        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                    }
                    Groups {
                        id: albumGrid
                        kind: "album"
                        active: win.phone && settings.phoneGrid && win.view === "albums"
                        visible: active
                        bottomMargin: win.dockSpace
                        onContentYChanged: win.noteScroll(contentY, moving)
                        anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                        onPicked: (key, name) => win.pick("album", key, name)
                    }
                    Groups {
                        id: artistGrid
                        kind: "artist"
                        active: win.phone && settings.phoneGrid && win.view === "artists"
                        visible: active
                        bottomMargin: win.dockSpace
                        onContentYChanged: win.noteScroll(contentY, moving)
                        anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop }
                        onPicked: (key, name) => win.pick("artist", key, name)
                    }
                    Carousel {
                        id: albumFlow
                        kind: "album"
                        active: !(win.phone && settings.phoneGrid)
                        phone: win.phone
                        searching: win.searchOpen && win.view === "albums"
                        visible: active && win.view === "albums"
                        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop; bottomMargin: win.dockSpace }
                        onPicked: (key, name) => win.pick("album", key, name)
                    }
                    Carousel {
                        id: artistFlow
                        kind: "artist"
                        active: !(win.phone && settings.phoneGrid)
                        phone: win.phone
                        searching: win.searchOpen && win.view === "artists"
                        visible: active && win.view === "artists"
                        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: win.contentTop; bottomMargin: win.dockSpace }
                        onPicked: (key, name) => win.pick("artist", key, name)
                    }
                }
            }

            SearchBar {
                id: searchBar
                z: 40
                visible: win.searchOpen
                kind: win.view === "albums" ? "album" : win.view === "artists" ? "artist" : "playlist"
                suggestions: win.view !== "songs"
                width: win.phone ? parent.width - 68 : 440
                x: win.phone ? 8 : side.width + (parent.width - side.width - width) / 2
                y: win.phone ? 6 : 18
                onTyped: (q) => { if (win.view === "songs") library.search = q }
                onChosen: (item) => {
                    win.groupView(win.view).focusKey(item.key)
                }
                onClosed: win.searchOpen = false
            }
            MouseArea { z: 29; anchors.fill: parent; visible: win.sortOpen || win.sourceOpen; onClicked: { win.sortOpen = false; win.sourceOpen = false } }
            Rectangle {
                z: 30
                visible: win.sortOpen && win.view === "songs"
                x: win.phone ? win.gutter : side.x + side.width + (settings.round ? 8 : 0) + win.gutter - 12
                y: chips.y + 40
                width: 210
                height: sortCol.implicitHeight
                color: settings.surface; radius: settings.round ? 14 : 0
                Column {
                    id: sortCol
                    Repeater {
                        model: [{ k: "az", t: "A–Z" }, { k: "newest", t: "Latest to oldest" }, { k: "oldest", t: "Oldest to latest" }]
                        Rectangle {
                            required property var modelData
                            width: 210; height: 40
                            color: ma.containsMouse ? Qt.rgba(0, 0, 0, 0.06) : "transparent"
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                                text: parent.modelData.t; font.pixelSize: Math.round(13 * fonts.scale); color: win.pri
                            }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                visible: library.sortMode === parent.modelData.k; text: "✓"; color: settings.accent
                            }
                            MouseArea {
                                id: ma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { library.sortMode = parent.modelData.k; win.sortOpen = false }
                            }
                        }
                    }
                }
            }

            SourceMenu {      // phones, the Library: the sources menu, under the button in the top-right corner
                z: 30
                x: Math.max(12, srcButton.x + srcButton.width - width)
                y: srcButton.y + srcButton.height + 6
                open: win.sourceOpen && win.libHeader && win.phone
                sources: win.sourceList
                current: library.source
                onPicked: (id) => { library.source = id; win.sourceOpen = false }
                onAddServer: { win.sourceOpen = false; win.addServerOpen = true }
                onMusicFolder: { win.sourceOpen = false; settingsPanel.show("library"); win.settingsOpen = true }
            }

            Rectangle {   // source dropdown (a computer: from the chip beside the title)
                z: 30
                visible: win.sourceOpen && !win.phone
                x: Math.max(10, Math.min(win.srcX, win.lw - width - 10))
                y: win.srcY + 4
                width: 240
                height: srcCol.implicitHeight
                color: settings.surface; radius: settings.round ? 14 : 0
                Column {
                    id: srcCol
                    Repeater {
                        model: {
                            servers.revision
                            return [{ id: "", name: "All sources" }, { id: "local", name: Qt.platform.os === "ios" ? "This device" : settings.mobile ? "This phone" : "This computer" }]
                                .concat(servers.list().filter(function(x) { return x.enabled }))
                        }
                        Rectangle {
                            required property var modelData
                            width: 240; height: 40
                            color: sma.containsMouse ? Qt.rgba(0, 0, 0, 0.06) : "transparent"
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 36; verticalCenter: parent.verticalCenter }
                                text: parent.modelData.name; elide: Text.ElideRight; font.pixelSize: Math.round(13 * fonts.scale); color: win.pri
                            }
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                                visible: library.source === parent.modelData.id; text: "✓"; color: settings.accent
                            }
                            MouseArea {
                                id: sma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { library.source = parent.modelData.id; win.sourceOpen = false }
                            }
                        }
                    }
                }
            }

            PlayerBar {
                id: bar
                visible: !win.phone
                anchors { left: win.phone ? parent.left : side.right; leftMargin: win.phone ? 8 : 20; right: parent.right; rightMargin: win.phone ? 8 : 20; bottom: parent.bottom; bottomMargin: win.phone ? 8 : 16 }
                onExpand: win.expanded = true
            }

            Rectangle {      // phones: the page fades out behind the floating bars
                z: 24
                visible: win.phone
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                // (only just above the bars when the CD row already ends clear of them: nothing to fade, and New playlist stays crisp)
                height: dock.height + (win.libShowsRack && !deckArea.interactive ? 14 : 48)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(settings.ground.r, settings.ground.g, settings.ground.b, 0) }
                    GradientStop { position: 0.55; color: Qt.rgba(settings.ground.r, settings.ground.g, settings.ground.b, 0.75) }
                    GradientStop { position: 1; color: Qt.rgba(settings.ground.r, settings.ground.g, settings.ground.b, 0.94) }
                }
                Rectangle {      // and on under the phone's gesture bar, so there's no line where it stops
                    anchors { left: parent.left; right: parent.right; top: parent.bottom }
                    height: safeArea.bottom / win.uiS
                    color: Qt.rgba(settings.ground.r, settings.ground.g, settings.ground.b, 0.94)
                }
            }
            Dock {
                id: dock
                z: 25
                visible: win.phone
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12; bottomMargin: 10 }
                collapsed: win.barsTucked
                current: win.currentTab
                onUntuck: win.barsTucked = false
                onTab: (k) => win.openTab(k)
                onExpandPlayer: win.expanded = true
            }
        }

        ExpandedPlayer {
            anchors.fill: parent
            visible: win.expanded
            onCollapse: win.expanded = false
        }

        IconButton {      // the slide-out menu is gone: phones have the tabs along the bottom
            z: 10
            visible: false
            anchors { left: parent.left; leftMargin: 6; top: parent.top; topMargin: 6 }
            name: "menu"; box: 44; iconSize: 24
            onClicked: win.drawerOpen = true
            Rectangle {      // a newer build is waiting: the menu has the "Update available" chip
                visible: updater.available
                width: 10; height: 10; radius: 5; color: settings.accent
                anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 6 }
            }
        }

        IconButton {      // Midnight: back from an album, artist or playlist page (its header shows the name)
            z: 10
            visible: win.albumHeader && !win.expanded && !win.settingsOpen && !win.searchOpen
            x: (win.phone ? 0 : side.width) + win.gutter - 2
            y: win.phone ? 10 : 18
            filled: true
            name: "back"; box: 44; iconSize: 22
            Accessible.name: "Back"
            onClicked: win.navigate(win.backView || win.libHome())
        }

        IconButton {      // phone: closes the search box
            z: 41
            visible: win.phone && win.searchOpen && !win.expanded
            anchors { right: parent.right; rightMargin: 6; top: parent.top; topMargin: 6 }
            name: "close"; box: 44; iconSize: 20
            onClicked: win.searchOpen = false
        }

        IconButton {
            z: 10
            visible: !win.phone && !win.settingsOpen && win.view !== "search"
            anchors { right: parent.right; rightMargin: 76; top: parent.top; topMargin: 18 }
            filled: true
            name: "search"; box: 44; iconSize: 22
            onClicked: {
                win.navigate("search")      // one search for everything: songs, to-dos, flashcards, pods…
            }
        }

        IconButton {      // Home: find people to follow
            z: 10
            visible: win.view === "home" && account.signedIn && !win.expanded && !win.settingsOpen && !(win.phone && (win.drawerOpen || win.searchOpen))
            anchors { right: parent.right; rightMargin: win.phone ? 64 : 132; top: parent.top; topMargin: win.phone ? 10 : 18 }
            filled: true
            name: "personplus"; box: 44; iconSize: 22
            onClicked: win.openFindPeople()
        }

        IconButton {
            id: gearButton
            z: 10
            visible: !win.settingsOpen && !(win.phone && win.searchOpen)      // hidden while the settings box is open
            anchors { right: parent.right; rightMargin: win.phone ? 12 : 20; top: parent.top; topMargin: win.phone ? 10 : 18 }
            filled: true
            name: settings.round ? "more" : "gear"; box: 44; iconSize: 22
            onClicked: win.settingsOpen = !win.settingsOpen
        }

        SourceButton {      // phones, the Library: where the music comes from, left of Settings (its menu: SourceMenu)
            id: srcButton
            z: 10
            visible: win.phone && win.libHeader && !win.expanded && !win.settingsOpen && !win.searchOpen
            anchors { right: gearButton.left; rightMargin: 6; verticalCenter: gearButton.verticalCenter }
            maxWidth: gearButton.x - 6 - (title.x + title.implicitWidth + 8)      // never into the title
            icon: win.sourceEntry(library.source).icon
            label: win.sourceEntry(library.source).name
            open: win.sourceOpen
            onClicked: { win.sortOpen = false; win.sourceOpen = !win.sourceOpen }
        }

        MouseArea {                      // click outside the settings box closes it
            z: 15
            anchors.fill: parent
            visible: win.settingsOpen
            onClicked: win.settingsOpen = false
        }

        Rectangle {      // phone: Settings fills the screen, so its background also covers the strips under the status and gesture bars
            z: 19
            visible: win.phone && settingsPanel.visible
            opacity: settingsPanel.opacity
            x: -safeArea.left / win.uiS
            y: -safeArea.top / win.uiS
            width: win.width / win.uiS
            height: win.height / win.uiS
            color: settings.ground
        }

        SettingsPanel {
            id: settingsPanel
            layout: homeLayout
            z: 20
            opacity: win.settingsOpen ? 1 : 0           // eases in and out, sliding a little from the right
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            transform: Translate {
                x: win.settingsOpen ? 0 : (win.phone ? 36 : 24)
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            width: win.phone ? win.lw : 540
            anchors { right: parent.right; rightMargin: win.phone ? 0 : 20; top: parent.top; topMargin: win.phone ? 0 : 16; bottom: parent.bottom; bottomMargin: win.phone ? 0 : (win.expanded ? 16 : 88) }
            onClose: win.settingsOpen = false
            onAddServerRequested: { win.settingsOpen = false; win.addServerOpen = true }
            onChooseFolderRequested: folderPicker.visible = true
            onTutorialRequested: { win.settingsOpen = false; win.tutorialOpen = true }
        }

        FolderPicker {      // Pods: a folder of documents
            id: docPicker
            z: 62
            anchors.fill: parent
            visible: false
            docs: true
            onChosen: (dir) => { visible = false; const id = pods.create(dir); if (id !== "") podsPage.openPod(id) }
            onCancelled: visible = false
        }
        FolderPicker {
            id: folderPicker
            z: 62
            anchors.fill: parent
            visible: false
            startPath: settings.musicDir
            onChosen: (dir) => { settings.musicDir = dir; visible = false }
            onCancelled: visible = false
        }

        AuthPanel {
            id: auth
            z: startScreen.visible ? 121 : 58             // above the welcome screen when opened from it
            anchors.fill: parent
            visible: win.authOpen
            onCloseRequested: win.authOpen = false
        }

        // A new recovery code, shown once until you say it's saved
        RecoveryCodePanel {
            z: startScreen.visible ? 122 : 59
            anchors.fill: parent
        }

        // Things made here while signed out: does the person who just signed in want them?
        JoinPanel {
            z: startScreen.visible ? 121.5 : 58.5
            anchors.fill: parent
        }
        SignOutPanel {
            id: signOutPanel
            z: 58
            anchors.fill: parent
        }

        // The first time the app opens: a welcome, and the offer of the free on-device AI for Pods
        StartScreen {
            id: startScreen
            z: 120
            onSignInRequested: (creating) => { auth.creating = creating; auth.resetting = false; win.authOpen = true }
            visible: settings.startScreen === true || (!ai.offered && settings.screenshot !== true)
            x: -safeArea.left / win.uiS
            y: -safeArea.top / win.uiS
            width: win.width / win.uiS
            height: win.height / win.uiS
            topInset: safeArea.top / win.uiS
            bottomInset: safeArea.bottom / win.uiS
        }

        // Confetti and a greeting after a new account is made. Above everything, takes no clicks.
        Welcome { id: welcome; z: startScreen.visible ? 123 : 100; anchors.fill: parent }

        TutorialPage {
            z: 119
            visible: win.tutorialOpen
            x: -safeArea.left / win.uiS
            y: -safeArea.top / win.uiS
            width: win.width / win.uiS
            height: win.height / win.uiS
            topInset: safeArea.top / win.uiS
            bottomInset: safeArea.bottom / win.uiS
            onBack: win.tutorialOpen = false
        }
        PointsPanel {
            z: 118
            visible: win.pointsOpen
            x: -safeArea.left / win.uiS
            y: -safeArea.top / win.uiS
            width: win.width / win.uiS
            height: win.height / win.uiS
            topInset: safeArea.top / win.uiS
            bottomInset: safeArea.bottom / win.uiS
            onBack: win.pointsOpen = false
            onPetsRequested: win.petsOpen = true
        }
        PetsPanel {
            z: 118.5
            visible: win.petsOpen
            x: -safeArea.left / win.uiS
            y: -safeArea.top / win.uiS
            width: win.width / win.uiS
            height: win.height / win.uiS
            topInset: safeArea.top / win.uiS
            bottomInset: safeArea.bottom / win.uiS
            onBack: win.petsOpen = false
        }
        FocusPage {
            id: focusPage
            z: 121
            visible: win.focusOpen && !win.focusMinimized
            x: -safeArea.left / win.uiS
            y: -safeArea.top / win.uiS
            width: win.width / win.uiS
            height: win.height / win.uiS
            topInset: safeArea.top / win.uiS
            bottomInset: safeArea.bottom / win.uiS
            onBack: { win.focusOpen = false; win.focusMinimized = false }
            onStageChanged: if (stage === "done") win.focusMinimized = false       // the end shows on the focus screen
            onToolRequested: (k) => {
                win.focusMinimized = true
                if (k === "notes") win.navigate("notes")
                else if (k === "cards") win.navigate("flashcards")
                else if (k === "todos") { todosPage.filter = "today"; win.navigate("todos") }
                else if (k === "music") win.navigate("home")
                else if (k === "camera") {     // photos go into this session's note
                    if (focusPage.sessionNote === "" || notes.get(focusPage.sessionNote).id === undefined) {
                        focusPage.sessionNote = notes.create("")
                        notes.update(focusPage.sessionNote, "Focus session · " + Qt.formatDateTime(new Date(), "d MMM, HH:mm"), "")
                    }
                    win.navigate("notes")
                    notesPage.openNote(focusPage.sessionNote)
                    notesPage.takePhoto()
                }
            }
        }
        FocusPill {
            z: 121
            visible: win.focusOpen && win.focusMinimized && focusPage.stage === "running"
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            // just above the bottom bar, the same gap whether the bar is full or tucked down to one row (it follows it down)
            anchors.bottomMargin: win.dockSpace > 0 ? dock.height + 38 : 12
            time: focusPage.clock(focusPage.remaining)
            onClicked: win.focusMinimized = false
        }
        PointsToast { z: 117; bottomGap: win.dockSpace > 0 ? win.dockSpace + 8 : 40 }
        Connections { target: account; function onSignedUp(name) { welcome.play(name) } }

        AddServerPanel {
            id: addServer
            z: 59
            anchors.fill: parent
            visible: win.addServerOpen
            onCloseRequested: win.addServerOpen = false
        }

        // Right-click a song: add it to a playlist.
        MouseArea { z: 55; anchors.fill: parent; visible: win.menuPath !== ""; onClicked: win.menuPath = "" }
        Rectangle {
            z: 56
            visible: win.menuPath !== ""
            x: Math.min(win.menuX, win.lw - width - 10)
            y: Math.min(win.menuY, win.lh - height - 10)
            width: 260
            height: mcol.implicitHeight
            color: settings.surface; radius: settings.round ? 14 : 0
            Column {
                id: mcol
                width: parent.width
                Text { font.family: fonts.family; textFormat: Text.PlainText; text: "Add to playlist"; font.pixelSize: Math.round(11 * fonts.scale); font.letterSpacing: 1; color: win.muted; leftPadding: 14; topPadding: 12; bottomPadding: 6 }
                Repeater {
                    model: { playlists.revision; return playlists.list() }
                    Rectangle {
                        required property var modelData
                        width: mcol.width; height: 38
                        color: pma.containsMouse ? Qt.rgba(0, 0, 0, 0.06) : "transparent"
                        Text { font.family: fonts.family; textFormat: Text.PlainText; anchors { left: parent.left; leftMargin: 14; right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } text: parent.modelData.name; elide: Text.ElideRight; font.pixelSize: Math.round(13 * fonts.scale); color: win.pri }
                        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { playlists.addTrack(parent.modelData.key, win.menuPath); win.menuPath = "" } }
                    }
                }
                Rectangle {
                    width: mcol.width; height: 38
                    color: nma.containsMouse ? Qt.rgba(0, 0, 0, 0.06) : "transparent"
                    Text { font.family: fonts.family; textFormat: Text.PlainText; anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter } text: "+ New playlist…"; font.pixelSize: Math.round(13 * fonts.scale); color: win.pri }
                    MouseArea { id: nma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { win.promptPath = win.menuPath; win.menuPath = ""; prompt.visible = true } }
                }
                Rectangle {
                    visible: library.filterKind === "playlist"
                    width: mcol.width; height: 38
                    color: rma.containsMouse ? Qt.rgba(0, 0, 0, 0.06) : "transparent"
                    Text { font.family: fonts.family; textFormat: Text.PlainText; anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter } text: "Remove from this playlist"; font.pixelSize: Math.round(13 * fonts.scale); color: win.pri }
                    MouseArea {
                        id: rma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            playlists.removeTrack(win.currentPlaylist, win.menuPath)
                            library.setPlaylistFilter(win.currentPlaylist, library.filterName, playlists.paths(win.currentPlaylist))
                            win.menuPath = ""
                        }
                    }
                }
            }
        }
        NamePrompt {
            id: prompt
            z: 60
            anchors.fill: parent
            visible: false
            onAccepted: (name) => {
                const id = playlists.create(name)
                if (win.promptPath !== "") playlists.addTrack(id, win.promptPath)
                win.promptPath = ""
                visible = false
            }
            onCancelled: { win.promptPath = ""; visible = false }
        }
        ImagePopup {
            id: imagePopup
            z: 61
            anchors.fill: parent
            visible: false
        }
    }

    Shortcut { sequence: StandardKey.Find; enabled: !win.settingsOpen; onActivated: { win.navigate("search"); searchPage.focusField() } }
    Shortcut { sequence: "Space"; enabled: !win.settingsOpen && !win.searchOpen && !prompt.visible && !imagePopup.visible && !win.authOpen && !win.addServerOpen && (win.expanded || (win.view !== "flashcards" && win.view !== "pods" && win.view !== "notes" && win.view !== "todos")); onActivated: player.toggle() }
    Shortcut { sequence: "Left"; enabled: !win.settingsOpen && !win.searchOpen && !prompt.visible && !imagePopup.visible && !win.authOpen && !win.addServerOpen && (win.expanded || win.view === "songs"); onActivated: player.seek(player.position - 5) }
    Shortcut { sequence: "Right"; enabled: !win.settingsOpen && !win.searchOpen && !prompt.visible && !imagePopup.visible && !win.authOpen && !win.addServerOpen && (win.expanded || win.view === "songs"); onActivated: player.seek(player.position + 5) }
    Shortcut { sequence: "N"; enabled: !win.settingsOpen && !win.searchOpen && !prompt.visible && !imagePopup.visible && !win.authOpen && !win.addServerOpen && (win.expanded || (win.view !== "flashcards" && win.view !== "pods" && win.view !== "notes" && win.view !== "todos")); onActivated: player.next() }
    Shortcut { sequence: "P"; enabled: !win.settingsOpen && !win.searchOpen && !prompt.visible && !imagePopup.visible && !win.authOpen && !win.addServerOpen && (win.expanded || (win.view !== "flashcards" && win.view !== "pods" && win.view !== "notes" && win.view !== "todos")); onActivated: player.prev() }
    Shortcut { sequence: "Escape"; onActivated: { if (folderPicker.visible) folderPicker.visible = false; else if (docPicker.visible) docPicker.visible = false; else if (win.addServerOpen) win.addServerOpen = false; else if (win.authOpen) win.authOpen = false; else if (signOutPanel.visible) signOutPanel.close(); else if (imagePopup.visible) imagePopup.visible = false; else if (prompt.visible) prompt.visible = false; else if (win.menuPath !== "") win.menuPath = ""; else if (win.sourceOpen) win.sourceOpen = false; else if (win.searchOpen) win.searchOpen = false; else if (win.settingsOpen) { if (!settingsPanel.goBack()) win.settingsOpen = false } else if (!win.expanded && (win.view === "user" || win.view === "friendpl")) win.back(); else if (!win.expanded && win.view === "flashcards") flashcardsPage.goBack(); else if (!win.expanded && win.view === "pods") podsPage.goBack(); else if (!win.expanded && win.view === "notes") notesPage.goBack(); else if (!win.expanded && win.view === "todos") todosPage.goBack(); else if (!win.expanded && win.view === "songs" && library.filterKind !== "") win.navigate(win.backView || win.libHome()); else if (!win.expanded && win.libHeader && win.libOpen) win.libOpen = false; else win.expanded = false } }
}
