import QtQuick
import QtQuick.Layouts

Flickable {
    id: root
    readonly property int gut: width < 600 ? 16 : 36      // side margin; smaller on a phone
    signal signInRequested()
    signal signOutRequested()
    signal imageRequested(string kind)      // "avatar" or "banner"
    contentWidth: width
    contentHeight: col.implicitHeight + 40
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    readonly property string who: account.username
    property string vis: "private"
    property bool disc: false
    property bool showPl: false
    property bool listen: false
    property bool counts: true
    property string tops: "friends"
    property bool confirmDelete: false
    property bool editing: true            // false while the Preview tab is showing (keeps what you typed)
    // The page holds changes that are not saved yet.
    readonly property bool dirty: account.signedIn && (nameIn.text !== account.displayName || bioIn.text !== account.bio
        || vis !== account.visibility || disc !== account.discoverable || showPl !== account.showPlaylists
        || listen !== account.listeningPublic || counts !== account.showCounts || tops !== account.topArtists)

    function load() {
        nameIn.text = account.displayName; bioIn.text = account.bio
        vis = account.visibility; disc = account.discoverable; showPl = account.showPlaylists
        listen = account.listeningPublic; counts = account.showCounts; tops = account.topArtists
        confirmDelete = false
    }
    onVisibleChanged: if (visible) load()
    onWhoChanged: load()

    ColumnLayout {
        id: col
        x: root.gut
        width: Math.min(560, root.width - 2 * root.gut)
        spacing: 0

        ColumnLayout {
            visible: !account.signedIn
            Layout.fillWidth: true
            spacing: 14
            Text { font.family: fonts.family; textFormat: Text.PlainText; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri; text: "You're using the app as a guest, meaning your playlists will always stay on this computer 😊" }
            Btn { label: "Sign in or create an account"; onClicked: root.signInRequested() }
            Text {      // "You're signed out…", "Your account was deleted."
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: account.message !== ""
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: account.message
            }
        }

        ColumnLayout {
            visible: account.signedIn && root.editing
            Layout.fillWidth: true
            Layout.maximumWidth: col.width
            spacing: 0
            // Banner (a still picture or a GIF), then the profile picture and name underneath.
            Item {
                id: head
                Layout.fillWidth: true
                Layout.preferredHeight: 160 + 16 + 88

                Rectangle {
                    id: bannerBox
                    width: parent.width; height: 160
                    clip: true
                    color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.07)
                    readonly property bool has: account.bannerUrl !== ""
                    readonly property bool animated: account.bannerAnimated

                    // The picture is only loaded while this page is showing, and a GIF only plays
                    // while the window is in front, so it costs nothing the rest of the time.
                    Image {
                        anchors.fill: parent
                        visible: bannerBox.has && !bannerBox.animated
                        source: visible ? account.bannerUrl : ""
                        cache: false
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 1120
                    }
                    AnimatedImage {
                        anchors.fill: parent
                        visible: bannerBox.has && bannerBox.animated
                        source: visible ? account.bannerUrl : ""
                        cache: false
                        fillMode: Image.PreserveAspectCrop
                        playing: visible && Window.active
                    }
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        visible: !bannerBox.has
                        text: "No banner yet"
                        font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.imageRequested("banner") }
                    Rectangle {
                        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                        width: bannerBtn.implicitWidth + 28; height: 32
                        color: settings.round ? settings.surface : Qt.rgba(1, 1, 1, 0.88); radius: settings.round ? height / 2 : 0
                        Row {
                            id: bannerBtn
                            anchors.centerIn: parent
                            spacing: 8
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: "camera"; size: 16; color: root.pri }
                            Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.verticalCenter: parent.verticalCenter; text: "Change banner"; font.pixelSize: Math.round(12 * fonts.scale); color: root.pri }
                        }
                    }
                }

                Item {
                    id: avatarBox
                    x: 0; y: 160 + 16
                    width: 88; height: 88
                    Avatar { anchors.fill: parent; source: account.avatarUrl }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.imageRequested("avatar") }
                    Rectangle {
                        anchors { right: parent.right; bottom: parent.bottom }
                        width: 28; height: 28
                        color: root.pri
                        Icon { anchors.centerIn: parent; name: "camera"; size: 15; color: "white" }
                    }
                }
                Column {
                    x: avatarBox.width + 16
                    anchors.verticalCenter: avatarBox.verticalCenter
                    spacing: 2
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        width: Math.min(implicitWidth, head.width - 120); elide: Text.ElideRight
                        text: account.displayName || account.username
                        font.pixelSize: Math.round(22 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
                    }
                    Text { font.family: fonts.family; textFormat: Text.PlainText; text: "@" + account.username; font.pixelSize: Math.round(13 * fonts.scale); color: root.muted }
                }
            }

            SectionLabel { text: "DISPLAY NAME" }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 40
                color: (settings.solid ? settings.boxFill : Qt.rgba(1, 1, 1, 0.6)); border.width: 1; border.color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                TextInput { font.family: fonts.family; id: nameIn; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 40; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri }
            }
            SectionLabel { text: "BIO" }
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 40
                color: (settings.solid ? settings.boxFill : Qt.rgba(1, 1, 1, 0.6)); border.width: 1; border.color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                TextInput { font.family: fonts.family; id: bioIn; anchors { fill: parent; leftMargin: 10; rightMargin: 10 } verticalAlignment: TextInput.AlignVCenter; clip: true; selectByMouse: true; maximumLength: 160; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri }
            }

            SectionLabel { text: "WHO CAN SEE WHAT" }
            Row {
                Repeater {
                    model: [{ k: "public", t: "Public" }, { k: "private", t: "Private" }]
                    Rectangle {
                        required property var modelData
                        readonly property bool sel: root.vis === modelData.k
                        width: 130; height: 36
                        color: sel ? root.pri : "transparent"
                        border.width: 1; border.color: sel ? root.pri : Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                        Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; text: parent.modelData.t; font.pixelSize: Math.round(13 * fonts.scale); color: parent.sel ? settings.onInk : root.pri }
                        MouseArea {
                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.vis = parent.modelData.k; if (root.vis === "public") root.disc = true }
                        }
                    }
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.topMargin: 6; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(11 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: root.vis === "public"
                    ? "Anyone can open your profile and follow you."
                    : "Private means your bio, banner, playlists and listening are hidden from the public. People must ask to follow you, and you choose who to accept. Your name, @username and picture can still be seen. New accounts start Private (We value your privacy, so even if you annoy me (the developer), everything stays private)"
            }

            ToggleRow { Layout.topMargin: 8; label: "Appear in search"; note: "Others can find @" + account.username; checked: root.disc; onToggled: root.disc = !root.disc }
            ToggleRow { label: "Show my playlists"; note: "Only ones you mark as shared; needs sync on"; checked: root.showPl; onToggled: root.showPl = !root.showPl }
            ToggleRow { label: "Show what I'm listening to"; note: "Song and artist while playing. Off by default"; checked: root.listen; onToggled: root.listen = !root.listen }
            ToggleRow { label: "Show follower counts"; checked: root.counts; onToggled: root.counts = !root.counts }

            SectionLabel { text: "WHO CAN SEE MY TOP ARTISTS" }
            Row {
                Repeater {
                    model: [{ k: "everyone", t: "Everyone" }, { k: "friends", t: "Friends" }, { k: "nobody", t: "Nobody" }]
                    Rectangle {
                        required property var modelData
                        readonly property bool sel: root.tops === modelData.k
                        width: Math.min(130, (col.width - 2) / 3); height: 36
                        color: sel ? root.pri : "transparent"
                        border.width: 1; border.color: sel ? root.pri : Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.t
                        Accessible.checked: sel
                        Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; text: parent.modelData.t; font.pixelSize: Math.round(13 * fonts.scale); color: parent.sel ? settings.onInk : root.pri }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tops = parent.modelData.k }
                    }
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.topMargin: 6; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(11 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: (root.tops === "everyone"
                        ? "Anyone on Streamline can see the artists you play most on your profile, even while it's Private."
                        : root.tops === "friends"
                        ? "People you follow who follow you back can see the artists you play most on your profile."
                        : "Only you can see the artists you play most.")
                    + " Blocked people never can. Only artists and play counts are shared, never songs or when you played them."
            }
            ToggleRow {
                Layout.topMargin: 8
                label: "Sync my top artists"
                note: stats.needsSetup ? "Top artists aren't available yet. Check back soon."
                                       : "Counts your plays on all your devices together"
                checked: stats.syncOn
                onToggled: stats.syncOn = !stats.syncOn
            }
            ToggleRow { label: "Sync my playlists"; note: "Keeps them on all your computers"; checked: account.syncPlaylists; onToggled: account.syncPlaylists = !account.syncPlaylists }

            Flow {
                Layout.topMargin: 14
                Layout.fillWidth: true
                spacing: 10
                Btn { label: "Save profile"; enabled: !account.busy; onClicked: account.saveProfile(nameIn.text, bioIn.text, root.vis, root.disc, root.showPl, root.listen, root.counts, root.tops) }
                Btn { primary: false; label: "Sync now"; enabled: !account.busy; onClicked: account.syncNow() }
                Btn { primary: false; label: "Sign out"; onClicked: root.signOutRequested() }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.topMargin: 10; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                text: account.message + (account.lastSync !== "" ? "   Last synced " + account.lastSync : "")
            }
            // A recovery code resets a forgotten password (supabase/recovery.sql). Making one needs the password, so
            // someone holding a signed-in phone can't quietly make themselves a way back in.
            SectionLabel { text: "RECOVERY CODE" }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: account.recoveryMade === "?"
                    ? "A recovery code resets your password if you forget it. Make one here and keep it somewhere safe."
                    : account.recoveryMade === ""
                    ? "You don't have a recovery code yet. Without one, a forgotten password can not be reset, so make one and (please, PLEASE) keep it somewhere safe!"
                    : "You made your recovery code on " + account.recoveryMade + "! Congrats!! you're probably 20x safer now. Lost it? Make a new one: the old one stops working."
            }
            RowLayout {
                Layout.topMargin: 8
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 40
                    color: (settings.solid ? settings.boxFill : Qt.rgba(1, 1, 1, 0.6)); border.width: 1; border.color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                    Text { font.family: fonts.family; textFormat: Text.PlainText; visible: recPass.text.length === 0; x: 10; anchors.verticalCenter: parent.verticalCenter; text: "Your password"; font.pixelSize: Math.round(14 * fonts.scale); color: root.muted }
                    TextInput {
                        font.family: fonts.family
                        id: recPass
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter; clip: true; echoMode: TextInput.Password; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri
                        onAccepted: { account.makeRecoveryCode(text); text = "" }
                    }
                }
                Btn {
                    primary: false
                    label: account.recoveryMade === "" || account.recoveryMade === "?" ? "Make a code" : "Make a new code"
                    enabled: !account.recoveryPending && recPass.text.length > 0
                    onClicked: { account.makeRecoveryCode(recPass.text); recPass.text = "" }
                }
            }

            Flow {
                Layout.topMargin: 18
                Layout.fillWidth: true
                spacing: 10
                Btn { primary: false; label: "Download my data"; onClicked: account.exportData() }
                Btn { primary: false; label: root.confirmDelete ? "Tap again to delete everything" : "Delete account…"; onClicked: { if (root.confirmDelete) account.deleteAccount(); else root.confirmDelete = true } }
            }
        }
    }
}
