import QtQuick
import "../services/Dates.js" as Dates

// Always six weeks, so the height never changes between months.
Item {
    id: root

    property int year: new Date().getFullYear()
    property int month: new Date().getMonth()
    property date today: new Date()
    // 0 = Sunday ... 6 = Saturday, like Date.getDay() (Locale says 1 = Monday ... 7 = Sunday)
    property int firstDay: Config.firstDay >= 0 ? Config.firstDay : Qt.locale().firstDayOfWeek % 7
    property int cell: 30
    // optional: the days with something on (Date.toDateString() keys), a dot under each; a day
    // clicked is `picked` and ringed as `selected`
    property var marked: ({})
    property var selected: null
    signal picked(date day)
    // Keyboard: the grid is one stop for Tab, the arrows move a day (Up and Down a week, PageUp and PageDown a month, Home and End the
    // month's ends), Enter or Space picks it. Moving off the month shown asks the view to show the next (shiftMonth), and every key is
    // reported (activity), as a view that takes keys itself has to.
    property date focusDay: today
    signal shiftMonth(int by)
    signal activity()
    activeFocusOnTab: true
    function activate() { picked(focusDay) }
    Accessible.role: Accessible.Table
    Accessible.name: "Calendar, " + Qt.formatDate(focusDay, "dddd d MMMM yyyy")
    onYearChanged: keepInMonth()
    onMonthChanged: keepInMonth()
    // a month shown by the buttons: the day the keys are on goes to it (the same day of the month, or the last)
    function keepInMonth() {
        if (Dates.monthsFrom(focusDay, year, month) !== 0)
            focusDay = new Date(year, month, Math.min(focusDay.getDate(), Dates.daysIn(year, month)))
    }
    Keys.onPressed: event => {
        const names = { [Qt.Key_Left]: "left", [Qt.Key_Right]: "right", [Qt.Key_Up]: "up", [Qt.Key_Down]: "down",
                        [Qt.Key_PageUp]: "pageup", [Qt.Key_PageDown]: "pagedown", [Qt.Key_Home]: "home", [Qt.Key_End]: "end" }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            activity(); activate(); event.accepted = true; return
        }
        const to = names[event.key] ? Dates.move(focusDay, names[event.key]) : null
        if (!to) { event.accepted = false; return }
        activity()
        const by = Dates.monthsFrom(to, year, month)
        focusDay = to
        if (by !== 0) shiftMonth(by)
        event.accepted = true
    }

    readonly property int offset: (new Date(year, month, 1).getDay() - firstDay + 7) % 7

    implicitWidth: cell * 7
    implicitHeight: cell * 7

    function dayAt(i) { return new Date(year, month, 1 - offset + i) }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }

    Grid {
        columns: 7

        Repeater {
            model: 7

            Label {
                required property int index
                width: root.cell
                height: root.cell
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: Qt.locale().dayName((root.firstDay + index) % 7, Locale.NarrowFormat)
                color: Config.dim
                font.pixelSize: Config.small
                font.weight: Font.DemiBold
            }
        }

        Repeater {
            model: 42

            Item {
                id: day
                required property int index
                readonly property date date: root.dayAt(index)
                readonly property bool inMonth: date.getMonth() === root.month
                readonly property bool isToday: root.sameDay(date, root.today)

                width: root.cell
                height: root.cell

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cell - 4
                    height: width
                    radius: Config.pill(width)
                    visible: day.isToday
                    color: Config.primary
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: root.cell - 4
                    height: width
                    radius: Config.pill(width)
                    visible: !day.isToday && root.selected !== null && root.sameDay(day.date, root.selected)
                    color: "transparent"
                    border.color: Config.primary
                    border.width: 2
                }

                Label {
                    anchors.centerIn: parent
                    text: day.date.getDate()
                    color: day.isToday ? Config.primaryInk : day.inMonth ? Config.text : Config.outline
                    opacity: day.inMonth ? 1 : 0.6
                    font.weight: day.isToday ? Font.Bold : Font.Normal
                }

                Rectangle {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Math.round(root.cell * 0.14) }
                    visible: root.marked[day.date.toDateString()] === true
                    width: 4; height: 4; radius: Config.pill(height)
                    color: day.isToday ? Config.primaryInk : Config.primary
                }

                // the day the keys are on, once the keyboard is in use
                FocusRing { on: root.activeFocus && Config.focusVisible && root.sameDay(day.date, root.focusDay) }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.focusDay = day.date; root.forceActiveFocus(); root.picked(day.date) }
                }
            }
        }
    }
}
