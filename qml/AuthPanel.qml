import QtQuick

Item {
    id: root
    property bool creating: false
    property bool resetting: false          // "Forgot your password?": username, recovery code and a new password
    signal closeRequested()
    readonly property color pri: settings.ink
    readonly property bool themed: settings.solid                 // phones, or frosted glass switched off: use the chosen colours
    readonly property color hint: themed ? Qt.rgba(pri.r, pri.g, pri.b, 0.5) : Qt.rgba(0, 0, 0, 0.5)
    readonly property color fieldFill: themed ? settings.boxFill : Qt.rgba(1, 1, 1, 0.85)
    readonly property color fieldLine: themed ? settings.boxLine : Qt.rgba(0, 0, 0, 0.2)
    function submit() {
        if (resetting) account.resetPassword(userIn.text, codeIn.text, passIn.text)
        else if (creating) account.signUp(userIn.text, passIn.text)
        else account.signIn(userIn.text, passIn.text)
    }
    onVisibleChanged: if (visible) { account.clearMessage(); userIn.text = ""; passIn.text = ""; codeIn.text = ""; resetting = false; userIn.forceActiveFocus() }
    Connections { target: account; function onChanged() { if (account.signedIn) root.closeRequested() } }

    Rectangle { anchors.fill: parent; color: root.themed ? Qt.rgba(0, 0, 0, 0.5) : Qt.rgba(1, 1, 1, 0.35) }
    MouseArea { anchors.fill: parent; onClicked: root.closeRequested() }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(420, root.width - 24)
        height: col.implicitHeight + 56
        color: root.themed ? (settings.round ? settings.surface : settings.ground) : Qt.rgba(1, 1, 1, 0.93); radius: settings.round ? 22 : 0
        border.width: root.themed ? 1 : 0
        border.color: settings.boxLine
        MouseArea { anchors.fill: parent }
        Column {
            id: col
            x: 20; y: 28
            width: parent.width - 40
            spacing: 12
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.resetting
                width: parent.width; wrapMode: Text.Wrap
                text: "Reset your password"
                font.pixelSize: Math.round(18 * fonts.scale); font.weight: Font.DemiBold; color: root.pri
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: root.resetting
                width: parent.width; wrapMode: Text.Wrap; lineHeight: 1.35
                font.pixelSize: Math.round(12 * fonts.scale); color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
                text: "Use the recovery code you saved when you made your account (or last made on your profile page). You'll be signed out on your other devices, and get a new code."
            }
            Row {
                visible: !root.resetting
                width: parent.width
                Repeater {
                    model: [{ t: "Sign in", c: false }, { t: "Create account", c: true }]
                    Rectangle {
                        required property var modelData
                        width: parent.width / 2; height: 40; color: "transparent"
                        Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; text: parent.modelData.t; font.pixelSize: Math.round(14 * fonts.scale); font.weight: root.creating === parent.modelData.c ? Font.DemiBold : Font.Normal; color: root.pri }
                        Rectangle {
                            anchors.bottom: parent.bottom; width: parent.width
                            height: root.creating === parent.modelData.c ? 3 : 1
                            color: root.creating === parent.modelData.c ? settings.accent : (root.themed ? settings.boxLine : Qt.rgba(0, 0, 0, 0.15))
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.creating = parent.modelData.c }
                    }
                }
            }
            Rectangle {
                width: parent.width; height: 44; color: root.fieldFill; border.width: 1; border.color: root.fieldLine
                Text { font.family: fonts.family; textFormat: Text.PlainText; visible: userIn.text.length === 0; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "Username"; font.pixelSize: Math.round(14 * fonts.scale); color: root.hint }
                TextInput {
                    font.family: fonts.family
                    id: userIn
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri; clip: true; maximumLength: 20
                    onAccepted: root.resetting ? codeIn.forceActiveFocus() : passIn.forceActiveFocus()
                }
            }
            Rectangle {
                visible: root.resetting
                width: parent.width; height: 44; color: root.fieldFill; border.width: 1; border.color: root.fieldLine
                Text { font.family: fonts.family; textFormat: Text.PlainText; visible: codeIn.text.length === 0; x: 14; anchors.verticalCenter: parent.verticalCenter; text: "Recovery code (XXXX-XXXX-XXXX-XXXX)"; font.pixelSize: Math.round(14 * fonts.scale); color: root.hint }
                TextInput {
                    font.family: fonts.family
                    id: codeIn
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri; clip: true; maximumLength: 40
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                    onAccepted: passIn.forceActiveFocus()
                }
            }
            Rectangle {
                width: parent.width; height: 44; color: root.fieldFill; border.width: 1; border.color: root.fieldLine
                Text { font.family: fonts.family; textFormat: Text.PlainText; visible: passIn.text.length === 0; x: 14; anchors.verticalCenter: parent.verticalCenter; text: root.resetting ? "New password (8 characters or more)" : "Password"; font.pixelSize: Math.round(14 * fonts.scale); color: root.hint }
                TextInput {
                    font.family: fonts.family
                    id: passIn
                    anchors { fill: parent; leftMargin: 14; rightMargin: 14 }
                    verticalAlignment: TextInput.AlignVCenter; font.pixelSize: Math.round(14 * fonts.scale); color: root.pri; clip: true
                    echoMode: TextInput.Password
                    onAccepted: root.submit()
                }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: text !== ""
                width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); color: root.pri
                text: account.signedIn ? "" : account.message
            }
            Btn { width: parent.width; label: root.resetting ? "Reset password" : root.creating ? "Create account" : "Sign in"; enabled: !account.busy; onClicked: root.submit() }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: !root.creating
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                text: root.resetting ? "Back to sign in" : "Forgot your password?"
                font.pixelSize: Math.round(13 * fonts.scale); font.underline: true; color: root.pri
                Accessible.role: Accessible.Link
                Accessible.name: text
                MouseArea { anchors { fill: parent; margins: -6 } cursorShape: Qt.PointingHandCursor; onClicked: { root.resetting = !root.resetting; passIn.text = ""; codeIn.text = "" } }
            }
            Btn { visible: !root.resetting; width: parent.width; primary: false; label: "Continue without an account"; onClicked: root.closeRequested() }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Math.round(11 * fonts.scale); lineHeight: 1.4
                color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
                text: "Your music files never leave this " + (settings.mobile ? "phone" : "computer") + ".\nWhen you make an account you get a recovery code: keep it safe, it's the only way to reset a forgotten password."
            }
            Text { font.family: fonts.family;      // the app stores require people to agree to the rules before they can post anything others see
                width: parent.width; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Math.round(11 * fonts.scale); lineHeight: 1.4
                color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.72)
                linkColor: root.pri
                textFormat: Text.StyledText
                text: (root.creating ? "By creating an account you agree to the " : "Using an account means you agree to the ")
                      + "<a href=\"https://whozdgt.github.io/streamline/terms.html\">Terms</a> (no abusive or hateful content) and the "
                      + "<a href=\"https://whozdgt.github.io/streamline/privacy.html\">Privacy policy</a>."
                onLinkActivated: (link) => Qt.openUrlExternally(link)
                HoverHandler { cursorShape: parent.hoveredLink !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor }
            }
        }
    }
}
