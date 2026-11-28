import QtQuick

// Change the profile picture or the banner: drop an image file on the window, or paste its path.
Item {
    id: root
    property string kind: "avatar"                 // avatar | banner
    readonly property bool isBanner: kind === "banner"
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    property string chosen: ""                     // file:// URL of the picked file
    property string note: ""
    readonly property string current: isBanner ? account.bannerUrl : account.avatarUrl
    readonly property string shown: chosen !== "" ? chosen : current
    readonly property bool shownIsGif: shown.toLowerCase().endsWith(".gif")

    function pickFile(text) {
        const u = account.localFileUrl(text)
        if (u === "") { note = "Couldn't find that file."; chosen = ""; return }
        note = ""
        chosen = u
    }
    function send() {
        const u = chosen !== "" ? chosen : account.localFileUrl(pathIn.text)
        if (u === "") { note = settings.mobile ? "Choose a picture first." : "Drop a picture onto this window, or paste its path, first."; return }
        note = ""
        account.uploadImage(kind, u)
    }
    onVisibleChanged: if (visible) { pathIn.text = ""; chosen = ""; note = ""; if (!settings.mobile) pathIn.forceActiveFocus() }

    Connections {
        target: account
        function onImageDone(k, ok, text) {
            if (!root.visible || k !== root.kind) return
            if (ok) root.visible = false
            else root.note = text
        }
    }

    Loader {      // phones: the system's picture picker
        id: gallery
        active: settings.mobile
        sourceComponent: GalleryPicker { onPicked: (url) => root.pickFile(url) }
    }

    Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.35) }
    MouseArea { anchors.fill: parent; onClicked: root.visible = false }
    DropArea {
        anchors.fill: parent
        onDropped: (e) => { if (e.hasUrls) root.pickFile(String(e.urls[0])) }
    }

    Rectangle {
        anchors.centerIn: parent
        width: Math.min(460, root.width - 24)
        height: content.implicitHeight + 40
        color: settings.surface; radius: settings.round ? 18 : 0
        MouseArea { anchors.fill: parent }

        Column {
            id: content
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 20 }
            spacing: 14

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                text: root.isBanner ? "Change banner" : "Change profile picture"
                font.pixelSize: Math.round(18 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
            }

            // What it will look like (the middle of the picture is shown).
            Rectangle {
                width: root.isBanner ? parent.width : 120
                height: 120
                color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.07)
                clip: true

                Avatar {
                    anchors.fill: parent
                    visible: !root.isBanner && root.chosen === ""
                    source: root.current
                }
                Image {
                    anchors.fill: parent
                    visible: root.shown !== "" && (!root.isBanner ? root.chosen !== "" : !root.shownIsGif)
                    source: visible ? root.shown : ""
                    cache: false
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 640
                }
                AnimatedImage {
                    anchors.fill: parent
                    visible: root.isBanner && root.shown !== "" && root.shownIsGif
                    source: visible ? root.shown : ""
                    cache: false
                    fillMode: Image.PreserveAspectCrop
                    playing: visible
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: root.isBanner && root.shown === ""
                    text: "No banner yet"
                    font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                }
            }

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Math.round(11 * fonts.scale); color: root.muted
                readonly property string how: settings.mobile ? "Tap “Choose picture” to pick one from your phone."
                                                                          : "Drop a picture onto this window, or paste its file path below and press Enter."
                text: root.isBanner
                    ? how + " Wide pictures work best (about 1400 × 400). PNG, JPEG, WebP or GIF. A GIF banner is uploaded as it is and can be up to 3 MB and 1200 × 600."
                    : how + " PNG, JPEG or WebP. The middle square is used and it is shrunk for you."
            }

            Btn {
                visible: settings.mobile
                label: "Choose picture"
                onClicked: if (gallery.item) gallery.item.open()
            }

            Rectangle {
                visible: !settings.mobile
                width: parent.width; height: 40
                color: settings.field; radius: settings.round ? 10 : 0; border.width: 1
                border.color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.3)
                TextInput {
                    font.family: fonts.family
                    id: pathIn
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    font.pixelSize: Math.round(13 * fonts.scale); color: root.pri; clip: true; selectByMouse: true
                    onAccepted: root.pickFile(text)
                    Keys.onEscapePressed: root.visible = false
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    visible: pathIn.text === ""
                    text: "/home/you/Pictures/me.png"
                    font.pixelSize: Math.round(13 * fonts.scale); color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.35)
                }
            }

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale)
                visible: text !== ""
                color: account.uploading ? root.muted : Qt.rgba(0.7, 0.15, 0.15, 1)
                text: account.uploading ? "Uploading…" : root.note
            }

            Row {
                spacing: 10
                Btn { label: "Upload"; enabled: !account.uploading; onClicked: root.send() }
                Btn {
                    primary: false; label: "Remove"
                    visible: root.current !== "" && root.chosen === ""
                    enabled: !account.uploading
                    onClicked: account.removeImage(root.kind)
                }
                Btn { primary: false; label: "Cancel"; onClicked: root.visible = false }
            }

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Math.round(10 * fonts.scale); color: root.muted
                text: "Only use pictures you are allowed to share. Other people can see them, depending on your privacy settings."
            }
        }
    }
}
