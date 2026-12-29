.pragma library

const DAY = 86400000;
const CODES = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"];

function num(date) {
    return Math.round(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) / DAY);
}

function date(day) {
    const utc = new Date(day * DAY);
    return new Date(utc.getUTCFullYear(), utc.getUTCMonth(), utc.getUTCDate());
}

function at(day, minutes) {
    const start = date(day);
    return new Date(start.getFullYear(), start.getMonth(), start.getDate(), 0, minutes).getTime();
}

function minutes(ms) {
    const time = new Date(ms);
    return time.getHours() * 60 + time.getMinutes();
}

function parseDay(text) {
    const parts = text.split("-").map(Number);
    return Math.round(Date.UTC(parts[0], parts[1] - 1, parts[2]) / DAY);
}

function dayText(day) {
    return new Date(day * DAY).toISOString().slice(0, 10);
}

function pad(value) {
    return String(value).padStart(2, "0");
}

function iso(ms) {
    const time = new Date(ms);
    const offset = -time.getTimezoneOffset();
    const size = Math.abs(offset);
    return time.getFullYear() + "-" + pad(time.getMonth() + 1) + "-" + pad(time.getDate()) + "T" + pad(time.getHours()) + ":" + pad(time.getMinutes()) + ":" + pad(time.getSeconds()) + (offset < 0 ? "-" : "+") + pad(Math.floor(size / 60)) + ":" + pad(size % 60);
}

function weekday(day) {
    return ((day + 3) % 7 + 7) % 7;
}

function weekStart(day, first) {
    return day - (weekday(day) - first + 7) % 7;
}

function month(day) {
    const value = date(day);
    return value.getFullYear() * 12 + value.getMonth();
}

function monthStart(index) {
    return num(new Date(Math.floor(index / 12), index % 12, 1));
}

function addMonths(day, count) {
    const index = month(day) + count;
    return monthStart(index) + Math.min(date(day).getDate(), monthStart(index + 1) - monthStart(index)) - 1;
}

function week(day) {
    const thursday = day - weekday(day) + 3;
    const january = num(new Date(date(thursday).getFullYear(), 0, 1));
    return Math.floor((thursday - january) / 7) + 1;
}

function capital(text) {
    return text.charAt(0).toUpperCase() + text.slice(1);
}

function monthName(index, locale, format) {
    return capital(locale.standaloneMonthName(index % 12, format));
}

function monthTitle(index, locale) {
    return monthName(index, locale, 0) + " " + Math.floor(index / 12);
}

function dayName(weekday, locale, format) {
    return capital(locale.standaloneDayName((weekday + 1) % 7, format));
}

function withoutYear(format) {
    return format.replace(/\s*(de\s+|'[^']*'\s*)?y+\s*(年|년|'[^']*'|г\.|р\.|թ\.)?\s*,?\s*/, " ").replace(/^[\s,.\/-]+|[\s,\/-]+$/g, "").trim();
}

function longDay(day, locale) {
    return capital(date(day).toLocaleDateString(locale, withoutYear(locale.dateFormat(0))));
}

function shortDay(day, locale) {
    return date(day).toLocaleDateString(locale, withoutYear(locale.dateFormat(0)).replace(/[,،]?\s*dddd[,،]?\s*/, " ").replace("MMMM", "MMM").trim());
}

function time(ms, locale, twelve) {
    const value = new Date(ms);
    if (!twelve) return pad(value.getHours()) + ":" + pad(value.getMinutes());
    return value.toLocaleTimeString(locale, value.getMinutes() === 0 ? "h AP" : "h:mm AP");
}

function range(event, locale, twelve) {
    if (event.allDay) return event.first === event.last ? longDay(event.first, locale) : shortDay(event.first, locale) + " – " + shortDay(event.last, locale);
    const begin = time(event.start, locale, twelve);
    const end = time(event.end, locale, twelve);
    if (event.first === event.last) return longDay(event.first, locale) + " · " + begin + (event.end > event.start ? " – " + end : "");
    return shortDay(event.first, locale) + ", " + begin + " – " + shortDay(num(new Date(event.end)), locale) + ", " + end;
}

function readTime(text) {
    const match = /^\s*(\d{1,2})(?:[:.h\s]?(\d{2}))?\s*([ap])?\.?m?\.?\s*$/i.exec(text);
    if (!match) return -1;
    let hours = Number(match[1]);
    const mins = Number(match[2] || 0);
    if (match[3]) {
        if (hours < 1 || hours > 12) return -1;
        hours = hours % 12 + (match[3].toLowerCase() === "p" ? 12 : 0);
    }
    return hours < 24 && mins < 60 ? hours * 60 + mins : -1;
}

function sorted(events) {
    return events.sort((a, b) => b.band - a.band || (a.band ? a.first - b.first || b.last - a.last : a.start - b.start || b.end - a.end) || (a.title < b.title ? -1 : a.title > b.title ? 1 : 0));
}

function columns(events, day) {
    const shortest = 25;
    const items = events.map(event => {
        const from = event.first < day ? 0 : minutes(event.start);
        const to = event.last > day ? 1440 : (event.end > event.start && minutes(event.end) === 0 ? 1440 : minutes(event.end));
        return { "event": event, "from": from, "to": Math.max(to, from), "until": Math.max(to, from + shortest), "column": 0, "span": 1, "columns": 1 };
    }).sort((a, b) => a.from - b.from || b.until - a.until);
    let group = [];
    let end = -1;
    const close = () => {
        const count = group.reduce((most, item) => Math.max(most, item.column + 1), 0);
        for (const item of group) {
            item.columns = count;
            while (item.column + item.span < count && !group.some(other => other.column === item.column + item.span && other.from < item.until && other.until > item.from)) item.span++;
        }
        group = [];
    };
    for (const item of items) {
        if (item.from >= end) close();
        while (group.some(other => other.column === item.column && other.until > item.from)) item.column++;
        group.push(item);
        end = Math.max(group.length === 1 ? -1 : end, item.until);
    }
    close();
    return items;
}

function lanes(events, from, count) {
    const rows = [];
    return events.map(event => {
        const first = Math.max(event.first, from) - from;
        const last = Math.min(event.last, from + count - 1) - from;
        let lane = 0;
        while (rows[lane] && rows[lane].some(taken => taken[0] <= last && taken[1] >= first)) lane++;
        (rows[lane] = rows[lane] || []).push([first, last]);
        return { "event": event, "first": first, "last": last, "lane": lane, "before": event.first < from, "after": event.last > from + count - 1 };
    });
}

function weekOfMonth(day) {
    return Math.ceil(date(day).getDate() / 7);
}

function inLastWeek(day) {
    return month(day + 7) !== month(day);
}

function readRule(line) {
    const parts = {};
    for (const part of line.replace(/^RRULE:/, "").split(";")) parts[part.split("=")[0]] = part.split("=")[1] || "";
    const place = parts.FREQ === "MONTHLY" && !("BYSETPOS" in parts) ? /^(-1|[1-4])([A-Z]{2})$/.exec(parts.BYDAY || "") : null;
    const until = /^(\d{4})(\d{2})(\d{2})/.exec(parts.UNTIL || "");
    return {
        "every": Math.max(1, Number(parts.INTERVAL) || 1),
        "unit": ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"].indexOf(parts.FREQ),
        "place": place ? Number(place[1]) : 0,
        "days": (place ? place[2] : parts.BYDAY || "").split(",").map(code => CODES.indexOf(code)).filter(day => day >= 0),
        "nth": (!place && /\d/.test(parts.BYDAY || "")) || "BYSETPOS" in parts,
        "until": until ? Math.round(Date.UTC(until[1], until[2] - 1, until[3]) / DAY) : 0,
        "count": Number(parts.COUNT) || 0
    };
}

function writeRule(rule, day, allDay) {
    let line = "RRULE:FREQ=" + ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"][rule.unit];
    if (rule.every > 1) line += ";INTERVAL=" + rule.every;
    if (rule.unit === 1) line += ";BYDAY=" + (rule.days.length > 0 ? rule.days.slice().sort() : [weekday(day)]).map(index => CODES[index]).join(",");
    if (rule.unit === 2 && rule.place) line += ";BYDAY=" + ((rule.place < 0 && inLastWeek(day)) || weekOfMonth(day) > 4 ? -1 : weekOfMonth(day)) + CODES[weekday(day)];
    if (rule.count > 0) return line + ";COUNT=" + rule.count;
    if (rule.until <= 0) return line;
    if (allDay) return line + ";UNTIL=" + dayText(rule.until).replace(/-/g, "");
    return line + ";UNTIL=" + new Date(at(rule.until, 1439)).toISOString().replace(/[-:]|\.\d+/g, "");
}

function links(text) {
    const safe = text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    return safe.replace(/https?:\/\/(?:(?!&quot;|&lt;|&gt;)[^\s])+/g, link => {
        const tail = /[.,;:!?)]*$/.exec(link)[0];
        const address = link.slice(0, link.length - tail.length);
        return "<a href=\"" + address + "\">" + address + "</a>" + tail;
    }).replace(/\n/g, "<br>");
}

function zone(ms) {
    const offset = -new Date(ms).getTimezoneOffset();
    const size = Math.abs(offset);
    return "GMT" + (offset === 0 ? "" : (offset < 0 ? "−" : "+") + Math.floor(size / 60) + (size % 60 ? ":" + pad(size % 60) : ""));
}
