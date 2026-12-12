import QtQuick
import QtQuick.Layouts

// Settings › To-dos: reminders on the phone, and how to add the home-screen widgets.
ColumnLayout {
    id: root
    readonly property color pri: settings.ink
    readonly property color muted: Qt.rgba(pri.r, pri.g, pri.b, 0.72)
    spacing: 0

    // "‹ 07:30 ›": earlier or later by a quarter of an hour
    component TimeStep: Row {
        id: ts
        property string key
        readonly property int minutes: Number(settings[key])
        spacing: 2
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        Accessible.name: "Time " + reminders.timeLabel(minutes)
        function move(d) { settings[key] = ((minutes + d) % 1440 + 1440) % 1440 }
        Repeater {
            model: [{ t: "‹", d: -15, n: "Earlier" }, { t: "", d: 0, n: "" }, { t: "›", d: 15, n: "Later" }]
            Item {
                required property var modelData
                width: modelData.d === 0 ? timeText.implicitWidth + 8 : (settings.mobile ? 40 : 30)
                height: settings.mobile ? 44 : 34
                Text {
                    id: timeText
                    anchors.centerIn: parent
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    text: parent.modelData.d === 0 ? reminders.timeLabel(ts.minutes) : parent.modelData.t
                    font.pixelSize: Math.round((parent.modelData.d === 0 ? 14 : 20) * fonts.scale)
                    font.weight: parent.modelData.d === 0 ? Font.DemiBold : Font.Normal
                    color: root.pri
                }
                Accessible.role: Accessible.Button
                Accessible.name: modelData.n
                Accessible.onPressAction: if (modelData.d !== 0) ts.move(modelData.d)
                MouseArea {
                    enabled: parent.modelData.d !== 0
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ts.move(parent.modelData.d)
                }
            }
        }
    }

    // "At   ‹ 07:30 ›" on a row of its own under its switch
    component TimeRow: Item {
        property string key
        Layout.fillWidth: true
        implicitHeight: settings.mobile ? 48 : 40
        Text {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            font.family: fonts.family
            textFormat: Text.PlainText
            text: "At"
            font.pixelSize: Math.round(13 * fonts.scale)
            color: root.muted
        }
        TimeStep { key: parent.key; anchors.right: parent.right; anchors.rightMargin: -6 }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: root.pri; opacity: 0.08 }
    }

    SetGroup {
        first: true
        title: "Reminders"
        section: "To-dos"
        SetBlock {
            visible: !reminders.supported
            label: "Phones only"
            keywords: "reminders notifications phone android"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "Reminders and the home-screen widgets are part of Streamline on Android. Set them up there, your to-dos sync when you're signed in."
            }
        }
        ToggleRow {
            visible: reminders.supported
            label: "Morning summary!"
            note: "What's due today, and anything overdue"
            keepNote: true
            keywords: "reminder notification morning due today overdue assignments"
            checked: settings.remindMorning
            onToggled: { settings.remindMorning = !settings.remindMorning; if (settings.remindMorning && !reminders.allowed) reminders.ask() }
        }
        TimeRow { visible: reminders.supported && settings.remindMorning; key: "remindMorningAt" }
        ToggleRow {
            visible: reminders.supported
            label: "The day before"
            note: "What's due tomorrow"
            keepNote: true
            keywords: "reminder notification evening tomorrow due assignments"
            checked: settings.remindEvening
            onToggled: { settings.remindEvening = !settings.remindEvening; if (settings.remindEvening && !reminders.allowed) reminders.ask() }
        }
        TimeRow { visible: reminders.supported && settings.remindEvening; key: "remindEveningAt" }
        SetBlock {
            visible: reminders.supported && !reminders.allowed && (settings.remindMorning || settings.remindEvening)
            label: "Notifications are off"
            keywords: "notifications allow permission blocked"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "Android isn't letting us show notifications, so the reminders can't appear. If the button does nothing, allow them in Android's Settings.  (› Apps › Streamline › Notifications)"
            }
            Flow { Layout.fillWidth: true; Btn { large: true; label: "Allow notifications?"; onClicked: reminders.ask() } }
        }
        SetBlock {
            visible: reminders.supported
            label: "See one now"
            keywords: "test sample reminder notification preview"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "Shows the morning summary straight away, with your to-dos as they are now."
            }
            Flow { Layout.fillWidth: true; Btn { large: true; primary: false; label: "Send a sample reminder"; onClicked: reminders.sample() } }
        }
        SetBlock {
            visible: reminders.supported
            label: "Make sure they arrive"
            keywords: "time late delay battery autostart background not arriving missing"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: reminders.batteryRestricted
                      ? "Your phone's battery saving can hold reminders back or drop them. Let Streamline run in the background so they come on time."
                        + (reminders.hasAutostart ? " On this phone, turn on Autostart for Streamline too." : "")
                      : reminders.hasAutostart
                        ? "Battery saving won't hold them back. On this phone, also turn on Autostart for Streamline so they still come after a restart."
                        : "All set: reminders come on time, even while Streamline is closed. They only come when something is due."
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Btn { visible: reminders.batteryRestricted; large: true; label: "Let it run in the background"; onClicked: reminders.askBattery() }
                Btn { visible: reminders.hasAutostart; large: true; primary: !reminders.batteryRestricted; label: "Turn on Autostart"; onClicked: reminders.askAutostart() }
            }
        }
    }

    SetGroup {
        title: "Points"
        section: "To-dos"
        ToggleRow {
            label: "Points, streak and badges"
            note: "Earned for finishing to-dos early and for studying flashcards; finishing late costs a few"
            keepNote: true
            keywords: "points score level streak badges reward rewards"
            checked: settings.pointsOn !== false
            onToggled: settings.pointsOn = settings.pointsOn === false
        }
    }

    SetGroup {
        visible: reminders.supported
        title: "Widgets"
        section: "To-dos"
        SetBlock {
            label: "On your home screen"
            keywords: "widget home screen todos now playing music"
            Text {
                font.family: fonts.family
                textFormat: Text.PlainText
                Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Math.round(12 * fonts.scale); lineHeight: 1.3; color: root.muted
                text: "Press and hold an empty space on your home screen, tap Widgets, then find Streamline. There are two: To-dos (your next to-dos; tap the circle to tick one off) and Now playing (the song, with play, pause and skip)."
            }
        }
    }
}
