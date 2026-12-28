import QtQuick

// Notes, in the Study tab and in focus mode: a list you can search, and a note open to write in, with a subject (a
// to-do subject, so it shares its colour) and photos from the camera. Everything saves as you type.
Item {
    id: root
    property int gutter: 36
    property real bottomMargin: 0
    property alias contentY: flick.contentY
    readonly property alias scrolling: flick.moving
    signal cameraStarted()                 // the camera app is opening (focus mode lets go of the screen for it)
    signal cameraDone()                    // back from it

    property string openId: ""             // the note being written ("" = the list)
    property string query: ""
    property string openDrop: ""           // DropMenu: which drop-down is unfolded
    property bool confirmDelete: false
    property bool cameraOut: false         // the camera app is open: its photo is added when we're back
    property string viewing: ""            // a photo shown large
    property string note: ""

    readonly property var shown: { notes.revision; return openId === "" && visible ? notes.list(query) : [] }
    readonly property var current: { notes.revision; return openId !== "" ? notes.get(openId) : ({}) }
    readonly property var subjects: { todos.revision; return todos.lists() }
    readonly property var subjectColors: { try { return JSON.parse(settings.subjectColors || "{}") } catch (e) { return {} } }
    readonly property var palette: todos.colors()
    function subjectHex(name) {
        const key = name ? (subjectColors[name.toLowerCase()] || "") : ""
        if (key === "") return ""
        for (const c of palette) if (c.key === key) return c.hex
        return ""
    }

    function openNote(id) { saveNow(); openId = id; confirmDelete = false; note = ""; flick.contentY = 0; loadEditor() }
    function newNote(subject) { openNote(notes.create(subject || "")); titleEdit.forceActiveFocus() }
    function closeNote() {
        saveNow()
        if (openId !== "" && notes.isEmpty(openId)) notes.remove(openId)       // nothing written: it isn't kept
        openId = ""; confirmDelete = false; viewing = ""
    }
    function goBack() {
        if (viewing !== "") { viewing = ""; return true }
        if (openId !== "") { closeNote(); return true }
        return false
    }
    function loadEditor() {
        const n = notes.get(openId)
        titleEdit.text = n.title || ""
        bodyEdit.text = n.body || ""
    }
    function saveNow() {
        if (openId === "" || !saveTimer.running) return
        saveTimer.stop()
        notes.update(openId, titleEdit.text, bodyEdit.text)
    }
    // The phone's camera; the photo joins the open note when you come back.
    function takePhoto() {
        if (openId === "") return
        saveNow()
        const r = focusMode.camera(notes.cameraFile())
        if (r === "ok") { cameraOut = true; root.cameraStarted() }
        else if (r === "permission") note = "Allow the camera, then tap Camera again."
        else note = "No camera app was found on this phone."
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state !== Qt.ApplicationActive || !root.cameraOut) return
            root.cameraOut = false
            if (root.openId !== "" && notes.addPhoto(root.openId, notes.cameraFile())) root.note = ""
            root.cameraDone()
        }
    }
    Timer {         // CI pictures: open the newest note
        running: root.visible && settings.startNote === true && root.openId === "" && root.shown.length > 0
        interval: 100
        onTriggered: { settings.startNote = false; root.openNote(root.shown[0].id) }
    }
    // signed out (or into another account) while a note was open: it isn't theirs to see
    Connections { target: notes; function onChanged() { if (root.openId !== "" && notes.get(root.openId).id === undefined) { saveTimer.stop(); root.openId = ""; root.viewing = ""; root.confirmDelete = false } } }
    Timer { id: saveTimer; interval: 600; onTriggered: notes.update(root.openId, titleEdit.text, bodyEdit.text) }
    onVisibleChanged: if (!visible) saveNow()

    component Words: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        font.pixelSize: Math.round(13 * fonts.scale)
        color: settings.ink
        wrapMode: Text.Wrap
    }

    MouseArea { anchors.fill: parent; enabled: root.openDrop !== ""; onClicked: root.openDrop = "" }

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.y + col.implicitHeight + 32 + root.bottomMargin
        boundsBehavior: Flickable.StopAtBounds
        interactive: root.viewing === ""

        Column {
            id: col
            x: root.gutter
            y: 12
            width: Math.min(root.width - 2 * root.gutter, 760)
            spacing: 14

            // ---- the list ----
            Row {
                visible: root.openId === ""
                width: parent.width
                spacing: 10
                Field {
                    id: search
                    width: parent.width - newBtn.width - 10
                    placeholder: "Search notes"
                    onTextChanged: root.query = text
                }
                Btn { id: newBtn; height: 44; label: "New note"; anchors.verticalCenter: parent.verticalCenter; onClicked: root.newNote("") }
            }
            Words {
                visible: root.openId === "" && root.shown.length === 0
                width: parent.width
                color: settings.inkSoft
                text: root.query !== "" ? "No notes match “" + root.query + "”."
                      : "No notes yet. Write one here, or during a focus session, and take photos of pages or the board to keep with it."
            }
            Repeater {
                model: root.shown
                Rectangle {
                    id: card
                    required property var modelData
                    width: col.width
                    height: Math.max(cardCol.implicitHeight, thumb.visible ? 64 : 0) + 28
                    radius: settings.round ? 16 : 0
                    color: cardMa.containsMouse ? settings.boxHover : settings.boxFill
                    border.width: settings.round ? 0 : 1
                    border.color: settings.boxLine
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.title + ", " + modelData.when
                    Accessible.onPressAction: root.openNote(modelData.id)
                    Column {
                        id: cardCol
                        x: 16; y: 14
                        width: parent.width - 32 - (thumb.visible ? 76 : 0)
                        spacing: 5
                        Words { width: parent.width; text: card.modelData.title; font.weight: Font.Bold; font.pixelSize: Math.round(15 * fonts.scale); elide: Text.ElideRight; maximumLineCount: 1 }
                        Words {
                            visible: card.modelData.preview !== ""
                            width: parent.width
                            text: card.modelData.preview
                            color: settings.inkSoft
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        Row {
                            spacing: 6
                            Rectangle {
                                visible: root.subjectHex(card.modelData.subject) !== ""
                                width: 8; height: 8; radius: 4
                                color: root.subjectHex(card.modelData.subject) || "transparent"
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Words {
                                wrapMode: Text.NoWrap
                                font.pixelSize: Math.round(11.5 * fonts.scale)
                                color: settings.inkSoft
                                text: (card.modelData.subject !== "" ? card.modelData.subject + " · " : "") + card.modelData.when
                                      + (card.modelData.photos > 0 ? " · " + card.modelData.photos + (card.modelData.photos === 1 ? " photo" : " photos") : "")
                            }
                        }
                    }
                    Image {
                        id: thumb
                        visible: card.modelData.firstPhoto !== ""
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        width: 64; height: 64
                        source: card.modelData.firstPhoto
                        sourceSize: Qt.size(128, 128)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        clip: true
                    }
                    MouseArea { id: cardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openNote(card.modelData.id) }
                }
            }
            Words {
                visible: root.openId === "" && notes.syncNote !== ""
                width: parent.width
                font.pixelSize: Math.round(12 * fonts.scale)
                color: settings.inkSoft
                text: notes.syncNote
            }

            // ---- a note open ----
            Item {
                visible: root.openId !== ""
                width: parent.width; height: 44
                Item {      // ‹ Notes
                    width: backRow.width + 8; height: 44
                    Accessible.role: Accessible.Button
                    Accessible.name: "Back to notes"
                    Accessible.onPressAction: root.closeNote()
                    Row {
                        id: backRow
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Icon { name: "back"; size: 18; color: settings.ink; anchors.verticalCenter: parent.verticalCenter }
                        Words { text: "Notes"; font.pixelSize: Math.round(14 * fonts.scale); anchors.verticalCenter: parent.verticalCenter; wrapMode: Text.NoWrap }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.closeNote() }
                }
                Words {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    wrapMode: Text.NoWrap
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: settings.inkSoft
                    text: root.current.when ? "Saved · " + root.current.when : ""
                }
            }
            DropMenu {
                visible: root.openId !== ""
                width: Math.min(parent.width, 320)
                owner: root
                key: "note-subject"
                label: "Subject"
                value: root.current.subject || "None"
                dot: root.subjectHex(root.current.subject || "")
                current: (root.current.subject || "").toLowerCase()
                options: {
                    const o = [{ k: "", t: "No subject" }]
                    for (const x of root.subjects) o.push({ k: x.name.toLowerCase(), t: x.name, dot: root.subjectHex(x.name) })
                    return o
                }
                onPicked: (k) => {
                    let name = ""
                    for (const x of root.subjects) if (x.name.toLowerCase() === k) name = x.name
                    notes.setSubject(root.openId, name)
                }
            }
            TextEdit {     // the title
                id: titleEdit
                visible: root.openId !== ""
                width: parent.width
                wrapMode: TextEdit.Wrap
                font.family: fonts.family
                textFormat: TextEdit.PlainText
                font.pixelSize: Math.round(24 * fonts.scale)
                font.weight: Font.Black
                color: settings.ink
                selectByMouse: true
                selectionColor: settings.accent
                Accessible.role: Accessible.EditableText
                Accessible.name: "Title"
                onTextChanged: if (activeFocus) saveTimer.restart()
                Keys.onReturnPressed: bodyEdit.forceActiveFocus()
                Words {
                    visible: titleEdit.text === ""
                    text: "Title"
                    font.pixelSize: titleEdit.font.pixelSize
                    font.weight: Font.Black
                    color: settings.inkSoft
                    opacity: 0.6
                }
            }
            TextEdit {     // the writing
                id: bodyEdit
                visible: root.openId !== ""
                width: parent.width
                height: Math.max(contentHeight, 220)
                wrapMode: TextEdit.Wrap
                font.family: fonts.family
                textFormat: TextEdit.PlainText
                font.pixelSize: Math.round(15 * fonts.scale)
                color: settings.ink
                selectByMouse: true
                selectionColor: settings.accent
                Accessible.role: Accessible.EditableText
                Accessible.name: "Note"
                onTextChanged: if (activeFocus) saveTimer.restart()
                onCursorRectangleChanged: {          // keep what you're typing in view
                    const y = bodyEdit.mapToItem(col, 0, cursorRectangle.y).y + col.y
                    if (y + 60 > flick.contentY + flick.height - root.bottomMargin) flick.contentY = Math.max(0, y + 60 - flick.height + root.bottomMargin)
                }
                Words {
                    visible: bodyEdit.text === ""
                    width: parent.width
                    text: "Start writing…"
                    font.pixelSize: bodyEdit.font.pixelSize
                    color: settings.inkSoft
                    opacity: 0.6
                }
                MouseArea {      // tapping below the text still puts the cursor at the end
                    anchors.fill: parent
                    enabled: !bodyEdit.activeFocus
                    onClicked: { bodyEdit.forceActiveFocus(); bodyEdit.cursorPosition = bodyEdit.length }
                }
            }
            Flow {          // photos
                visible: root.openId !== "" && (root.current.photos || []).length > 0
                width: parent.width
                spacing: 8
                Repeater {
                    model: root.current.photos || []
                    Rectangle {
                        id: ph
                        required property var modelData
                        width: 104; height: 104
                        radius: settings.round ? 12 : 0
                        color: settings.boxFill
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: ph.modelData.url
                            sourceSize: Qt.size(208, 208)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        Words { visible: ph.modelData.url === ""; anchors.centerIn: parent; text: "Loading…"; font.pixelSize: Math.round(11 * fonts.scale); color: settings.inkSoft; wrapMode: Text.NoWrap }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (ph.modelData.url !== "") root.viewing = ph.modelData.url }
                        Rectangle {      // remove
                            anchors { right: parent.right; top: parent.top; margins: 4 }
                            width: 28; height: 28; radius: 14
                            color: Qt.rgba(0, 0, 0, 0.6)
                            Accessible.role: Accessible.Button
                            Accessible.name: "Remove this photo"
                            Icon { anchors.centerIn: parent; name: "close"; size: 14; color: "white" }
                            MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: notes.removePhoto(root.openId, ph.modelData.name) }
                        }
                    }
                }
            }
            Flow {
                visible: root.openId !== ""
                width: parent.width
                spacing: 8
                Btn { visible: focusMode.supported; label: "Camera"; onClicked: root.takePhoto() }
                Btn { visible: !root.confirmDelete; primary: false; label: "Delete note"; onClicked: root.confirmDelete = true }
                Btn { visible: root.confirmDelete; primary: false; label: "Yes, delete it"; onClicked: { const id = root.openId; root.openId = ""; root.confirmDelete = false; notes.remove(id) } }
                Btn { visible: root.confirmDelete; label: "Keep it"; onClicked: root.confirmDelete = false }
            }
            Words {
                visible: root.openId !== "" && root.note !== ""
                width: parent.width
                color: "#e5484d"
                font.pixelSize: Math.round(12 * fonts.scale)
                text: root.note
            }
        }
    }

    Rectangle {         // a photo, large
        anchors.fill: parent
        visible: root.viewing !== ""
        color: Qt.rgba(0, 0, 0, 0.92)
        Image {
            anchors { fill: parent; margins: 16; bottomMargin: root.bottomMargin + 16 }
            source: root.viewing
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            sourceSize: Qt.size(Math.min(2048, width * Screen.devicePixelRatio), Math.min(2048, height * Screen.devicePixelRatio))
        }
        Accessible.role: Accessible.Button
        Accessible.name: "Close the photo"
        MouseArea { anchors.fill: parent; onClicked: root.viewing = "" }
    }
}
