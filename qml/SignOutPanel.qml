import QtQuick

// Signing out, and what happens to your things on this device: kept for when you sign in again, or removed.
Item {
    id: root
    property bool open: false
    // for CI's pictures only (--screenshot with startPanel=signout or startPanel=signout-stuck)
    readonly property bool demo: settings.screenshot === true && String(settings.startPanel).indexOf("signout") === 0
    readonly property string unsaved: account.leaveUnsaved !== "" ? account.leaveUnsaved
        : demo && settings.startPanel === "signout-stuck" ? "3 to-dos and 1 note" : ""
    readonly property string device: settings.mobile ? "this phone" : "this computer"
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    readonly property bool themed: settings.solid
    visible: (open && account.signedIn) || demo
    function close() {
        if (account.leaving || account.leaveUnsaved !== "") account.stay()
        open = false
    }
    Connections { target: account; function onChanged() { if (!account.signedIn) root.open = false } }

    Rectangle { anchors.fill: parent; color: root.themed ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(1, 1, 1, 0.45) }
    MouseArea { anchors.fill: parent; onClicked: root.close() }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(440, root.width - 24)
        height: col.implicitHeight + 56
        color: root.themed ? (settings.round ? settings.surface : settings.ground) : Qt.rgba(1, 1, 1, 0.95)
        radius: settings.round ? 22 : 0
        border.width: root.themed ? 1 : 0
        border.color: settings.boxLine
        Accessible.role: Accessible.Dialog
        Accessible.name: title.text
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            x: 22; y: 28
            width: parent.width - 44
            spacing: 14
            Text {
                id: title
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap
                text: root.unsaved !== "" ? "Not everything is saved yet" : "Sign out?"
                font.pixelSize: Math.round(20 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
            }

            // ---- the choice
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.unsaved === ""
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(14 * fonts.scale); color: root.pri
                text: "Your to-dos, notes, playlists, points and play history are hidden on " + root.device + ", and come back when you sign in again."
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.unsaved === ""
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                text: "Is it shared, or not yours? Remove your data too. It's saved to your account first. Flashcards, pods and music servers are only kept on " + root.device + ", so those stay."
            }
            Column {
                visible: root.unsaved === ""
                width: parent.width
                spacing: 10
                Btn { width: parent.width; large: true; enabled: !account.leaving; label: "Sign out"; onClicked: account.signOut() }
                Btn { width: parent.width; large: true; primary: false; enabled: !account.leaving
                      label: account.leaving ? "Saving your latest changes…" : "Sign out and remove my data"; onClicked: account.signOut(true) }
                Btn { width: parent.width; large: true; primary: false; label: "Cancel"; onClicked: root.close() }
            }

            // ---- some of it couldn't be saved
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.unsaved !== ""
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(14 * fonts.scale); color: root.pri
                text: "Not in your account yet: " + root.unsaved + ". Nothing has been removed, and you're still signed in."
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.unsaved !== ""
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                text: "Check your connection and try again. If you remove your data now, whatever isn't saved is gone for good."
            }
            Column {
                visible: root.unsaved !== ""
                width: parent.width
                spacing: 10
                Btn { width: parent.width; large: true; label: "Try again"; onClicked: account.signOut(true) }
                Btn { width: parent.width; large: true; primary: false; label: "Stay signed in"; onClicked: root.close() }
                Btn { width: parent.width; large: true; primary: false; label: "Remove it anyway"; onClicked: account.forgetAnyway() }
            }
        }
    }
}
