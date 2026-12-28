import QtQuick

// Just signed in, and this device holds things made while signed out. On a shared phone or computer they could be
// someone else's, so they only join the account when you say they're yours (Account::joinHere).
Item {
    id: root
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    readonly property bool themed: settings.solid
    // for CI's pictures only (--screenshot with startPanel=join): a made-up offer
    readonly property bool demo: settings.screenshot === true && settings.startPanel === "join"
    readonly property string what: account.joinOffer !== "" ? account.joinOffer : demo ? "2 playlists, 3 to-dos and 1 note" : ""
    visible: what !== "" && account.recoveryCode === "" && !account.recoveryPending        // a new recovery code comes first

    Rectangle { anchors.fill: parent; color: root.themed ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(1, 1, 1, 0.45) }
    MouseArea { anchors.fill: parent }       // not closed by a tap outside: it's asked once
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
                text: "Is this yours?"
                font.pixelSize: Math.round(20 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(14 * fonts.scale); color: root.pri
                text: (settings.mobile ? "This phone" : "This computer") + " has " + root.what + " from while nobody was signed in."
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                text: "If it's yours, add it and you'll have it on all your devices. If it's someone else's, leave it: it stays here, and shows again when you sign out."
            }
            Column {
                width: parent.width
                spacing: 10
                Btn { width: parent.width; large: true; label: "Add to my account"; onClicked: account.joinHere(true) }
                Btn { width: parent.width; large: true; primary: false; label: "Leave it here"; onClicked: account.joinHere(false) }
            }
        }
    }
}
