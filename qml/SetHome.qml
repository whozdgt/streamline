import QtQuick
import QtQuick.Layouts

// Settings › Home: which sections the Home page shows, in what order, and the listening history behind "top artists".
ColumnLayout {
    id: root
    property var panel
    readonly property var lay: panel ? panel.layout : null
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)

    spacing: 0

    SetGroup {
        first: true
        title: "Sections"
        section: "Home"
        SetBlock {
            label: "Home page layout"
            keywords: "home page layout sections order arrows"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                visible: settings.tutorialSeen !== true
                text: "Choose the layout of your home screen."
            }
            TipCard {      // shown once
                Layout.fillWidth: true
                Layout.topMargin: 6
                visible: !settings.tipHome && settings.tutorialSeen !== true && (settings.screenshot !== true || settings.startPanel === "tips")
                title: "Arrange your home screen"
                body: "Turn a section on or off with its switch, and move it up or down with the arrows. Changes show straight away."
                onDismissed: settings.tipHome = true
            }
        }
        Repeater {
            model: root.lay ? root.lay.listed : []
            ToggleRow {
                id: hrow
                required property string modelData
                required property int index
                label: root.lay.titles[modelData]
                keywords: "home page section " + root.lay.notes[modelData]
                checked: root.lay.isOn(modelData)
                onToggled: root.lay.toggle(modelData)
                IconButton {
                    name: "up"; box: hrow.touch ? 44 : 36; iconSize: 18
                    enabled: hrow.index > 0; opacity: enabled ? 1 : 0.3
                    onClicked: root.lay.move(hrow.modelData, -1)
                }
                IconButton {
                    name: "down"; box: hrow.touch ? 44 : 36; iconSize: 18
                    enabled: hrow.index < root.lay.listed.length - 1; opacity: enabled ? 1 : 0.3
                    onClicked: root.lay.move(hrow.modelData, 1)
                }
            }
        }
        SetBlock {
            label: "Home page layout"
            keywords: "home page layout reset default friends sign in"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: !account.signedIn && settings.tutorialSeen !== true
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "Your friends and follow requests join this list once you sign in."
            }
            Btn {
                Layout.topMargin: 4
                large: true
                label: "Reset to the default layout"
                primary: false
                enabled: settings.homeCustom
                onClicked: root.lay.reset()
            }
        }
    }

    SetGroup {
        title: "Listening history"
        section: "Home"
        SetBlock {
            label: "Listening history"
            keywords: "listening history top artists plays forget wipe privacy"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: settings.tutorialSeen === true ? stats.total + (stats.total === 1 ? " play" : " plays") + " counted so far."
                    : (account.signedIn && stats.syncOn && !stats.needsSetup
                       ? "Your top artists come from what you play on all your devices. Your account keeps how many times you played each artist, by day for the last four weeks and in total before that; never song titles or times of day. Who else can see them is on your profile page. "
                       : "Your top artists come from what you play. It is counted and kept on this device only. ")
                      + stats.total + (stats.total === 1 ? " play" : " plays") + " counted so far."
                      + (account.signedIn && stats.syncOn && !stats.needsSetup ? " Forgetting it clears it on all your devices." : "")
            }
            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 8
                Btn {
                    large: true
                    label: root.panel && root.panel.confirmForget ? "Yes, forget it" : "Forget my listening history"
                    primary: false
                    enabled: stats.total > 0
                    onClicked: { if (root.panel.confirmForget) { stats.clear(); root.panel.confirmForget = false } else root.panel.confirmForget = true }
                }
                Btn { visible: root.panel && root.panel.confirmForget; large: true; label: "Keep it"; primary: false; onClicked: root.panel.confirmForget = false }
            }
        }
    }
}
