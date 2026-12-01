.pragma library

// Calendar dates, as the Clock view and its grid need them. Pure, so node tests it.

// ISO 8601: weeks start on Monday, and week 1 is the one with the year's first Thursday
function isoWeek(date) {
    const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()))
    const day = d.getUTCDay() || 7
    d.setUTCDate(d.getUTCDate() + 4 - day)
    return Math.ceil(((d - new Date(Date.UTC(d.getUTCFullYear(), 0, 1))) / 86400000 + 1) / 7)
}
function daysIn(year, month) { return new Date(year, month + 1, 0).getDate() }
function addDays(date, n) { return new Date(date.getFullYear(), date.getMonth(), date.getDate() + n) }
// a month on: the same day of the month, or the last of a shorter one (31 Jan + 1 month is 28 or 29 Feb, not March)
function addMonths(date, n) {
    const first = new Date(date.getFullYear(), date.getMonth() + n, 1)
    return new Date(first.getFullYear(), first.getMonth(), Math.min(date.getDate(), daysIn(first.getFullYear(), first.getMonth())))
}
// where a key puts the day the keyboard is on; null for a key that is not for moving
function move(date, key) {
    switch (key) {
    case "left": return addDays(date, -1)
    case "right": return addDays(date, 1)
    case "up": return addDays(date, -7)
    case "down": return addDays(date, 7)
    case "pageup": return addMonths(date, -1)
    case "pagedown": return addMonths(date, 1)
    case "home": return new Date(date.getFullYear(), date.getMonth(), 1)
    case "end": return new Date(date.getFullYear(), date.getMonth(), daysIn(date.getFullYear(), date.getMonth()))
    }
    return null
}
// how many months `date` is from the one shown
function monthsFrom(date, year, month) { return (date.getFullYear() - year) * 12 + date.getMonth() - month }
