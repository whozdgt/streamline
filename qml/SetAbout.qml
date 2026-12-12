import QtQuick
import QtQuick.Layouts

// Settings › About: the version and updates.
ColumnLayout {
    id: root
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    property var panel                      // the SettingsPanel, for its signals

    spacing: 0

    RowLayout {         // the app's icon and name
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 18
        spacing: 14
        Image {         // Midnight's rounded corners, Classic's square ones
            source: settings.round ? "qrc:/brand/musicplayer-rounded-128.png" : "qrc:/brand/musicplayer-128.png"
            Layout.preferredWidth: 56; Layout.preferredHeight: 56
            sourceSize: Qt.size(128, 128)
            smooth: true
            Accessible.ignored: true
        }
        ColumnLayout {
            spacing: 2
            Text { font.family: fonts.family; textFormat: Text.PlainText; text: "Streamline"; font.pixelSize: Math.round(18 * fonts.scale); font.weight: Font.Black; color: root.pri }
            Text { font.family: fonts.family; textFormat: Text.PlainText; text: "Version " + updater.current; font.pixelSize: Math.round(12 * fonts.scale); color: root.muted }
        }
    }

    SetGroup {
        title: "Updates"
        section: "About"
        ValueRow {
            label: "Version"
            keywords: "about version build release"
            value: "Streamline " + updater.current
        }
        ToggleRow {
            available: !updater.store              // a Play Store or App Store build is updated by the store
            label: "Check for updates on start"
            note: settings.mobile ? "Asks GitHub for a newer build, at most once an hour" : "Asks GitHub for a newer build, at most twice a day"
            keywords: "update upgrade github automatic"
            checked: settings.autoUpdateCheck
            onToggled: settings.autoUpdateCheck = !settings.autoUpdateCheck
        }
        SetBlock {
            available: !updater.store
            label: "Check now"
            keywords: "update upgrade install check now restart release page"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: updater.status !== ""
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: updater.status
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Btn { large: true; label: updater.checking ? "Checking…" : "Check now"; primary: false; enabled: !updater.checking && !updater.installing; onClicked: updater.check(true) }
                Btn {
                    visible: updater.available && updater.canInstall && !updater.installed
                    large: true
                    label: updater.installing ? "Updating…" : "Update now"
                    enabled: !updater.installing
                    onClicked: updater.install()
                }
                Btn { visible: updater.installed; large: true; label: "Restart"; onClicked: updater.restart() }
                Btn { visible: updater.available && !updater.canInstall; large: true; label: "Open release page"; primary: false; onClicked: updater.openReleasePage() }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: updater.available && !updater.canInstall
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: !updater.configured ? "This build isn't linked to a release page yet."
                    : Qt.platform.os === "windows" ? "Download the new installer from the release page and run it. Your settings and library stay as they are."
                    : updater.packaged ? "Download the new package from the release page and install it with pacman."
                    : "To update from inside the app, install it once with ./update.sh --here from the project folder."
            }
            Rectangle {
                visible: updater.installing && updater.packaged && updater.progress > 0
                Layout.fillWidth: true; Layout.preferredHeight: 4; color: Qt.rgba(root.pri.r, root.pri.g, root.pri.b, 0.2)
                Rectangle { width: parent.width * updater.progress; height: parent.height; color: settings.accent }
            }
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                visible: updater.installing && !updater.packaged
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "The new version is built on this computer at low priority, so music keeps playing. This can take a few minutes."
            }
        }
    }

    SetGroup {
        title: "Help"
        section: "About"
        SetBlock {
            label: "Tutorial"
            keywords: "tutorial help guide explain tips how pods spec flashcards record recovery"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "What the less obvious parts of Streamline do: pods, the spec finder, the AI models, flashcards and more."
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Btn { large: true; primary: false; label: "Open the tutorial"; onClicked: if (root.panel) root.panel.tutorialRequested() }
            }
        }
    }

    SetGroup {
        title: "Privacy"
        section: "About"
        SetBlock {
            label: "Privacy policy and terms"
            keywords: "privacy policy terms data delete account legal"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "No ads, no tracking. Your music stays on your device; an account is optional."
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Btn { large: true; primary: false; label: "Privacy policy"; onClicked: Qt.openUrlExternally("https://whozdgt.github.io/streamline/privacy.html") }
                Btn { large: true; primary: false; label: "Terms"; onClicked: Qt.openUrlExternally("https://whozdgt.github.io/streamline/terms.html") }
            }
        }
    }

    SetGroup {
        visible: !updater.store
        title: "What's new"
        section: "About"
        SetBlock {
            available: updater.notes !== ""
            label: "What's new"
            keywords: "release notes changes changelog"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.pri
                text: updater.notes
            }
        }
        SetBlock {      // always there, so notes cleared by accident can still be read
            label: "Every update"
            keywords: "release notes changes changelog history versions footnotes"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "The notes for every version of Streamline, newest first."
            }
            Flow {
                Layout.fillWidth: true
                Btn { large: true; primary: false; label: "Read all update notes"; onClicked: Qt.openUrlExternally("https://github.com/whozdgt/streamline/blob/main/CHANGES.md") }
            }
        }
    }
}
