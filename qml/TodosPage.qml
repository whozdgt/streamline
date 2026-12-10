import QtQuick

// To-dos, the same list Dayline keeps. Signed in, it syncs with Dayline on your phone.
// Tap the circle to tick a to-do off; tap the rest of the row to edit it.
Item {
    id: root
    property int gutter: 36
    property real bottomMargin: 0
    property alias contentY: flick.contentY
    readonly property alias scrolling: flick.moving       // the person is scrolling it (not a page that changed size)
    signal signInRequested()

    property string filter: "all"          // all | today | doing | overdue | flagged
    property string sort: settings.todoSort || "due"    // due | manual | priority | flag | color | az (remembered)
    onSortChanged: if (settings.todoSort !== sort) settings.todoSort = sort
    property string query: ""
    property string subject: ""            // only this subject's to-dos ("" = every subject)
    property bool showDone: true
    property bool confirmClear: false
    // the editor
    property string editingId: ""
    property string editColor: "amber"
    property bool editFlag: false
    property bool editDoing: false
    property bool dueError: false
    property bool confirmDelete: false
    property string editList: ""
    property int editPriority: -1          // -1: automatic, from the due date
    property int editProgress: 0
    property string editRepeat: ""
    property var editSteps: []             // [{ id, title, done }], saved with the rest
    property var expanded: ({})            // to-do id -> its steps are shown on the row
    property string openDrop: ""           // the editor's drop-down that's open: subject, due, repeat, priority
    property bool newSubject: false        // typing a subject that isn't in the list yet
    property bool pickingDate: false       // typing a date rather than Today / Tomorrow / In a week
    property bool pickingSubjectColour: false
    // a colour for a subject, if one was picked: { "history": "coral" }. Optional; without one, each to-do keeps its own.
    readonly property var subjectColors: { try { return JSON.parse(settings.subjectColors || "{}") } catch (e) { return {} } }
    function subjectColor(name) { return name ? (subjectColors[name.toLowerCase()] || "") : "" }
    function setSubjectColor(name, key) {
        const m = Object.assign({}, subjectColors)
        if (key === "") delete m[name.toLowerCase()]; else m[name.toLowerCase()] = key
        settings.subjectColors = JSON.stringify(m)
        if (key !== "") todos.setListColor(name, key)          // its to-dos take the colour (and keep it if it's taken away)
    }
    function toggleSteps(id) {
        const m = Object.assign({}, expanded)
        if (m[id]) delete m[id]; else m[id] = true
        expanded = m
    }
    function priorityIcon(p) { return p === 3 ? "flame" : p === 2 ? "steam" : p === 1 ? "gas" : "" }

    readonly property var filters: [{ k: "all", t: "All" }, { k: "today", t: "Today" }, { k: "doing", t: "In progress" }, { k: "overdue", t: "Overdue" }, { k: "flagged", t: "Flagged" }]
    readonly property var sorts: [{ k: "due", t: "Due date" }, { k: "manual", t: "Newest first" }, { k: "priority", t: "Priority" }, { k: "flag", t: "Flagged first" }, { k: "color", t: "Colour" }, { k: "az", t: "A to Z" }]
    readonly property var openList: { todos.revision; return todos.open(filter, sort, query, "", subject) }
    readonly property var doneList: { todos.revision; return todos.done(filter, query, "", subject) }
    readonly property var subjects: { todos.revision; return todos.lists() }
    readonly property var priorities: [{ k: 0, t: "None" }, { k: 1, t: "Low" }, { k: 2, t: "Medium" }, { k: 3, t: "High" }]
    readonly property var repeats: [{ k: "", t: "Never" }, { k: "daily", t: "Every day" }, { k: "weekdays", t: "Every weekday" },
                                    { k: "weekly", t: "Every week" }, { k: "monthly", t: "Every month" }]
    readonly property var stepsDoneCount: editSteps.filter(function(x) { return x.done }).length
    function hexOf(key) { for (const c of palette) if (c.key === key) return c.hex; return "#9AA0AE" }
    function priorityColor(p) { return p === 3 ? "#ff5a1f" : p === 2 ? "#f0a030" : "#5fa8e0" }
    readonly property var palette: todos.colors()
    readonly property color warn: "#e5484d"

    onVisibleChanged: if (visible) todos.refresh()
    // CI pictures: --set startTodo=<id> opens that to-do's editor, --set startTodoSubject=Maths picks a subject
    Component.onCompleted: {
        if (settings.startTodoSubject) subject = settings.startTodoSubject
        if (settings.startTodoColour) pickingSubjectColour = true
        if (settings.startTodoExpand) { const m = {}; m[settings.startTodoExpand] = true; expanded = m }
        if (settings.startTodo) Qt.callLater(function() {
            root.openEditor(settings.startTodo)
            if (settings.startTodoDrop) root.openDrop = settings.startTodoDrop
            if (settings.startTodoScroll) flick.contentY = Number(settings.startTodoScroll)
        })
    }

    function sortName() {
        for (let i = 0; i < sorts.length; ++i) if (sorts[i].k === sort) return sorts[i].t
        return sorts[0].t
    }
    function nextSort() {
        for (let i = 0; i < sorts.length; ++i) if (sorts[i].k === sort) { sort = sorts[(i + 1) % sorts.length].k; return }
        sort = "due"
    }
    function emptyText() {
        if (query.trim() !== "") return "No to-dos match “" + query.trim() + "”."
        if (subject !== "" && filter === "all") return "Nothing open in " + subject + "."
        return ({ all: "No to-dos yet. Add your first one above.", today: "Nothing due today.", doing: "Nothing in progress.",
                  overdue: "Nothing overdue.", flagged: "Nothing flagged." })[filter]
    }
    // Back (the phone's key or Escape): close the editor. False when there was nothing to close.
    function goBack() {
        if (editingId !== "") { editingId = ""; return true }
        return false
    }
    function addQuick() {
        if (todos.add(quickField.text, filter, subjectColor(subject), subject) !== "") quickField.clear()
        quickField.focusInput()
    }
    function openEditor(id) {
        const t = todos.item(id)
        if (!t.id) return
        titleField.text = t.title
        notesBox.text = t.notes
        dueField.text = t.due
        editColor = t.color; editFlag = t.flag; editDoing = t.doing
        editList = t.list; listField.text = t.list
        openDrop = ""; newSubject = false
        pickingDate = t.due !== "" && [todos.dayFromToday(0), todos.dayFromToday(1), todos.dayFromToday(7)].indexOf(t.due) < 0
        editPriority = t.priorityAuto ? -1 : t.priority; editProgress = t.ownProgress; editRepeat = t.repeat
        editSteps = t.steps.map(function(x) { return { id: x.id, title: x.title, done: x.done } })
        stepField.clear()
        dueError = false; confirmDelete = false
        editingId = id
        flick.contentY = 0
    }
    function saveEdit() {
        const due = dueField.text.trim()
        if (due !== "" && !todos.validDate(due)) { dueError = true; dueField.focusInput(); return }
        if (titleField.text.trim() === "") { titleField.focusInput(); return }
        if (stepField.text.trim() !== "") addStep()            // a step typed but not yet added still counts
        // the first date set: ask (once) whether reminders may show, on a phone that needs asking
        if (due !== "" && reminders.supported && !reminders.allowed && settings.askedNotify !== true) { settings.askedNotify = true; reminders.ask() }
        todos.update(editingId, { title: titleField.text, notes: notesBox.text, due: due, color: editColor, flag: editFlag,
                                  doing: editDoing, list: listField.text, priority: editPriority, progress: editProgress,
                                  repeat: editRepeat, steps: editSteps })
        editingId = ""
    }
    function addStep() {
        const t = stepField.text.trim()
        if (t === "" || editSteps.length >= 50) return
        editSteps = editSteps.concat([{ id: todos.newStepId(), title: t, done: false }])
        stepField.clear()
        stepField.focusInput()
    }
    function tickStep(i) {
        const a = editSteps.slice()
        a[i] = { id: a[i].id, title: a[i].title, done: !a[i].done }
        editSteps = a
    }
    function dropStep(i) {
        const a = editSteps.slice()
        a.splice(i, 1)
        editSteps = a
    }
    // A sync can delete the to-do being edited (it was deleted on another device): close the editor then.
    Connections {
        target: todos
        function onRevisionChanged() { if (root.editingId !== "" && !todos.item(root.editingId).id) root.editingId = "" }
    }

    component Link: Text {
        font.family: fonts.family
        textFormat: Text.PlainText
        id: link
        signal clicked()
        font.pixelSize: Math.round(13 * fonts.scale)
        color: settings.ink
        MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: link.clicked() }
    }
    component Pill: Rectangle {
        id: pill
        property string label
        property bool selected: false
        signal clicked()
        property string dot: ""               // a subject's colour, when it has one
        implicitWidth: pillRow.implicitWidth + 28
        implicitHeight: 34
        radius: settings.round ? height / 2 : 0
        color: selected ? settings.ink : (pillMa.containsMouse ? settings.boxHover : settings.boxFill)
        border.width: settings.round ? 0 : 1
        border.color: selected ? settings.ink : settings.boxLine
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.checked: selected
        Accessible.onPressAction: pill.clicked()
        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: 7
            Rectangle { visible: pill.dot !== ""; width: 9; height: 9; radius: 4.5; color: pill.dot || "transparent"; anchors.verticalCenter: parent.verticalCenter }
            Text { font.family: fonts.family; textFormat: Text.PlainText; text: pill.label; font.pixelSize: Math.round(13 * fonts.scale); color: pill.selected ? settings.onInk : settings.ink }
        }
        MouseArea { id: pillMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }
    // How far along a to-do is, under it on the list: drag to set it (in fives). With steps, the steps set it.
    component MiniSlider: Item {
        id: ms
        property string todoId
        property int value: 0
        property color fill: settings.ink
        property bool locked: false
        property int live: value
        property bool dragging: false
        onValueChanged: if (!dragging) live = value
        implicitHeight: 22
        Accessible.role: Accessible.Slider
        Accessible.name: "Progress"
        Accessible.description: live + "%"
        Accessible.onIncreaseAction: if (!locked) todos.setProgress(todoId, Math.min(100, value + 10))
        Accessible.onDecreaseAction: if (!locked) todos.setProgress(todoId, Math.max(0, value - 10))
        Rectangle {
            id: track
            anchors { left: parent.left; right: pct.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
            height: 4
            radius: settings.round ? 2 : 0
            color: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.13)
            Rectangle { width: parent.width * ms.live / 100; height: parent.height; radius: parent.radius; color: ms.fill }
            Rectangle {
                visible: !ms.locked
                width: ms.dragging ? 16 : 13; height: width
                radius: settings.round ? width / 2 : 2
                x: track.width * ms.live / 100 - width / 2
                anchors.verticalCenter: parent.verticalCenter
                color: ms.fill
                border.width: 2
                border.color: settings.boxFill
            }
        }
        Text {
            id: pct
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 38
            horizontalAlignment: Text.AlignRight
            font.family: fonts.family
            textFormat: Text.PlainText
            text: ms.live + "%"
            font.pixelSize: Math.round(11 * fonts.scale)
            color: settings.inkSoft
        }
        MouseArea {
            enabled: !ms.locked
            anchors { fill: track; topMargin: -10; bottomMargin: -10; leftMargin: -8; rightMargin: -8 }
            preventStealing: true                       // a sideways drag sets it rather than scrolling the list
            cursorShape: Qt.PointingHandCursor
            function at(mx) { return Math.round(Math.max(0, Math.min(1, (mx - 8) / track.width)) * 20) * 5 }
            onPressed: (m) => { ms.dragging = true; ms.live = at(m.x) }
            onPositionChanged: (m) => { if (ms.dragging) ms.live = at(m.x) }
            onReleased: { ms.dragging = false; todos.setProgress(ms.todoId, ms.live) }
            onCanceled: { ms.dragging = false; ms.live = ms.value }
        }
    }

    component TodoRow: Rectangle {
        id: tr
        required property var modelData
        readonly property bool hasSteps: modelData.steps.length > 0
        readonly property bool stepsOpen: hasSteps && root.expanded[modelData.id] === true
        width: col.width
        height: Math.max(58, inner.implicitHeight + 24)
        radius: settings.round ? 14 : 0
        color: rowMa.containsMouse ? settings.boxHover : settings.boxFill

        Rectangle {      // the to-do's colour
            x: 0
            width: 4
            height: parent.height - (settings.round ? 22 : 0)
            anchors.verticalCenter: parent.verticalCenter
            radius: settings.round ? 2 : 0
            color: tr.modelData.hex
            opacity: tr.modelData.done ? 0.4 : 1
        }
        MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openEditor(tr.modelData.id) }

        Column {
            id: inner
            anchors { left: parent.left; leftMargin: 18; right: parent.right; rightMargin: 16; top: parent.top; topMargin: 12 }
            spacing: 4

            Item {          // the words on the left; steps arrow, heat, flag and the tick on the right
                width: parent.width
                height: Math.max(body.implicitHeight, 34)
                Column {
                    id: body
                    anchors { left: parent.left; right: marks.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: tr.modelData.title
                        font.pixelSize: Math.round(14 * fonts.scale)
                        font.strikeout: tr.modelData.done
                        color: tr.modelData.done ? settings.inkSoft : settings.ink
                    }
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        readonly property var parts: {
                            const m = []
                            if (tr.modelData.list && root.subject === "") m.push(tr.modelData.list)
                            if (tr.modelData.due) m.push((tr.modelData.overdue ? "Overdue · " : "Due ") + tr.modelData.dueLabel)
                            if (tr.modelData.repeat) m.push("\u21bb " + tr.modelData.repeatLabel)
                            if (tr.hasSteps) m.push(tr.modelData.stepsDone + "/" + tr.modelData.steps.length + " steps")
                            if (tr.modelData.doing) m.push("In progress")
                            if (tr.modelData.snippet) m.push(tr.modelData.snippet)
                            return m
                        }
                        visible: parts.length > 0
                        width: parent.width
                        wrapMode: Text.Wrap             // two lines at most
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: parts.join("  ·  ")
                        font.pixelSize: Math.round(12 * fonts.scale)
                        color: tr.modelData.overdue ? root.warn : settings.inkSoft
                    }
                }
                Row {
                    id: marks
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    Item {      // the steps, folded away: tap to see them here
                        visible: tr.hasSteps && !tr.modelData.done
                        width: 30; height: 30
                        anchors.verticalCenter: parent.verticalCenter
                        Accessible.role: Accessible.Button
                        Accessible.name: (tr.stepsOpen ? "Hide the steps of " : "Show the steps of ") + tr.modelData.title
                        Accessible.onPressAction: root.toggleSteps(tr.modelData.id)
                        Icon {
                            anchors.centerIn: parent
                            name: "chevron"; size: 20
                            color: tr.modelData.hex
                            rotation: tr.stepsOpen ? 90 : 0
                            Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        }
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleSteps(tr.modelData.id) }
                    }
                    Icon {      // priority as heat: flame, steam, gas
                        visible: tr.modelData.priority > 0 && !tr.modelData.done
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.priorityIcon(tr.modelData.priority)
                        size: 20
                        color: root.priorityColor(tr.modelData.priority)
                        Accessible.role: Accessible.StaticText
                        Accessible.name: ["", "Low", "Medium", "High"][tr.modelData.priority] + " priority"
                    }
                    Icon {
                        visible: tr.modelData.flag
                        anchors.verticalCenter: parent.verticalCenter
                        name: "flag"; size: 18
                        color: tr.modelData.hex
                    }
                    Rectangle {      // done or not
                        width: 26; height: 26; radius: 13
                        anchors.verticalCenter: parent.verticalCenter
                        color: tr.modelData.done ? tr.modelData.hex : "transparent"
                        border.width: 2
                        border.color: tr.modelData.hex
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: tr.modelData.done
                        Accessible.name: (tr.modelData.done ? "Mark as not done: " : "Mark as done: ") + tr.modelData.title
                        Accessible.onToggleAction: todos.toggle(tr.modelData.id)
                        Accessible.onPressAction: todos.toggle(tr.modelData.id)
                        Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; visible: tr.modelData.done; text: "✓"; font.pixelSize: Math.round(14 * fonts.scale); font.bold: true; color: "#12131a" }
                        MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: todos.toggle(tr.modelData.id) }
                    }
                }
            }

            MiniSlider {
                visible: !tr.modelData.done
                width: parent.width - 34                    // lines up with the words, not under the tick
                todoId: tr.modelData.id
                value: tr.modelData.progress
                fill: tr.modelData.hex
                locked: tr.hasSteps
            }

            Column {        // the steps, when the arrow is open: tick them here
                visible: tr.stepsOpen
                width: parent.width - 34
                topPadding: 2
                Repeater {
                    model: tr.stepsOpen ? tr.modelData.steps : []
                    Item {
                        id: stepItem
                        required property var modelData
                        width: parent.width
                        height: Math.max(32, stepLabel.implicitHeight + 12)
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: stepItem.modelData.done
                        Accessible.name: stepItem.modelData.title
                        Accessible.onToggleAction: todos.toggleStep(tr.modelData.id, stepItem.modelData.id)
                        Rectangle {
                            id: stepDot
                            width: 18; height: 18; radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            color: stepItem.modelData.done ? tr.modelData.hex : "transparent"
                            border.width: 2
                            border.color: tr.modelData.hex
                            Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; visible: stepItem.modelData.done; text: "✓"; font.pixelSize: Math.round(10 * fonts.scale); font.bold: true; color: "#12131a" }
                        }
                        Text {
                            id: stepLabel
                            anchors { left: stepDot.right; leftMargin: 10; right: parent.right; verticalCenter: parent.verticalCenter }
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                            text: stepItem.modelData.title
                            font.pixelSize: Math.round(13 * fonts.scale)
                            font.strikeout: stepItem.modelData.done
                            color: stepItem.modelData.done ? settings.inkSoft : settings.ink
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: todos.toggleStep(tr.modelData.id, stepItem.modelData.id) }
                    }
                }
            }
        }
    }

    // A compact choice in the editor: the name, what's chosen and an arrow; tap to unfold the options under it.
    component Drop: Column {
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
        readonly property bool isOpen: root.openDrop === key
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
            Accessible.onPressAction: root.openDrop = dd.isOpen ? "" : dd.key
            Text {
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
            MouseArea { id: ddMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openDrop = dd.isOpen ? "" : dd.key }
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
                        height: 42
                        color: optMa.containsMouse ? settings.boxHover : "transparent"
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.t
                        Accessible.checked: chosen
                        Accessible.onPressAction: { dd.picked(opt.modelData.k); root.openDrop = "" }
                        Row {
                            anchors { left: parent.left; leftMargin: 14; verticalCenter: parent.verticalCenter }
                            spacing: 10
                            Rectangle { visible: !!opt.modelData.dot; width: 10; height: 10; radius: 5; color: opt.modelData.dot || "transparent"; anchors.verticalCenter: parent.verticalCenter }
                            Icon { visible: !!opt.modelData.icon; name: opt.modelData.icon || ""; size: 18; color: opt.modelData.iconColor || settings.ink; anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                font.family: fonts.family
                                textFormat: Text.PlainText
                                text: opt.modelData.t
                                font.pixelSize: Math.round(14 * fonts.scale)
                                font.weight: opt.chosen ? Font.DemiBold : Font.Normal
                                color: settings.ink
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
                        MouseArea { id: optMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { dd.picked(opt.modelData.k); root.openDrop = "" } }
                    }
                }
            }
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: col.implicitHeight + root.bottomMargin + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: col
            x: root.gutter
            width: Math.min(flick.width - 2 * root.gutter, 760)
            spacing: 14

            // ------------------------------------------------------------ the list
            Column {
                visible: root.editingId === ""
                width: parent.width
                spacing: 14

                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(14 * fonts.scale)
                    color: settings.inkSoft
                    text: {
                        todos.revision
                        const n = todos.attention()
                        const open = root.filter === "all" && root.query.trim() === "" ? root.openList.length : -1
                        const lead = open >= 0 ? open + (open === 1 ? " to-do open" : " to-dos open") : ""
                        const late = n > 0 ? n + " due today or overdue" : ""
                        return [lead, late].filter(function(s) { return s !== "" }).join(" · ") || " "
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 10
                    Field {
                        id: quickField
                        width: Math.min(parent.width - addBtn.width - 10, 480)
                        placeholder: "Add a to-do and press Enter"
                        onAccepted: root.addQuick()
                    }
                    Btn { id: addBtn; height: 44; label: "Add"; onClicked: root.addQuick() }
                }

                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: root.filters
                        Pill {
                            required property var modelData
                            label: modelData.t
                            selected: root.filter === modelData.k
                            onClicked: { root.filter = modelData.k; root.confirmClear = false }
                        }
                    }
                }

                Flickable {     // subjects, once a to-do has one: one line that scrolls sideways
                    visible: root.subjects.length > 0
                    width: parent.width
                    height: 34
                    contentWidth: subjectRow.implicitWidth
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    clip: true
                    Row {
                        id: subjectRow
                        spacing: 8
                        Pill { label: "All subjects"; selected: root.subject === ""; onClicked: { root.subject = ""; root.pickingSubjectColour = false } }
                        Repeater {
                            model: root.subjects
                            Pill {
                                required property var modelData
                                label: modelData.name + (modelData.open > 0 ? "  " + modelData.open : "")
                                dot: root.subjectColor(modelData.name) ? root.hexOf(root.subjectColor(modelData.name)) : ""
                                selected: root.subject.toLowerCase() === modelData.name.toLowerCase()
                                onClicked: {
                                    root.pickingSubjectColour = false
                                    root.subject = root.subject.toLowerCase() === modelData.name.toLowerCase() ? "" : modelData.name
                                }
                            }
                        }
                    }
                }
                // with a subject chosen: give it a colour, or leave it be
                Row {
                    visible: root.subject !== ""
                    spacing: 10
                    Link {
                        font.pixelSize: Math.round(12 * fonts.scale)
                        text: (root.pickingSubjectColour ? "▾ " : "▸ ") + (root.subjectColor(root.subject) ? "Colour for " + root.subject : "Give " + root.subject + " a colour")
                        onClicked: root.pickingSubjectColour = !root.pickingSubjectColour
                    }
                    Rectangle {
                        visible: root.subjectColor(root.subject) !== ""
                        width: 12; height: 12; radius: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.subjectColor(root.subject) ? root.hexOf(root.subjectColor(root.subject)) : "transparent"
                    }
                }
                Column {
                    visible: root.subject !== "" && root.pickingSubjectColour
                    width: parent.width
                    spacing: 10
                    Flow {
                        width: parent.width
                        spacing: 10
                        Repeater {
                            model: root.palette
                            Rectangle {
                                id: subSwatch
                                required property var modelData
                                readonly property bool chosen: root.subjectColor(root.subject) === modelData.key
                                width: 32; height: 32; radius: 16
                                color: modelData.hex
                                border.width: chosen ? 3 : 0
                                border.color: settings.ink
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: modelData.name
                                Accessible.checked: chosen
                                Accessible.onPressAction: root.setSubjectColor(root.subject, modelData.key)
                                Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; visible: subSwatch.chosen; text: "✓"; font.pixelSize: Math.round(14 * fonts.scale); font.bold: true; color: "#12131a" }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setSubjectColor(root.subject, subSwatch.modelData.key) }
                            }
                        }
                        Pill { label: "No colour"; selected: root.subjectColor(root.subject) === ""; onClicked: root.setSubjectColor(root.subject, "") }
                    }
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        width: parent.width
                        wrapMode: Text.Wrap
                        font.pixelSize: Math.round(12 * fonts.scale)
                        color: settings.inkSoft
                        text: root.subjectColor(root.subject)
                              ? "Every " + root.subject + " to-do takes this colour, and new ones start with it. No colour leaves them as they are."
                              : "Optional. Pick one and every " + root.subject + " to-do takes it."
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 18
                    Field {
                        id: searchField
                        width: Math.min(parent.width, 260)
                        height: 38
                        placeholder: "Search to-dos"
                        onTextChanged: root.query = text
                    }
                    Link {
                        height: 38
                        verticalAlignment: Text.AlignVCenter
                        text: "Sort: " + root.sortName()
                        onClicked: root.nextSort()
                    }
                }

                Repeater { model: root.openList; TodoRow {} }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    visible: root.openList.length === 0
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(14 * fonts.scale)
                    color: settings.inkSoft
                    text: root.emptyText()
                }

                Row {
                    visible: root.doneList.length > 0
                    spacing: 24
                    topPadding: 8
                    Link {
                        text: (root.showDone ? "▾ " : "▸ ") + "Done · " + root.doneList.length
                        onClicked: { root.showDone = !root.showDone; root.confirmClear = false }
                    }
                    Link {
                        visible: root.showDone
                        text: root.confirmClear ? "Confirm: clear " + root.doneList.length + " done" : "Clear done"
                        font.weight: root.confirmClear ? Font.Bold : Font.Normal
                        onClicked: {
                            if (!root.confirmClear) { root.confirmClear = true; return }
                            root.confirmClear = false
                            todos.clearDone()
                        }
                    }
                    Link { visible: root.showDone && root.confirmClear; text: "Keep them"; onClicked: root.confirmClear = false }
                }
                Repeater { model: root.showDone ? root.doneList : []; TodoRow {} }

                // where the list is kept
                Flow {
                    width: parent.width
                    spacing: 18
                    topPadding: 10
                    Text {
                        font.family: fonts.family
                        textFormat: Text.PlainText
                        width: Math.min(implicitWidth, parent.width)
                        wrapMode: Text.Wrap
                        font.pixelSize: Math.round(12 * fonts.scale)
                        color: settings.inkSoft
                        text: account.signedIn ? "Synced with Dayline as @" + account.username + ". " + todos.syncLine
                                               : "Saved on this device. Sign in to share this list with Dayline on your phone."
                    }
                    Link {
                        font.pixelSize: Math.round(12 * fonts.scale)
                        text: account.signedIn ? (todos.syncing ? "Syncing…" : "Sync now") : "Sign in"
                        onClicked: { if (account.signedIn) { if (!todos.syncing) todos.syncNow() } else root.signInRequested() }
                    }
                }
            }

            // ------------------------------------------------------------ editing one to-do
            Column {
                visible: root.editingId !== ""
                width: parent.width
                spacing: 12

                Link { text: "‹ To-dos"; onClicked: root.editingId = "" }

                Field { id: titleField; width: parent.width; placeholder: "To-do"; nextField: notesBox; onAccepted: root.saveEdit() }
                TextBox { id: notesBox; width: parent.width; minHeight: 80; placeholder: "Notes"; nextField: stepField }

                Drop {
                    key: "subject"
                    label: "Subject"
                    value: listField.text.trim() || "None"
                    dot: root.subjectColor(listField.text.trim()) ? root.hexOf(root.subjectColor(listField.text.trim())) : ""
                    current: root.newSubject ? "__new" : listField.text.trim().toLowerCase()
                    options: {
                        const o = [{ k: "", t: "None" }]
                        for (const x of root.subjects) {
                            const c = root.subjectColor(x.name)
                            o.push({ k: x.name.toLowerCase(), t: x.name, name: x.name, dot: c ? root.hexOf(c) : "" })
                        }
                        o.push({ k: "__new", t: "New subject…", icon: "plus" })
                        return o
                    }
                    onPicked: (k) => {
                        if (k === "__new") { root.newSubject = true; listField.text = ""; Qt.callLater(listField.focusInput); return }
                        root.newSubject = false
                        let name = ""
                        for (const x of root.subjects) if (x.name.toLowerCase() === k) name = x.name
                        listField.text = name
                        if (root.subjectColor(name)) root.editColor = root.subjectColor(name)       // the subject's colour, if it has one
                    }
                }
                Field {
                    id: listField
                    visible: root.newSubject
                    width: parent.width
                    height: 40
                    placeholder: "Name the subject, e.g. Maths"
                    onTextChanged: root.editList = text
                }

                Drop {
                    key: "due"
                    label: "Due"
                    value: dueField.text.trim() === "" ? "None" : (todos.dueLabel(dueField.text.trim()) || dueField.text.trim())
                    current: root.pickingDate ? "__pick" : dueField.text.trim()
                    options: [{ k: "", t: "None" }, { k: todos.dayFromToday(0), t: "Today" }, { k: todos.dayFromToday(1), t: "Tomorrow" },
                              { k: todos.dayFromToday(7), t: "In a week" }, { k: "__pick", t: "Pick a date…" }]
                    onPicked: (k) => {
                        if (k === "__pick") { root.pickingDate = true; Qt.callLater(dueField.focusInput); return }
                        root.pickingDate = false
                        dueField.text = k
                    }
                }
                Field {
                    id: dueField
                    visible: root.pickingDate
                    width: parent.width
                    height: 40
                    placeholder: "YYYY-MM-DD, e.g. " + todos.dayFromToday(7)
                    nextField: titleField
                    onAccepted: root.saveEdit()
                    onTextChanged: root.dueError = false
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    visible: root.dueError
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: root.warn
                    text: "Write the date as year-month-day, for example " + todos.dayFromToday(7) + "."
                }

                Drop {
                    key: "repeat"
                    label: "Repeat"
                    value: { for (const r of root.repeats) if (r.k === root.editRepeat) return r.t; return "Never" }
                    current: root.editRepeat
                    options: root.repeats
                    onPicked: (k) => root.editRepeat = k
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    visible: root.editRepeat !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: settings.inkSoft
                    text: "Ticking it off moves it on to " + todos.dueLabel(todos.nextDue(dueField.text.trim(), root.editRepeat))
                          + ", with its steps unticked."
                }

                Drop {
                    id: prioDrop
                    // automatic: what the due date in the box gives, updating as the date changes
                    readonly property int shown: root.editPriority < 0 ? todos.autoPriority(dueField.text) : root.editPriority
                    key: "priority"
                    label: "Priority"
                    value: (root.editPriority < 0 ? "Auto · " : "") + ["None", "Low", "Medium", "High"][shown]
                    valueIcon: root.priorityIcon(shown)
                    valueIconColor: root.priorityColor(shown)
                    current: root.editPriority
                    options: [{ k: -1, t: "Automatic, from the due date" },
                              { k: 0, t: "None" },
                              { k: 1, t: "Low", icon: "gas", iconColor: root.priorityColor(1) },
                              { k: 2, t: "Medium", icon: "steam", iconColor: root.priorityColor(2) },
                              { k: 3, t: "High", icon: "flame", iconColor: root.priorityColor(3) }]
                    onPicked: (k) => root.editPriority = k
                }
                Text {
                    font.family: fonts.family
                    textFormat: Text.PlainText
                    visible: root.editPriority < 0 && root.openDrop === "priority"
                    width: parent.width
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(12 * fonts.scale)
                    color: settings.inkSoft
                    text: "Automatic: a flame when it's due today or tomorrow (or overdue), steam within three days, gas within a week."
                }

                SectionLabel { text: "STEPS" }
                Repeater {
                    model: root.editSteps
                    Rectangle {
                        id: stepRow
                        required property var modelData
                        required property int index
                        width: parent.width
                        height: Math.max(44, stepText.implicitHeight + 20)
                        radius: settings.round ? 12 : 0
                        color: settings.boxFill
                        Rectangle {
                            id: stepCheck
                            x: 12
                            width: 22; height: 22; radius: 11
                            anchors.verticalCenter: parent.verticalCenter
                            color: stepRow.modelData.done ? root.hexOf(root.editColor) : "transparent"
                            border.width: 2
                            border.color: root.hexOf(root.editColor)
                            Accessible.role: Accessible.CheckBox
                            Accessible.checked: stepRow.modelData.done
                            Accessible.name: stepRow.modelData.title
                            Accessible.onToggleAction: root.tickStep(stepRow.index)
                            Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; visible: stepRow.modelData.done; text: "✓"; font.pixelSize: Math.round(12 * fonts.scale); font.bold: true; color: "#12131a" }
                            MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: root.tickStep(stepRow.index) }
                        }
                        Text {
                            id: stepText
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            anchors { left: stepCheck.right; leftMargin: 12; right: dropStep.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            wrapMode: Text.Wrap
                            text: stepRow.modelData.title
                            font.pixelSize: Math.round(13 * fonts.scale)
                            font.strikeout: stepRow.modelData.done
                            color: stepRow.modelData.done ? settings.inkSoft : settings.ink
                        }
                        Text {
                            id: dropStep
                            font.family: fonts.family
                            textFormat: Text.PlainText
                            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            text: "\u00d7"
                            font.pixelSize: Math.round(18 * fonts.scale)
                            color: settings.inkSoft
                            Accessible.role: Accessible.Button
                            Accessible.name: "Remove step: " + stepRow.modelData.title
                            Accessible.onPressAction: root.dropStep(stepRow.index)
                            MouseArea { anchors.fill: parent; anchors.margins: -10; cursorShape: Qt.PointingHandCursor; onClicked: root.dropStep(stepRow.index) }
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 10
                    Field {
                        id: stepField
                        width: Math.min(parent.width - stepAdd.width - 10, 420)
                        height: 38
                        placeholder: "Add a step and press Enter"
                        onAccepted: root.addStep()
                    }
                    Btn { id: stepAdd; height: 38; primary: false; label: "Add step"; onClicked: root.addStep() }
                }

                SectionLabel { text: "COLOUR" }
                Flow {
                    width: parent.width
                    spacing: 10
                    Repeater {
                        model: root.palette
                        Rectangle {
                            id: swatch
                            required property var modelData
                            readonly property bool chosen: root.editColor === modelData.key
                            width: 32; height: 32; radius: 16
                            color: modelData.hex
                            border.width: chosen ? 3 : 0
                            border.color: settings.ink
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: modelData.name
                            Accessible.checked: chosen
                            Accessible.onPressAction: root.editColor = modelData.key
                            Text { font.family: fonts.family; textFormat: Text.PlainText; anchors.centerIn: parent; visible: swatch.chosen; text: "✓"; font.pixelSize: Math.round(14 * fonts.scale); font.bold: true; color: "#12131a" }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.editColor = swatch.modelData.key }
                        }
                    }
                }

                Flow {
                    width: parent.width
                    spacing: 8
                    topPadding: 6
                    Pill { label: (root.editDoing ? "✓ " : "") + "In progress"; selected: root.editDoing; onClicked: root.editDoing = !root.editDoing }
                    Pill { label: (root.editFlag ? "✓ " : "") + "Flagged"; selected: root.editFlag; onClicked: root.editFlag = !root.editFlag }
                }

                Flow {
                    width: parent.width
                    spacing: 10
                    topPadding: 8
                    Btn { label: "Save"; onClicked: root.saveEdit() }
                    Btn { primary: false; label: "Cancel"; onClicked: root.editingId = "" }
                    Btn {
                        primary: false
                        label: root.confirmDelete ? "Confirm delete" : "Delete"
                        onClicked: {
                            if (!root.confirmDelete) { root.confirmDelete = true; return }
                            const id = root.editingId
                            root.editingId = ""
                            todos.remove(id)
                        }
                    }
                }
            }
        }
    }
}
