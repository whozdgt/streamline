import QtQuick
import QtQuick.Layouts

// Choose a folder without a file dialog: start at the storage places, tap a folder to go in, then "Use this folder".
Item {
    id: root
    property string startPath: ""          // opens here when it exists
    property string path: ""               // "" = the list of storage places
    property bool docs: false              // choosing a folder of documents for a pod, not music
    signal chosen(string dir)
    signal cancelled()
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    readonly property var entries: path === "" ? folders.roots() : folders.list(path)
    readonly property int songs: path === "" ? 0 : (docs ? pods.docCount(path) : folders.audioCount(path))
    // iPhone and iPad: a folder from the Files app (iCloud Drive, OneDrive…) comes in as a copy in the app's own folder
    readonly property bool fromFiles: docs && pods.canImportFolder()
    property string importNote: ""
    property bool importing: false

    Connections {
        target: pods
        enabled: root.visible && root.fromFiles
        function onFolderImported(dir, error) {
            root.importing = false
            if (dir !== "") { root.importNote = ""; root.chosen(dir) }
            else root.importNote = error
        }
    }

    onVisibleChanged: if (visible) { path = folders.isDir(startPath) ? startPath : ""; importNote = ""; importing = false }

    Rectangle { anchors.fill: parent; color: Qt.rgba(1, 1, 1, 0.35) }
    MouseArea { anchors.fill: parent; onClicked: root.cancelled() }

    Rectangle {
        width: Math.min(520, root.width - 24)
        height: Math.min(640, root.height - 48)
        anchors.centerIn: parent
        color: settings.round ? settings.surface : Qt.rgba(1, 1, 1, 0.97)
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors { fill: parent; margins: 16 }
            spacing: 10

            Text { font.family: fonts.family; textFormat: Text.PlainText; text: root.docs ? "Choose a folder of documents" : "Choose your music folder"; font.pixelSize: Math.round(18 * fonts.scale); font.weight: Font.DemiBold; color: root.pri }

            RowLayout {      // where you are, and a way back up
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    visible: root.path !== ""
                    Layout.preferredWidth: 44; Layout.preferredHeight: 44
                    color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.08)
                    Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; text: "‹"; font.pixelSize: Math.round(26 * fonts.scale); color: root.pri }
                    MouseArea { anchors.fill: parent; onClicked: root.path = folders.parent(root.path) }
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    elide: Text.ElideMiddle
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: root.muted
                    text: root.path === "" ? (root.docs ? "Pick the folder to sort" : "Pick where your music is kept!") : root.path
                }
            }

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.entries
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 52
                    color: ma.pressed ? Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.08) : "transparent"
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        anchors { left: parent.left; leftMargin: 8; right: chev.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        text: parent.modelData.name
                        elide: Text.ElideRight
                        font.pixelSize: Math.round(15 * fonts.scale)
                        color: root.pri
                    }
                    Text { font.family: fonts.family; textFormat: Text.PlainText; id: chev; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } text: "›"; font.pixelSize: Math.round(22 * fonts.scale); color: root.muted }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Qt.rgba(0, 0, 0, 0.06) }
                    MouseArea { id: ma; anchors.fill: parent; onClicked: root.path = parent.modelData.path }
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: list.count === 0
                    horizontalAlignment: Text.AlignHCenter
                    color: root.muted
                    font.pixelSize: Math.round(13 * fonts.scale)
                    text: "No folders in here.\nYou can still use this one."
                }
            }

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: root.fromFiles && (root.path === "" || root.importNote !== "" || root.importing)
                wrapMode: Text.Wrap
                font.pixelSize: Math.round(12 * fonts.scale)
                color: root.muted
                text: root.importing ? "Copying the folder…"
                      : root.importNote !== "" ? root.importNote
                      : "A folder in iCloud Drive, OneDrive or anywhere else in Files: tap From Files. We (Streamline) keeps a copy of it here; pick the folder again to bring the copy up to date."
            }

            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true
                visible: root.path !== ""
                wrapMode: Text.Wrap
                font.pixelSize: Math.round(12 * fonts.scale)
                color: root.songs > 0 ? settings.accent : root.muted
                readonly property string what: root.docs ? "documents" : "songs"
                text: root.songs > 0 ? root.songs + " " + what + " directly in this folder. Folders inside it are included too."
                                     : "No " + what + " directly in this folder. Folders inside it are included too."
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Btn { visible: root.fromFiles; Layout.fillWidth: true; label: "From Files…"; enabled: !root.importing
                      onClicked: { root.importNote = ""; root.importing = true; pods.importFolder() } }
                Btn { Layout.fillWidth: true; label: "Use this folder"; enabled: root.path !== ""; onClicked: root.chosen(root.path) }
                Btn { Layout.preferredWidth: 110; primary: false; label: "Cancel"; onClicked: root.cancelled() }
            }
        }
    }
}
