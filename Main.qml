import QtQuick
import Quickshell
import qs as Shell
import qs.reusables
import qs.sdk
import "Dates.js" as Dates

PluginMain {
    id: root

    readonly property var palette: ({
        "1": "#7986cb", "2": "#33b679", "3": "#8e24aa", "4": "#e67c73", "5": "#f6bf26", "6": "#f4511e",
        "7": "#039be5", "8": "#616161", "9": "#3f51b5", "10": "#0b8043", "11": "#d50000"
    })
    readonly property string setupUrl: "https://console.cloud.google.com/auth/overview/personal"
    readonly property string apiUrl: "https://console.cloud.google.com/flows/enableapi?apiid=calendar-json.googleapis.com"

    readonly property bool allowed: plugin !== null && plugin.permissions.has("exec") && plugin.permissions.has("network")
    readonly property bool connected: allowed && !missing && account !== null && account.account && !ended
    readonly property bool ended: problem === "expired" || problem === "signed_out"
    readonly property bool watched: faces > 0 || windowShown || popupShown || (plugin !== null && plugin.setting("reminders"))

    readonly property var locale: Qt.locale(plugin ? plugin.shell.locale : "")
    readonly property bool twelve: plugin !== null && plugin.shell.is12Hour
    readonly property int firstDay: ["monday", "sunday", "saturday"].indexOf(plugin ? plugin.setting("weekStart") : "monday") * 6 % 7
    readonly property double now: Shell.DateTime.minuteEpochMs
    readonly property int today: Dates.parseDay(Shell.DateTime.dateKey)

    property var account: null
    property bool missing: false
    property string problem: ""
    property string detail: ""
    property string message: ""
    property bool loading: false
    property bool saving: false
    property bool signingIn: false
    property string signInUrl: ""
    property var signInJob: null

    property var calendars: []
    property var months: ({})
    property var overrides: ({})
    property var loadedAt: ({})
    property double updated: 0
    property double tried: 0
    property double remindedUntil: 0
    property int writes: 0
    property bool begun: false
    property var wanted: null

    property int faces: 0
    property bool windowShown: false
    property bool leaving: false
    property var windowScreen: null
    readonly property bool popupShown: dashboard.isVisible
    readonly property alias dashboard: dashboard

    property string view: "week"
    property int day: today
    property var opened: null
    property var draft: null
    property var asking: null
    property var found: null
    property bool searching: false
    property var undoing: null
    property int slide: 0
    property var aside: ({})
    property string query: ""

    readonly property var colors: {
        const result = {};
        for (const one of calendars) result[one.id] = one.color;
        return result;
    }
    readonly property var writable: calendars.filter(one => one.role === "owner" || one.role === "writer")
    readonly property string me: (calendars.find(one => one.main) || { "id": "" }).id

    readonly property var upcoming: {
        const events = between(today, today + 14).filter(event => !event.band && event.end > now && !declined(event));
        const next = events.find(event => event.start > now - 600000);
        return next || events[0] || null;
    }
    readonly property string problemText: explain(problem)

    function explain(code) {
        if (!plugin) return "";
        switch (code) {
        case "": return "";
        case "offline": return plugin.t("offline", "Google can't be reached");
        case "expired":
        case "signed_out": return plugin.t("expired", "Your sign-in has ended, sign in again");
        case "api_off": return plugin.t("api_off", "The Google Calendar API is turned off in your Google project");
        case "busy": return plugin.t("busy", "Google is busy, try again in a few minutes");
        case "scopes": return plugin.t("scopes", "Tick every box on Google's page, so your events can be shown and changed");
        case "bad_client": return plugin.t("bad_client", "Google doesn't know this client, set it up again");
        case "bad_file": return plugin.t("bad_file", "This is not the file from Google");
        case "wrong_kind": return plugin.t("wrong_kind", "This client is for a web app, choose Desktop app instead");
        case "bad_id": return plugin.t("bad_id", "This is not a client ID, it ends in .apps.googleusercontent.com");
        case "denied": return plugin.t("denied", "You declined on Google's page");
        case "timeout": return plugin.t("timeout", "The sign-in took too long");
        case "gone": return plugin.t("gone", "This event no longer exists");
        default: return plugin.t("refused", "Google refused this");
        }
    }

    function call(ask, done, onLine) {
        const options = {
            "input": JSON.stringify(ask),
            "timeout": ask.do === "login" ? 660000 : 90000,
            "onExit": (code, out, err) => {
                if (err.trim() !== "") plugin.log.warn(ask.do + ": " + err.trim().split("\n").pop());
                missing = code === -1;
                let reply = { "error": missing ? "missing" : "refused", "message": "" };
                if (code === 0) reply = out.trim() === "" ? {} : JSON.parse(out);
                done(reply);
            }
        };
        if (onLine) options.onLine = onLine;
        return plugin.run(["python3", "-I", plugin.path + "/gcal.py", plugin.dataDir, plugin.cacheDir], options);
    }

    function start() {
        if (!allowed) return;
        call({ "do": "status" }, reply => {
            if (reply.error) return;
            account = reply;
            if (!reply.account) return;
            call({ "do": "cached" }, cache => {
                if (cache.events && updated === 0) {
                    calendars = cache.calendars;
                    store(cache.events, cache.months);
                    updated = cache.time;
                }
                loadedAt = {};
                ensure();
            });
        });
    }

    function stop() {
        if (signInJob) signInJob.stop();
        signingIn = false;
        signInJob = null;
        loading = false;
        saving = false;
        writes = 0;
    }

    function setClient(ask, done) {
        call(Object.assign({ "do": "client" }, ask), reply => {
            problem = reply.error || "";
            if (!reply.error) account = reply;
            done(!reply.error);
        });
    }

    function forgetClient() {
        problem = "";
        account = Object.assign({}, account, { "client": false });
    }

    function signIn() {
        if (signingIn) return;
        problem = "";
        signInUrl = "";
        signingIn = true;
        let last = "";
        signInJob = call({
            "do": "login",
            "done": plugin.t("page_done", "Google Calendar is connected. You can close this page."),
            "failed": plugin.t("page_failed", "Google Calendar was not connected. You can close this page.")
        }, reply => {
            signingIn = false;
            signInJob = null;
            const result = last !== "" ? JSON.parse(last) : reply;
            problem = result.done ? "" : (result.error || "refused");
            detail = result.message || "";
            if (!result.done) return;
            clear();
            account = Object.assign({}, account, { "account": true });
            ensure();
        }, line => {
            last = line;
            const said = JSON.parse(line);
            if (!said.url) return;
            signInUrl = said.url;
            plugin.openUrl(said.url);
        });
    }

    function cancelSignIn() {
        if (signInJob) signInJob.stop();
        signInJob = null;
        signingIn = false;
    }

    function signOut() {
        clear();
        account = Object.assign({}, account, { "account": false });
        call({ "do": "logout" }, () => {});
    }

    function clear() {
        problem = "";
        calendars = [];
        months = {};
        overrides = {};
        loadedAt = {};
        updated = 0;
        opened = null;
        draft = null;
        asking = null;
        closeSearch();
    }

    function decorate(event) {
        if (event.allDay) {
            event.first = Dates.parseDay(event.start);
            event.last = Math.max(event.first, Dates.parseDay(event.end) - 1);
            event.band = true;
        } else {
            event.first = Dates.num(new Date(event.start));
            event.last = Dates.num(new Date(Math.max(event.start, event.end - 1)));
            event.band = event.end - event.start >= Dates.DAY;
        }
        event.key = event.cal + " " + event.id;
        return event;
    }

    function store(events, range) {
        const next = Object.assign({}, months);
        const list = events.map(decorate);
        for (let index = range[0]; index <= range[1]; index++) {
            const from = Dates.monthStart(index);
            const to = Dates.monthStart(index + 1);
            next[index] = list.filter(event => event.first < to && event.last >= from);
        }
        if (JSON.stringify(next) !== JSON.stringify(months)) months = next;
    }

    function ensure() {
        if (!connected || loading) return;
        const current = Dates.month(today);
        const ranges = [[current - 1, current + 2]].concat(wanted ? [wanted] : []);
        for (const range of ranges) {
            const stale = [];
            for (let index = range[0]; index <= range[1]; index++) if (!(loadedAt[index] > Date.now() - 240000)) stale.push(index);
            if (stale.length > 0) {
                load(stale[0], stale[stale.length - 1]);
                return;
            }
        }
        tried = Date.now();
    }

    function load(from, to) {
        loading = true;
        const marks = loadedAt;
        call({
            "do": "load",
            "from": Dates.iso(Dates.at(Dates.monthStart(from), 0)),
            "to": Dates.iso(Dates.at(Dates.monthStart(to + 1), 0)),
            "months": [from, to],
            "keep": from <= Dates.month(today) && to >= Dates.month(today) + 1 && to - from < 12
        }, reply => {
            loading = false;
            tried = Date.now();
            if (!account || !account.account) return;
            problem = reply.error || "";
            detail = reply.message || "";
            if (reply.error) {
                overrides = {};
                return;
            }
            if (marks !== loadedAt) {
                ensure();
                return;
            }
            updated = Date.now();
            for (let index = from; index <= to; index++) loadedAt[index] = updated;
            if (JSON.stringify(calendars) !== JSON.stringify(reply.calendars)) calendars = reply.calendars;
            store(reply.events, [from, to]);
            if (writes === 0) overrides = {};
            ensure();
        });
    }

    function refresh() {
        loadedAt = {};
        ensure();
    }

    function want(from, to) {
        wanted = [Dates.month(from), Dates.month(to)];
        ensure();
    }

    function rethink() {
        if (windowShown || popupShown) ensure();
        else wanted = null;
    }

    function copy(text) {
        if (allowed) Quickshell.execDetached(["wl-copy", "--", text]);
    }

    function isLoaded(from, to) {
        for (let index = Dates.month(from); index <= Dates.month(to); index++) if (!months[index]) return false;
        return true;
    }

    function between(from, to) {
        const seen = {};
        const result = [];
        const off = {};
        for (const one of calendars) if (!one.on) off[one.id] = true;
        const take = event => {
            const changed = overrides[event.key];
            if (seen[event.key] || off[event.cal] || changed === null) return;
            seen[event.key] = true;
            const shown = changed || event;
            if (shown.first <= to && shown.last >= from) result.push(shown);
        };
        for (let index = Dates.month(from); index <= Dates.month(to); index++) for (const event of months[index] || []) take(event);
        for (const key in overrides) if (overrides[key]) take(overrides[key]);
        return Dates.sorted(result);
    }

    function marks(from, to) {
        const result = {};
        for (const event of between(from, to)) {
            if (declined(event)) continue;
            for (let index = Math.max(from, event.first); index <= Math.min(to, event.last); index++) (result[index] = result[index] || []).push(event);
        }
        return result;
    }

    function dots(events) {
        const result = [];
        for (const event of events || []) {
            const color = String(tone(event));
            if (result.length < 3 && result.indexOf(color) < 0) result.push(color);
        }
        return result;
    }

    function setShown(calendar, on) {
        calendars = calendars.map(one => one.id === calendar.id ? Object.assign({}, one, { "on": on }) : one);
        call({ "do": "show", "id": calendar.id, "on": on }, () => { if (on) refresh(); });
    }

    function adjust(hex) {
        const color = Qt.color(hex);
        const dark = plugin.theme.base.hslLightness < 0.5;
        const saturation = color.hslSaturation < 0.12 ? color.hslSaturation : Math.min(0.64, Math.max(0.35, color.hslSaturation));
        return Qt.hsla(Math.max(0, color.hslHue), saturation, (dark ? 0.66 : 0.5) + (color.hslLightness - 0.5) * 0.4, 1);
    }

    function tone(event) {
        return adjust(palette[event.color] || colors[event.cal] || "#4285f4");
    }

    readonly property color line: Qt.alpha(plugin.theme.subtext0, 0.18)
    readonly property color faint: Qt.alpha(plugin.theme.subtext0, 0.6)

    function mix(color, other, amount) {
        return Qt.rgba(color.r + (other.r - color.r) * amount, color.g + (other.g - color.g) * amount, color.b + (other.b - color.b) * amount, 1);
    }

    function ink(color) {
        const linear = part => part <= 0.04045 ? part / 12.92 : Math.pow((part + 0.055) / 1.055, 2.4);
        const light = one => 0.2126 * linear(one.r) + 0.7152 * linear(one.g) + 0.0722 * linear(one.b) + 0.05;
        const contrast = one => Math.max(light(one), light(color)) / Math.min(light(one), light(color));
        return contrast(plugin.theme.base) > contrast(plugin.theme.text) ? plugin.theme.base : plugin.theme.text;
    }

    function answer(event) {
        const own = event.guests.find(guest => guest.self);
        return own ? own.answer : "";
    }

    function declined(event) {
        return answer(event) === "declined";
    }

    function title(event) {
        return event.title !== "" ? event.title : (roleOf(event.cal) === "freeBusyReader" ? plugin.t("busy_time", "Busy") : plugin.t("untitled", "(No title)"));
    }

    function roleOf(calendar) {
        return (calendars.find(one => one.id === calendar) || { "role": "reader" }).role;
    }

    function canChange(event) {
        return (roleOf(event.cal) === "owner" || roleOf(event.cal) === "writer") && !event.locked && ["birthday", "fromGmail", "workingLocation"].indexOf(event.type) < 0;
    }

    function canEdit(event) {
        return canChange(event) && (event.host.self || event.open || event.host.email === "" || event.host.email === event.cal);
    }

    function others(event) {
        return event.guests.filter(guest => !guest.self).length > 0;
    }

    function toggleWindow(screen) {
        if (windowShown && !leaving) leaving = true;
        else openWindow(today, screen);
    }

    function openWindow(target, screen) {
        dashboard.hide();
        windowScreen = screen || plugin.shell.focusedScreen;
        day = target;
        leaving = false;
        plugin.windows.open("calendar");
    }

    function openEvent(event, screen) {
        openWindow(event.first, screen);
        opened = { "event": event };
    }

    function setView(name) {
        view = name;
        closeSearch();
        plugin.setSetting("view", name);
    }

    function step(direction) {
        slide = direction;
        if (view === "day") day += direction;
        else if (view === "week") day += direction * 7;
        else if (view === "year") day = Dates.addMonths(day, direction * 12);
        else day = Dates.addMonths(day, direction);
    }

    function search(text) {
        query = text;
        if (text.trim() === "") {
            closeSearch();
            return;
        }
        searching = true;
        call({
            "do": "search",
            "text": text.trim(),
            "from": Dates.iso(Dates.at(today - 365, 0)),
            "to": Dates.iso(Dates.at(today + 730, 0))
        }, reply => {
            if (query !== text) return;
            searching = false;
            if (reply.error) say(explain(reply.error));
            else found = Dates.sorted(reply.events.map(decorate)).sort((a, b) => a.first - b.first);
        });
    }

    function closeSearch() {
        query = "";
        found = null;
        searching = false;
    }

    function say(text, undo) {
        message = "";
        undoing = undo || null;
        message = text;
    }

    function create(target, from, to, allDay, endDay) {
        if (writable.length === 0) {
            say(plugin.t("no_writable", "You can't add events to any of these calendars"));
            return;
        }
        opened = null;
        const last = writable.find(one => one.id === plugin.setting("calendar", ""));
        draft = {
            "event": null, "cal": (last || writable.find(one => one.main) || writable[0]).id, "title": "", "allDay": allDay === true,
            "day": target, "from": from, "endDay": endDay !== undefined ? endDay : (to > 1439 ? target + 1 : target), "to": to % 1440, "quick": true, "rule": "", "color": "", "place": "", "desc": "",
            "guests": [], "minutes": null, "meet": false
        };
    }

    function createNow() {
        const hour = new Date(now).getHours();
        const target = view === "week" && today >= Dates.weekStart(day, firstDay) && today < Dates.weekStart(day, firstDay) + 7 ? today : day;
        create(target, Math.min(23, hour + 1) * 60, Math.min(23, hour + 1) * 60 + 60, false);
        expand({});
    }

    function expand(form) {
        if (draft !== null) draft = Object.assign({}, draft, form, { "quick": false });
    }

    function duplicate(event) {
        const copy = formOf(event);
        if (!writable.some(one => one.id === event.cal)) copy.cal = (writable.find(one => one.main) || writable[0]).id;
        opened = null;
        draft = Object.assign(copy, { "event": null });
    }

    function edit(event) {
        opened = null;
        draft = formOf(event);
    }

    function formOf(event) {
        return {
            "event": event, "cal": event.cal, "title": event.title, "allDay": event.allDay,
            "day": event.first, "from": event.allDay ? 540 : Dates.minutes(event.start),
            "endDay": event.allDay ? event.last : Dates.num(new Date(event.end)), "to": event.allDay ? 600 : Dates.minutes(event.end),
            "rule": "", "color": event.color, "place": event.place, "desc": event.desc,
            "guests": event.guests.filter(guest => !guest.self).map(guest => guest.email), "minutes": event.minutes, "quick": false, "meet": event.ownMeet
        };
    }

    function times(form) {
        if (form.allDay) return { "start": Dates.dayText(form.day), "end": Dates.dayText(form.endDay + 1) };
        return { "start": Dates.iso(Dates.at(form.day, form.from)), "end": Dates.iso(Dates.at(form.endDay, form.to)) };
    }

    function submit(before, form, done) {
        const event = before.event;
        const fields = {};
        const known = event ? before : { "place": "", "desc": "", "color": "", "rule": "", "minutes": null, "guests": [], "meet": false };
        for (const key of ["title", "place", "desc", "color", "rule", "minutes", "guests", "meet"]) {
            if (JSON.stringify(known[key]) !== JSON.stringify(form[key])) fields[key] = form[key];
        }
        const from = times(before);
        const to = times(form);
        if (!event || from.start !== to.start || from.end !== to.end) Object.assign(fields, to);
        if (!event) plugin.setSetting("calendar", form.cal);
        const ask = { "do": "save", "cal": event ? event.cal : form.cal, "to": form.cal, "me": me, "fields": fields };
        if (event && Object.keys(fields).length === 0 && form.cal === event.cal) {
            done(true);
            return;
        }
        decide("save", event, ask, form.guests.length > 0, done);
    }

    function move(event, start, end, allDay) {
        const changed = decorate(Object.assign({}, event, { "start": start, "end": end }));
        overrides = Object.assign({}, overrides, { [event.key]: changed });
        const fields = allDay ? { "start": start, "end": end } : { "start": Dates.iso(start), "end": Dates.iso(end) };
        const ask = { "do": "save", "cal": event.cal, "to": event.cal, "me": me, "fields": fields };
        decide("save", event, ask, others(event), saved => {
            if (!saved) {
                restore(event.key);
                return;
            }
            if (ask.scope === "following") return;
            const old = allDay ? { "start": event.start, "end": event.end } : { "start": Dates.iso(event.start), "end": Dates.iso(event.end) };
            say(plugin.t("moved", "Event moved"), () => {
                overrides = Object.assign({}, overrides, { [event.key]: event });
                write(Object.assign({}, ask, { "fields": old, "seen": fields.start }), () => {});
            });
        });
    }

    function paint(event, color) {
        overrides = Object.assign({}, overrides, { [event.key]: Object.assign({}, event, { "color": color }) });
        decide("save", event, { "do": "save", "cal": event.cal, "to": event.cal, "me": me, "fields": { "color": color } }, false, saved => {
            if (!saved) restore(event.key);
        });
    }

    function showOnly(calendar) {
        const alone = calendars.every(one => one.on === (one.id === calendar.id));
        const before = calendars;
        const wantedOn = one => alone ? (Object.keys(aside).length > 0 ? aside[one.id] === true : one.role === "owner" || one.role === "writer") : one.id === calendar.id;
        const wasOn = calendars.reduce((all, one) => Object.assign(all, { [one.id]: one.on }), {});
        calendars = calendars.map(one => Object.assign({}, one, { "on": wantedOn(one) }));
        if (!alone) aside = wasOn;
        call({ "do": "show", "all": calendars.reduce((all, one) => Object.assign(all, { [one.id]: one.on }), {}) }, () => {
            if (calendars.some((one, index) => one.on && !before[index].on)) refresh();
        });
    }

    function discard() {
        asking = { "kind": "discard", "event": null, "ask": {}, "guests": false, "done": sure => { if (sure) draft = null; } };
    }

    function shift(event, days) {
        if (event.allDay) {
            move(event, Dates.dayText(event.first + days), Dates.dayText(Dates.parseDay(event.end) + days), true);
            return;
        }
        const start = Dates.at(Dates.num(new Date(event.start)) + days, Dates.minutes(event.start));
        move(event, start, start + event.end - event.start, false);
    }

    function remove(event) {
        opened = null;
        decide("delete", event, { "do": "delete", "cal": event.cal }, others(event) && event.host.self, () => {});
    }

    function respond(event, reply) {
        const guests = event.guests.map(guest => guest.self ? Object.assign({}, guest, { "answer": reply }) : guest);
        const changed = Object.assign({}, event, { "guests": guests });
        overrides = Object.assign({}, overrides, { [event.key]: changed });
        opened = Object.assign({}, opened, { "event": changed });
        write({ "do": "respond", "cal": event.cal, "id": event.id, "series": event.series, "answer": reply, "scope": "one" }, saved => {
            if (!saved) restore(event.key);
        });
    }

    function restore(key) {
        const next = Object.assign({}, overrides);
        delete next[key];
        overrides = next;
    }

    function decide(kind, event, ask, guests, done) {
        if (event) {
            Object.assign(ask, { "id": event.id, "series": event.series, "zone": event.zone, "seen": event.allDay ? event.start : Dates.iso(event.start) });
            const held = Object.assign({}, overrides)[event.key];
            const original = held ? originalOf(event) : event;
            ask.seen = original.allDay ? original.start : Dates.iso(original.start);
        }
        if (kind === "delete" || guests || (event && event.series !== "")) {
            asking = { "kind": kind, "event": event, "ask": ask, "guests": guests, "done": done, "whole": "rule" in (ask.fields || {}) };
            return;
        }
        write(ask, done);
    }

    function originalOf(event) {
        for (const index in months) for (const one of months[index]) if (one.key === event.key) return one;
        return event;
    }

    function settle(scope, tell) {
        const { kind, event, ask, done } = asking;
        asking = null;
        if (kind === "discard") {
            done(true);
            return;
        }
        ask.scope = scope;
        ask.tell = tell;
        if (kind === "delete") overrides = Object.assign({}, overrides, { [event.key]: null });
        write(ask, saved => {
            if (!saved && kind === "delete") restore(event.key);
            done(saved);
        });
    }

    function dismiss() {
        const { done } = asking;
        asking = null;
        done(false);
    }

    function write(ask, done) {
        writes++;
        saving = true;
        call(ask, reply => {
            writes = Math.max(0, writes - 1);
            saving = writes > 0;
            if (reply.error) {
                if (reply.error === "expired" || reply.error === "signed_out") problem = reply.error;
                say(explain(reply.error) + (reply.error === "refused" && reply.message ? ": " + reply.message : ""));
            } else {
                message = "";
            }
            done(!reply.error);
            refresh();
        });
    }

    function ruleOf(event, done) {
        call({ "do": "rule", "cal": event.cal, "series": event.series }, reply => {
            if (reply.error) say(explain(reply.error));
            done(reply.rule || "");
        });
    }

    function remind() {
        const from = remindedUntil;
        remindedUntil = now;
        if (from === 0 || !connected || !plugin.setting("reminders")) return;
        const defaults = {};
        for (const one of calendars) defaults[one.id] = one.minutes;
        for (const event of between(today, today + 28)) {
            if (declined(event)) continue;
            const start = event.allDay ? Dates.at(event.first, 0) : event.start;
            const end = event.allDay ? Dates.at(event.last + 1, 0) : event.end;
            const due = (event.minutes || (event.allDay ? [] : defaults[event.cal]) || []).some(before => start - before * 60000 > from && start - before * 60000 <= now);
            if (due && Math.max(end, start + 60000) > now) announce(event);
        }
    }

    function announce(event) {
        const buttons = [{ "text": plugin.t("show", "Show"), "onClicked": () => openEvent(event, null) }];
        if (event.meet !== "") buttons.unshift({ "text": plugin.t("join", "Join"), "onClicked": () => plugin.openUrl(event.meet) });
        const lines = [Dates.range(event, locale, twelve)].concat(event.place !== "" ? [event.place] : []);
        plugin.notify(title(event), lines.join("\n").replace(/&/g, "&amp;").replace(/</g, "&lt;"), { "icon": "x-office-calendar", "buttons": buttons });
    }

    function minuteText(minutes) {
        if (minutes === 0) return plugin.t("at_start", "When it starts");
        const unit = minutes % 1440 === 0 ? ["days", 1440] : (minutes % 60 === 0 ? ["hours", 60] : ["minutes", 1]);
        const names = { "days": "{n} d before", "hours": "{n} h before", "minutes": "{n} min before" };
        return plugin.t(unit[0] + "_before", names[unit[0]]).replace("{n}", minutes / unit[1]);
    }

    onLoaded: {
        view = plugin.setting("view", "week");
        begun = true;
        start();
    }
    onUnloading: stop()
    onAllowedChanged: {
        if (!begun) return;
        stop();
        if (allowed) start();
    }
    onNowChanged: {
        remind();
        if (watched && !loading && now - tried > (problem === "offline" ? 50000 : 290000)) refresh();
    }
    onTodayChanged: if (day === today - 1) day = today
    onWindowShownChanged: rethink()
    onPopupShownChanged: rethink()
    onConnectedChanged: {
        if (connected) return;
        if (asking !== null) dismiss();
        opened = null;
        draft = null;
        closeSearch();
    }

    Shell.ScreenToggleController {
        id: dashboard
    }

    Connections {
        target: Shell.DashboardController
        enabled: root.plugin !== null && root.plugin.setting("replaceCalendar")

        function onIsVisibleChanged() {
            if (!Shell.DashboardController.isVisible) return;
            const screen = Shell.DashboardController.screen;
            Shell.DashboardController.hide();
            root.leaving = true;
            dashboard.toggle(screen);
        }
    }

    Connections {
        target: root.plugin ? root.plugin.shell : null

        function onOpenWindowsChanged() {
            if (root.plugin.shell.openWindows.some(name => name !== "calendar")) {
                dashboard.hide();
                root.leaving = true;
            }
        }

        function onLockedChanged() {
            dashboard.hide();
            root.leaving = true;
        }
    }

    IdleLazyLoader {
        wanted: dashboard.isVisible

        CalendarDashboard {
            main: root
        }
    }
}
