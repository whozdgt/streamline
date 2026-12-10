import QtQuick

// A compact choice: its name, what's chosen and an arrow in one box; tap it to unfold the options underneath.
// options: [{ k, t, sub?, icon?, iconColor?, dot? }] (sub: a smaller second line); picked(k) when one is tapped.
Column {
    id: dd
    property string key
    property string label
    property string value
    property string valueIcon: ""
    property color valueIconColor: settings.ink
    property string dot: ""
    property var options: []        // [{ k, t, icon, iconColor, dot }]
    property var current
    signal picked(var k)
    // the page that holds it, with an openDrop property, so that opening one closes the others; or none
    property var owner: null
    property bool ownOpen: false
    readonly property bool isOpen: owner ? owner.openDrop === key : ownOpen
    function toggle() { if (owner) owner.openDrop = isOpen ? "" : key; else ownOpen = !ownOpen }
    function close() { if (owner) { if (owner.openDrop === key) owner.openDrop = "" } else ownOpen = false }
    width: parent ? parent.width : 0
    spacing: 4
    Rectangle {
        width: parent.width
        height: 46
        radius: settings.round ? 12 : 0
        color: ddMa.containsMouse ? settings.boxHover : settings.boxFill
        border.width: settings.round ? 0 : 1
        border.color: settings.boxLine
        Accessible.role: Accessible.ComboBox
        Accessible.name: dd.label + ": " + dd.value
        Accessible.onPressAction: dd.toggle()
        Text {
            id: ddLabel
            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
            font.family: fonts.family
            textFormat: Text.PlainText
            text: dd.label
            font.pixelSize: Math.round(13 * fonts.scale)
            color: settings.inkSoft
        }
        Row {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            spacing: 8
            Rectangle { visible: dd.dot !== ""; width: 10; height: 10; radius: 5; color: dd.dot || "transparent"; anchors.verticalCenter: parent.verticalCenter }
            Icon { visible: dd.valueIcon !== ""; name: dd.valueIcon; size: 18; color: dd.valueIconColor; anchors.verticalCenter: parent.verticalCenter }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                // a long choice is cut short rather than running into the name
                width: Math.min(implicitWidth, dd.width - ddLabel.implicitWidth - 14 - 12 - 26 - 16 - (dd.dot !== "" ? 18 : 0) - (dd.valueIcon !== "" ? 26 : 0))
                elide: Text.ElideRight
                font.family: fonts.family
                textFormat: Text.PlainText
                text: dd.value
                font.pixelSize: Math.round(14 * fonts.scale)
                font.weight: Font.DemiBold
                color: settings.ink
            }
            Icon {
                name: "down"; size: 18; color: settings.inkSoft
                anchors.verticalCenter: parent.verticalCenter
                rotation: dd.isOpen ? 180 : 0
                Behavior on rotation { NumberAnimation { duration: 160 } }
            }
        }
        MouseArea { id: ddMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: dd.toggle() }
    }
    Rectangle {
        visible: dd.isOpen
        width: parent.width
        height: optCol.implicitHeight + 8
        radius: settings.round ? 12 : 0
        color: settings.boxFill
        border.width: 1
        border.color: settings.boxLine
        Column {
            id: optCol
            y: 4
            width: parent.width
            Repeater {
                model: dd.options
                Rectangle {
                    id: opt
                    required property var modelData
                    readonly property bool chosen: dd.current === modelData.k
                    width: optCol.width
                    height: opt.modelData.sub ? Math.max(54, subText.implicitHeight + 34) : 42
                    color: optMa.containsMouse ? settings.boxHover : "transparent"
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.t
                    Accessible.checked: chosen
                    Accessible.onPressAction: { dd.picked(opt.modelData.k); dd.close() }
                    Row {
                        anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                        spacing: 10
                        Rectangle { visible: !!opt.modelData.dot; width: 10; height: 10; radius: 5; color: opt.modelData.dot || "transparent"; anchors.verticalCenter: parent.verticalCenter }
                        Icon { visible: !!opt.modelData.icon; name: opt.modelData.icon || ""; size: 18; color: opt.modelData.iconColor || settings.ink; anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                text: opt.modelData.t
                                font.pixelSize: Math.round(14 * fonts.scale)
                                font.weight: opt.chosen ? Font.DemiBold : Font.Normal
                                color: settings.ink
                            }
                            Text {          // an optional line saying what the choice does
                                id: subText
                                visible: !!opt.modelData.sub
                                width: opt.width - 70
                                wrapMode: Text.Wrap
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                text: opt.modelData.sub || ""
                                font.pixelSize: Math.round(11 * fonts.scale)
                                color: settings.inkSoft
                            }
                        }
                    }
                    Text {
                        visible: opt.chosen
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        text: "✓"
                        font.pixelSize: Math.round(14 * fonts.scale)
                        font.bold: true
                        color: settings.ink
                    }
                    MouseArea { id: optMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { dd.picked(opt.modelData.k); dd.close() } }
                }
            }
        }
    }
}
