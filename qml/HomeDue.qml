import QtQuick

// Home's "Due soon": the next few to-dos with a date, soonest first, each with its flame, steam or gas.
// Tapping one opens it on the To-dos page; "See all" opens the page.
Column {
    id: root
    signal openTodo(string id)
    readonly property var items: {
        todos.revision
        return visible ? todos.open("all", "due", "", "").filter(function(t) { return t.due !== "" }).slice(0, 3) : []
    }
    function heat(p) { return p === 3 ? "flame" : p === 2 ? "steam" : p === 1 ? "gas" : "" }
    function heatColor(p) { return p === 3 ? "#ff5a1f" : p === 2 ? "#f0a030" : "#5fa8e0" }
    visible: items.length > 0
    spacing: 0

    HomeHeading {
        width: root.width
        text: "DUE SOON"
        link: "See all"
        onActivated: root.openTodo("")
    }
    Repeater {
        model: root.items
        Item {
            id: row
            required property var modelData
            width: root.width
            height: 54
            Accessible.role: Accessible.Button
            Accessible.name: modelData.title + ", " + modelData.dueLabel
            Accessible.onPressAction: root.openTodo(modelData.id)
            Rectangle { width: parent.width; height: 1; color: settings.ink; opacity: 0.1 }
            Icon {
                id: heatIcon
                anchors.verticalCenter: parent.verticalCenter
                size: 20
                name: root.heat(row.modelData.priority) || "clock"
                color: root.heat(row.modelData.priority) ? root.heatColor(row.modelData.priority) : settings.inkSoft
            }
            Column {
                anchors { left: heatIcon.right; leftMargin: 12; right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 3
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    text: row.modelData.title
                    font.pixelSize: Math.round(13.5 * fonts.scale)
                    font.weight: Font.Bold
                    color: settings.ink
                }
                Row {
                    spacing: 6
                    Rectangle { width: 8; height: 8; radius: 4; color: row.modelData.hex || settings.inkSoft; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        text: (row.modelData.list ? row.modelData.list + " · " : "") + row.modelData.dueLabel
                        font.pixelSize: Math.round(11.5 * fonts.scale)
                        color: row.modelData.overdue ? "#e5484d" : settings.inkSoft
                    }
                }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openTodo(row.modelData.id) }
        }
    }
}
