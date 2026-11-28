import QtQuick

// Shows a new recovery code once (after signing up, after a reset, or when you make one on your profile page).
// It stays until you say you've saved it: the database only keeps a scrambled copy, so it can't be shown again.
Item {
    id: root
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    readonly property bool themed: settings.solid
    property bool copied: false
    // for CI's pictures only (--screenshot with startPanel=recovery): a made-up code
    readonly property string code: account.recoveryCode !== "" ? account.recoveryCode
        : (settings.screenshot === true && settings.startPanel === "recovery" ? "K7Q2-9XMD-4TRP-WN8C" : "")
    visible: code !== "" || account.recoveryPending
    onVisibleChanged: copied = false

    Rectangle { anchors.fill: parent; color: root.themed ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(1, 1, 1, 0.45) }
    MouseArea { anchors.fill: parent }       // not closed by a tap outside: saving the code matters
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(440, root.width - 24)
        height: col.implicitHeight + 56
        color: root.themed ? (settings.round ? settings.surface : settings.ground) : Qt.rgba(1, 1, 1, 0.95)
        radius: settings.round ? 22 : 0
        border.width: root.themed ? 1 : 0
        border.color: settings.boxLine
        Column {
            id: col
            x: 22; y: 28
            width: parent.width - 44
            spacing: 14
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap
                text: "Your recovery code"
                font.pixelSize: Math.round(20 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: account.recoveryPending
                text: "Making your code…"
                font.pixelSize: Math.round(14 * fonts.scale); color: root.muted
            }
            Rectangle {
                visible: root.code !== ""
                width: parent.width; height: 64
                radius: settings.round ? 12 : 0
                color: root.themed ? settings.boxFill : Qt.rgba(0, 0, 0, 0.05)
                border.width: 1; border.color: settings.accent
                // selectable, so it can be copied by hand too
                TextEdit {
                    id: codeText
                    anchors.centerIn: parent
                    readOnly: true; selectByMouse: true
                    textFormat: TextEdit.PlainText
                    text: root.code
                    font.family: fonts.defaultFamily      // always Streamline's monospaced font: easy to read out
                    font.pixelSize: Math.min(24, (col.width - 24) / 13)
                    font.letterSpacing: 1
                    color: root.pri
                    selectionColor: settings.accent
                    Accessible.role: Accessible.StaticText
                    Accessible.name: "Recovery code " + root.code.split("").join(" ")
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.code !== ""
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(13 * fonts.scale); color: root.pri
                text: "If you ever forget your password, this code is the only way back into "
                      + (account.username ? "@" + account.username : "your account") + ". Write it down or keep it in a password manager. Streamline can't show it to you again."
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.code !== ""
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(12 * fonts.scale); color: root.muted
                text: "It works once: when you use it, you get a new one. Making a new code on your profile page replaces this one. Keep it to yourself; anyone with it and your username can change your password."
            }
            Flow {
                visible: root.code !== ""
                width: parent.width
                spacing: 10
                Btn {
                    primary: false
                    label: root.copied ? "Copied" : "Copy"
                    onClicked: { codeText.selectAll(); codeText.copy(); codeText.deselect(); root.copied = true }
                }
                Btn { label: "I've saved it"; onClicked: account.dismissRecoveryCode() }
            }
        }
    }
}
