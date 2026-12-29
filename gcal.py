import base64
import datetime as dt
import fcntl
import gzip
import hashlib
import html
import html.parser
import http.client
import http.server
import json
import os
import random
import re
import secrets
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
import zoneinfo
from concurrent.futures import ThreadPoolExecutor

SIGN_IN = "https://accounts.google.com/o/oauth2/v2/auth"
OAUTH = "https://oauth2.googleapis.com"
API = "https://www.googleapis.com/calendar/v3"
SCOPES = [
    "https://www.googleapis.com/auth/calendar.events",
    "https://www.googleapis.com/auth/calendar.calendarlist.readonly",
]
WAIT_FOR_BROWSER = 600
MAX_ANSWER = 32 * 1024 * 1024
MAX_PAGES = 10

PERSON = "email,displayName,self"
EVENT = (
    "id,status,htmlLink,summary,description,location,colorId,start,end,recurringEventId,originalStartTime,"
    f"transparency,hangoutLink,eventType,guestsCanModify,locked,reminders,attendeesOmitted,organizer({PERSON}),"
    f"attendees({PERSON},responseStatus,organizer,optional,resource),conferenceData(entryPoints(entryPointType,uri))"
)
CARRIED = (
    "summary", "description", "location", "colorId", "attendees", "reminders", "transparency", "visibility",
    "guestsCanInviteOthers", "guestsCanModify", "guestsCanSeeOtherGuests", "conferenceData", "recurrence",
)
MEETING = re.compile(
    r"https://(?:meet\.google\.com/[a-z-]+|[\w.-]*zoom\.us/(?:j|my|s)/|teams\.microsoft\.com/(?:l/meetup-join|meet)/"
    r"|teams\.live\.com/meet/|[\w.-]*webex\.com/|meet\.jit\.si/)[^\s<>\"']*"
)
DAYS = ["MO", "TU", "WE", "TH", "FR", "SA", "SU"]

data_dir = sys.argv[1]
cache_dir = sys.argv[2]
own_dir = os.path.dirname(os.path.realpath(__file__))
account_file = os.path.join(data_dir, "account.json")
shown_file = os.path.join(data_dir, "shown.json")
cache_file = os.path.join(cache_dir, "calendar.json")

zoneinfo.reset_tzpath([*zoneinfo.TZPATH, "/etc/zoneinfo", "/usr/share/zoneinfo"])


class Problem(Exception):
    def __init__(self, code, message=""):
        super().__init__(message)
        self.code = code


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *_):
        return None


opener = urllib.request.build_opener(NoRedirect)


def answer(value):
    print(json.dumps(value), flush=True)


def read_json(path):
    try:
        with open(path, encoding="utf-8") as file:
            value = json.load(file)
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def write_json(path, value):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    draft = f"{path}.{os.getpid()}"
    with os.fdopen(os.open(draft, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as file:
        json.dump(value, file)
    os.replace(draft, path)


def remove(path):
    try:
        os.remove(path)
    except FileNotFoundError:
        pass


def client():
    for folder in (data_dir, own_dir):
        found = read_json(os.path.join(folder, "client.json"))
        if found.get("id"):
            return found
    return {}


def request(url, method="GET", body=None, headers=None):
    ask = urllib.request.Request(url, data=body, method=method, headers={"Accept-Encoding": "gzip", **(headers or {})})
    try:
        with opener.open(ask, timeout=20) as reply:
            status, raw, packed = reply.status, reply.read(MAX_ANSWER), reply.headers.get("Content-Encoding") == "gzip"
    except urllib.error.HTTPError as error:
        with error:
            status, raw, packed = error.code, error.read(MAX_ANSWER), error.headers.get("Content-Encoding") == "gzip"
    except (OSError, ValueError, http.client.HTTPException) as error:
        raise Problem("offline", str(getattr(error, "reason", error))) from None
    try:
        value = json.loads(gzip.decompress(raw) if packed else raw) if raw else {}
    except (OSError, EOFError, ValueError):
        value = None
    if status < 300 and not isinstance(value, dict):
        raise Problem("offline", "unreadable answer")
    return status, value if isinstance(value, dict) else {}


def oauth(fields):
    app = client()
    if not app:
        raise Problem("no_client")
    form = {"client_id": app["id"], **fields}
    if app.get("secret"):
        form["client_secret"] = app["secret"]
    status, value = request(f"{OAUTH}/token", "POST", urllib.parse.urlencode(form).encode(),
                            {"Content-Type": "application/x-www-form-urlencoded"})
    if status == 200 and value.get("access_token"):
        return value
    reason = value.get("error")
    if reason == "invalid_grant":
        raise Problem("expired")
    if reason in ("invalid_client", "unauthorized_client", "deleted_client"):
        raise Problem("bad_client", str(value.get("error_description") or reason))
    raise Problem("offline" if status >= 500 else "refused", str(value.get("error_description") or reason or status))


def token(rejected=None):
    with open(os.path.join(data_dir, "lock"), "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        account = read_json(account_file)
        if not account.get("refresh"):
            raise Problem("signed_out")
        if account.get("access") and account["access"] != rejected and account.get("until", 0) > time.time() + 60:
            return account["access"]
        value = oauth({"grant_type": "refresh_token", "refresh_token": account["refresh"]})
        account.update(access=value["access_token"], until=time.time() + int(value.get("expires_in", 3600)))
        account["refresh"] = value.get("refresh_token") or account["refresh"]
        write_json(account_file, account)
        return account["access"]


def api(path, query=None, method="GET", body=None):
    url = API + path + ("?" + urllib.parse.urlencode(query, doseq=True) if query else "")
    data = None if body is None else json.dumps(body).encode()
    rejected = None
    for attempt in range(4):
        access = token(rejected)
        status, value = request(url, method, data, {"Authorization": f"Bearer {access}", "Content-Type": "application/json"})
        if status < 300:
            return value
        error = value.get("error") if isinstance(value.get("error"), dict) else {}
        reasons = [one.get("reason") for one in error.get("errors", []) if isinstance(one, dict)]
        text = str(error.get("message") or f"HTTP {status}")
        if status == 401 and rejected is None:
            rejected = access
            continue
        slow = status == 429 or status >= 500 or "rateLimitExceeded" in reasons or "userRateLimitExceeded" in reasons
        if slow and attempt < 3:
            time.sleep(2 ** attempt * 0.5 + random.random() * 0.5)
            continue
        if status == 401:
            raise Problem("expired")
        if "accessNotConfigured" in reasons or "has not been used in project" in text:
            raise Problem("api_off", text)
        if "insufficientPermissions" in reasons:
            raise Problem("scopes")
        if status in (404, 410):
            raise Problem("gone")
        raise Problem("busy" if slow else "refused", text)
    raise Problem("busy")


def calendar_path(calendar, event=""):
    return f"/calendars/{urllib.parse.quote(calendar, safe='')}/events" + (f"/{urllib.parse.quote(event, safe='')}" if event else "")


def pages(path, query):
    items, first = [], {}
    for _ in range(MAX_PAGES):
        value = api(path, query)
        first = first or value
        items += [one for one in value.get("items", []) if isinstance(one, dict)]
        if not value.get("nextPageToken"):
            break
        query = {**query, "pageToken": value["nextPageToken"]}
    return items, first


class Plain(html.parser.HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []
        self.link = None

    def handle_starttag(self, tag, attrs):
        if tag in ("br", "p", "div", "li", "ul", "ol", "tr"):
            self.parts.append("\n" + ("• " if tag == "li" else ""))
        elif tag == "a":
            self.link = (dict(attrs).get("href") or "", len(self.parts))

    def handle_endtag(self, tag):
        if tag == "a" and self.link:
            target, at = self.link
            shown = "".join(self.parts[at:]).strip()
            if target.startswith("http") and shown and shown.rstrip("/") not in target:
                self.parts.append(f" ({target})")
            self.link = None

    def handle_data(self, data):
        self.parts.append(data)


def plain(text):
    if not re.search(r"<[a-zA-Z/][^>]*>|&\w+;|&#\d+;", text):
        return text.strip()
    parser = Plain()
    parser.feed(text)
    parser.close()
    return re.sub(r"\n{3,}", "\n\n", "".join(parser.parts).replace("\xa0", " ")).strip()


def moment(value):
    if not isinstance(value, dict):
        return None
    if value.get("date"):
        return dt.date.fromisoformat(value["date"])
    if value.get("dateTime"):
        return dt.datetime.fromisoformat(value["dateTime"].replace("Z", "+00:00"))
    return None


def person(value):
    return {"email": str(value.get("email") or ""), "name": str(value.get("displayName") or ""), "self": value.get("self") is True}


def slim(event, calendar):
    if event.get("status") == "cancelled" or not event.get("id"):
        return None
    try:
        start, end = moment(event.get("start")), moment(event.get("end"))
        if start is None or end is None or isinstance(start, dt.datetime) != isinstance(end, dt.datetime):
            return None
        whole = not isinstance(start, dt.datetime)
        times = [start.isoformat(), end.isoformat()] if whole else [round(start.timestamp() * 1000), round(end.timestamp() * 1000)]
    except (ValueError, OverflowError, TypeError, AttributeError):
        return None
    description, place = str(event.get("description") or ""), str(event.get("location") or "")
    video = [str(one.get("uri") or "") for one in (event.get("conferenceData") or {}).get("entryPoints", []) if one.get("entryPointType") == "video"]
    found = MEETING.search(html.unescape(place + " " + description))
    meeting = next((link for link in [str(event.get("hangoutLink") or ""), *video, found.group(0) if found else ""] if link.startswith("https://")), "")
    reminders = event.get("reminders") or {}
    link = str(event.get("htmlLink") or "")
    guests = [{
        **person(one),
        "answer": str(one.get("responseStatus") or "needsAction"),
        "host": one.get("organizer") is True,
        "optional": one.get("optional") is True,
    } for one in event.get("attendees", []) if isinstance(one, dict) and not one.get("resource")]
    return {
        "id": event["id"],
        "cal": calendar,
        "title": str(event.get("summary") or ""),
        "desc": plain(description),
        "place": place,
        "allDay": whole,
        "start": times[0],
        "end": times[1],
        "zone": str((event.get("start") or {}).get("timeZone") or ""),
        "color": str(event.get("colorId") or ""),
        "link": link if link.startswith("https://") else "",
        "meet": meeting,
        "ownMeet": bool(event.get("hangoutLink") or video),
        "guests": guests,
        "moreGuests": event.get("attendeesOmitted") is True,
        "host": person(event.get("organizer") or {}),
        "series": str(event.get("recurringEventId") or ""),
        "type": str(event.get("eventType") or "default"),
        "free": event.get("transparency") == "transparent",
        "open": event.get("guestsCanModify") is True,
        "locked": event.get("locked") is True,
        "minutes": None if reminders.get("useDefault", True) else sorted(
            int(one["minutes"]) for one in reminders.get("overrides", []) if one.get("method") == "popup" and isinstance(one.get("minutes"), int)),
    }


def calendars(shown):
    items, _ = pages("/users/me/calendarList", {"maxResults": 250})
    result = []
    for one in items:
        if not one.get("id") or one.get("deleted"):
            continue
        color = str(one.get("backgroundColor") or "")
        result.append({
            "id": one["id"],
            "name": str(one.get("summaryOverride") or one.get("summary") or one["id"]),
            "color": color if re.fullmatch(r"#[0-9a-fA-F]{6}", color) else "#4285f4",
            "role": str(one.get("accessRole") or "reader"),
            "main": one.get("primary") is True,
            "on": bool(shown[one["id"]]) if one["id"] in shown else one.get("selected") is True,
            "zone": str(one.get("timeZone") or ""),
            "minutes": sorted(int(r["minutes"]) for r in one.get("defaultReminders", []) if r.get("method") == "popup" and isinstance(r.get("minutes"), int)),
        })
    order = {"owner": 0, "writer": 1}
    return sorted(result, key=lambda one: (not one["main"], order.get(one["role"], 2), one["name"].casefold()))


def gather(chosen, query):
    def one(calendar):
        try:
            items, _ = pages(calendar_path(calendar["id"]), {**query, "singleEvents": "true", "fields": f"nextPageToken,items({EVENT})"})
            return [event for event in (slim(item, calendar["id"]) for item in items) if event]
        except Problem as problem:
            if problem.code not in ("gone", "refused"):
                raise
            calendar["failed"] = True
            return []

    with ThreadPoolExecutor(6) as pool:
        return [event for events in pool.map(one, chosen) for event in events]


def show(ask):
    write_json(shown_file, {**read_json(shown_file), **(ask.get("all") or {ask["id"]: ask["on"]})})
    return {}


def load(ask):
    found = calendars(read_json(shown_file))
    events = gather([one for one in found if one["on"]], {"timeMin": ask["from"], "timeMax": ask["to"], "maxResults": 2500})
    result = {"calendars": found, "events": events}
    if ask.get("keep") and os.path.exists(account_file):
        write_json(cache_file, {**result, "months": ask["months"], "time": round(time.time() * 1000)})
    return result


def search(ask):
    found = [one for one in calendars(read_json(shown_file)) if one["on"]]
    events = gather(found, {"q": ask["text"], "timeMin": ask["from"], "timeMax": ask["to"], "maxResults": 100, "orderBy": "startTime"})
    return {"events": events}


def local_zone():
    spots = [os.environ.get("TZ", "").lstrip(":")]
    path = os.path.realpath("/etc/localtime")
    if "zoneinfo/" in path:
        spots.append(re.sub(r"^(posix|right)/", "", path.split("zoneinfo/", 1)[1]))
    try:
        with open("/etc/timezone", encoding="utf-8") as file:
            spots.append(file.read().strip())
    except OSError:
        pass
    return next((spot for spot in spots if spot and zone(spot)), "")


def zone(name):
    try:
        return zoneinfo.ZoneInfo(name) if name else None
    except (zoneinfo.ZoneInfoNotFoundError, ValueError, OSError):
        return None


def stamp(value, name):
    if isinstance(value, dt.datetime):
        return {"dateTime": value.isoformat(), "timeZone": name or None, "date": None}
    return {"date": value.isoformat(), "dateTime": None, "timeZone": None}


def parse(text):
    return dt.datetime.fromisoformat(text) if "T" in text else dt.date.fromisoformat(text)


def day_of(value):
    return value.date() if isinstance(value, dt.datetime) else value


def rule_parts(line):
    return [part.split("=", 1) for part in line.removeprefix("RRULE:").split(";") if "=" in part]


def rule_line(parts):
    return "RRULE:" + ";".join("=".join(part) for part in parts)


def map_rules(lines, change):
    return [rule_line(change(rule_parts(line))) if line.startswith("RRULE:") else line for line in lines]


def cut_rules(lines, before):
    if isinstance(before, dt.datetime):
        until = (before.astimezone(dt.timezone.utc) - dt.timedelta(seconds=1)).strftime("%Y%m%dT%H%M%SZ")
    else:
        until = (before - dt.timedelta(days=1)).strftime("%Y%m%d")
    return map_rules(lines, lambda parts: [part for part in parts if part[0] not in ("COUNT", "UNTIL")] + [["UNTIL", until]])


def shift_rules(lines, old, new):
    days = (new - old).days
    if days == 0:
        return lines

    def change(parts):
        kind = dict(parts).get("FREQ")
        result = []
        for key, value in parts:
            if key == "BYDAY" and kind == "WEEKLY":
                value = ",".join(DAYS[(DAYS.index(one) + days) % 7] if one in DAYS else one for one in value.split(","))
            elif key == "BYDAY" and re.fullmatch(r"-?\d(MO|TU|WE|TH|FR|SA|SU)", value):
                last = value.startswith("-1") and (new + dt.timedelta(days=7)).month != new.month
                value = ("-1" if last else str((new.day - 1) // 7 + 1)) + DAYS[new.weekday()]
            elif key == "BYMONTHDAY" and re.fullmatch(r"\d+", value):
                value = str(new.day)
            elif key == "BYMONTH" and re.fullmatch(r"\d+", value):
                value = str(new.month)
            result.append([key, value])
        return result

    return map_rules(lines, change)


def end_as_date(lines, whole):
    def change(parts):
        return [[key, value[:8] if whole else (value if "T" in value else value + "T235959Z")] if key == "UNTIL" else [key, value] for key, value in parts]

    return map_rules(lines, change)


def fill(fields, name, old=None):
    body = {}
    for key, target in (("title", "summary"), ("desc", "description"), ("place", "location")):
        if key in fields:
            body[target] = fields[key]
    if "start" in fields:
        body["start"], body["end"] = stamp(parse(fields["start"]), name), stamp(parse(fields["end"]), name)
    if "color" in fields:
        body["colorId"] = fields["color"] or None
    if "rule" in fields:
        body["recurrence"] = [fields["rule"]] if fields["rule"] else []
    if "minutes" in fields:
        chosen = fields["minutes"]
        body["reminders"] = {"useDefault": True, "overrides": []} if chosen is None else {
            "useDefault": False, "overrides": [{"method": "popup", "minutes": one} for one in chosen]
            + [one for one in ((old or {}).get("reminders") or {}).get("overrides", []) if one.get("method") != "popup"]}
    if "guests" in fields:
        known = {str(one.get("email", "")).lower(): one for one in (old or {}).get("attendees", [])}
        wanted = [mail.lower() for mail in fields["guests"]]
        body["attendees"] = [known.get(mail, {"email": mail}) for mail in wanted]
        body["attendees"] += [one for mail, one in known.items() if mail not in wanted and (one.get("resource") or one.get("self"))]
    if "meet" in fields:
        body["conferenceData"] = {"createRequest": {"requestId": uuid.uuid4().hex, "conferenceSolutionKey": {"type": "hangoutsMeet"}}} if fields["meet"] else None
    return body


def without_empty(value):
    return {key: without_empty(one) if isinstance(one, dict) else one for key, one in value.items() if one is not None}


def options(ask):
    return {"conferenceDataVersion": 1, "sendUpdates": "all" if ask.get("tell") else "none"}


def insert(calendar, body, query):
    body = {**without_empty(body), "id": uuid.uuid4().hex}
    try:
        return api(calendar_path(calendar), query, "POST", body)
    except Problem as problem:
        if problem.code != "refused" or "already exists" not in str(problem):
            raise
        return api(calendar_path(calendar, body["id"]))


def patch(calendar, event, body, query):
    return api(calendar_path(calendar, event), query, "PATCH", body)


def series_change(master, seen, fields, name):
    body = fill({key: value for key, value in fields.items() if key not in ("start", "end")}, name, master)
    rules = body.get("recurrence", master.get("recurrence", []))
    if "start" in fields:
        begin, finish = parse(fields["start"]), parse(fields["end"])
        origin, was = moment(master["start"]), parse(seen)
        place = zone(name)
        if place:
            begin, finish, origin, was = (one.astimezone(place) if isinstance(one, dt.datetime) else one for one in (begin, finish, origin, was))
        days = day_of(begin) - day_of(was)
        first = day_of(origin) + days
        if isinstance(begin, dt.datetime):
            start = dt.datetime.combine(first, begin.timetz())
            if place:
                start = dt.datetime.combine(first, begin.time(), place)
            length = finish.timestamp() - begin.timestamp()
            stop = (start.astimezone(dt.timezone.utc) + dt.timedelta(seconds=length)).astimezone(start.tzinfo)
        else:
            start, stop = first, first + (finish - begin)
        body["start"], body["end"] = stamp(start, name), stamp(stop, name)
        if "recurrence" not in body:
            rules = shift_rules(rules, day_of(origin), first)
        rules = end_as_date(rules, not isinstance(begin, dt.datetime))
    if rules != master.get("recurrence", []):
        body["recurrence"] = rules
    return body


def split(ask, name):
    calendar, query = ask["cal"], options(ask)
    one = api(calendar_path(calendar, ask["id"]))
    master = api(calendar_path(calendar, ask["series"]))
    at = moment(one.get("originalStartTime"))
    if at is None or at == moment(master["start"]):
        return None
    rules = master.get("recurrence", [])
    if ask["do"] == "save":
        fields = ask["fields"]
        whole = not isinstance(at, dt.datetime)
        length = moment(master["end"]) - moment(master["start"])
        place = zone(name)
        begin = at if whole or not place else at.astimezone(place)
        body = {key: master[key] for key in CARRIED if key in master}
        body["start"], body["end"] = stamp(begin, name), stamp(begin + length, name)
        count = next((int(value) for line in rules if line.startswith("RRULE:") for key, value in rule_parts(line) if key == "COUNT"), 0)
        if count and "rule" not in fields:
            until = at.isoformat() if not whole else f"{at.isoformat()}T00:00:00Z"
            past, _ = pages(calendar_path(calendar, ask["series"]) + "/instances", {"timeMax": until, "showDeleted": "true", "maxResults": 2500, "fields": "nextPageToken,items(originalStartTime)"})
            gone = sum(1 for item in past if (moment(item.get("originalStartTime")) or at) < at)
            body["recurrence"] = map_rules(rules, lambda parts: [[key, str(max(1, count - gone))] if key == "COUNT" else [key, value] for key, value in parts])
        body.update(series_change({**body, "attendees": master.get("attendees", [])}, ask["seen"], fields, name))
        added = insert(ask.get("to") or calendar, body, query)
        try:
            patch(calendar, ask["series"], {"recurrence": cut_rules(rules, at)}, query)
        except Problem:
            api(calendar_path(ask.get("to") or calendar, added["id"]), {"sendUpdates": "none"}, "DELETE")
            raise
    else:
        patch(calendar, ask["series"], {"recurrence": cut_rules(rules, at)}, query)
    return {}


def save(ask):
    calendar, fields, query = ask["cal"], ask["fields"], options(ask)
    if not ask.get("id"):
        name = local_zone() or ask.get("zone") or "UTC"
        body = fill(fields, name)
        if body.get("attendees") and ask.get("me"):
            body["attendees"].append({"email": ask["me"], "responseStatus": "accepted"})
        added = insert(calendar, body, query)
        return {"id": added.get("id", "")}
    name = ask.get("zone") or local_zone() or "UTC"
    if ask.get("scope") == "following" and split(ask, name) is not None:
        return {}
    whole_series = ask.get("scope") in ("all", "following") and ask.get("series")
    event = ask["series"] if whole_series else ask["id"]
    if ask.get("to") and ask["to"] != calendar:
        api(calendar_path(calendar, event) + "/move", {"destination": ask["to"], "sendUpdates": query["sendUpdates"]}, "POST")
        calendar = ask["to"]
    if not fields:
        return {}
    if whole_series:
        master = api(calendar_path(calendar, event))
        body = series_change(master, ask["seen"], fields, (master.get("start") or {}).get("timeZone") or name)
    else:
        body = fill(fields, name, api(calendar_path(calendar, event)) if "guests" in fields or "minutes" in fields else None)
    patch(calendar, event, body, query)
    return {"id": ask["id"]}


def delete(ask):
    if ask.get("scope") == "following" and split(ask, "") is not None:
        return {}
    event = ask["series"] if ask.get("scope") in ("all", "following") and ask.get("series") else ask["id"]
    try:
        api(calendar_path(ask["cal"], event), {"sendUpdates": "all" if ask.get("tell") else "none"}, "DELETE")
    except Problem as problem:
        if problem.code != "gone":
            raise
    return {}


def respond(ask):
    event = ask["series"] if ask.get("scope") == "all" and ask.get("series") else ask["id"]
    found = api(calendar_path(ask["cal"], event))
    mine = [{**one, "responseStatus": ask["answer"]} for one in found.get("attendees", []) if one.get("self")]
    if not mine:
        raise Problem("gone")
    if found.get("attendeesOmitted"):
        body = {"attendeesOmitted": True, "attendees": mine}
    else:
        body = {"attendees": [mine[0] if one.get("self") else one for one in found["attendees"]]}
    patch(ask["cal"], event, body, {"sendUpdates": "all"})
    return {}


def rule(ask):
    lines = api(calendar_path(ask["cal"], ask["series"]), {"fields": "recurrence"}).get("recurrence", [])
    return {"rule": next((line for line in lines if line.startswith("RRULE:")), "")}


def set_client(ask):
    if ask.get("path"):
        try:
            if os.path.getsize(ask["path"]) > 65536:
                raise Problem("bad_file")
        except OSError:
            raise Problem("bad_file") from None
        found = read_json(ask["path"])
        inner = found.get("installed")
        if not isinstance(inner, dict):
            raise Problem("wrong_kind" if "web" in found else "bad_file")
        app = {"id": inner.get("client_id"), "secret": inner.get("client_secret")}
    else:
        app = {"id": ask.get("id", "").strip(), "secret": ask.get("secret", "").strip()}
    if not re.fullmatch(r"[\w.-]+\.apps\.googleusercontent\.com", str(app["id"] or "")):
        raise Problem("bad_id" if not ask.get("path") else "bad_file")
    write_json(os.path.join(data_dir, "client.json"), {"id": app["id"], "secret": str(app["secret"] or "")})
    return status({})


def status(_):
    account = read_json(account_file)
    return {"client": bool(client()), "account": bool(account.get("refresh")), "own": bool(read_json(os.path.join(data_dir, "client.json")))}


def cached(_):
    return read_json(cache_file) if read_json(account_file).get("refresh") else {}


def login(ask):
    app = client()
    if not app:
        raise Problem("no_client")
    verifier, state, result = secrets.token_urlsafe(64), secrets.token_urlsafe(24), {}
    challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).rstrip(b"=").decode()

    class Listener(http.server.BaseHTTPRequestHandler):
        timeout = 10

        def do_GET(self):
            query = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(self.path).query))
            mine = secrets.compare_digest(query.get("state", ""), state) and ("code" in query or "error" in query)
            if mine:
                result.update(query)
            text = html.escape(ask["done"] if "code" in query else ask["failed"]) if mine else "404"
            page = f'<!doctype html><meta charset="utf-8"><title>{text}</title><body style="font:20px sans-serif;display:grid;place-items:center;height:90vh">{text}'.encode()
            self.send_response(200 if mine else 404)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(page)))
            self.end_headers()
            self.wfile.write(page)

        def log_message(self, *_):
            pass

    with http.server.HTTPServer(("127.0.0.1", 0), Listener) as server:
        back = f"http://127.0.0.1:{server.server_port}"
        answer({"url": SIGN_IN + "?" + urllib.parse.urlencode({
            "client_id": app["id"], "redirect_uri": back, "response_type": "code", "scope": " ".join(SCOPES),
            "code_challenge": challenge, "code_challenge_method": "S256", "state": state,
            "access_type": "offline", "prompt": "consent",
        })})
        end = time.monotonic() + WAIT_FOR_BROWSER
        while not result and time.monotonic() < end:
            server.timeout = max(0.1, end - time.monotonic())
            server.handle_request()
    if "code" not in result:
        raise Problem("denied" if result.get("error") == "access_denied" else "refused" if result else "timeout", result.get("error", ""))
    value = oauth({"grant_type": "authorization_code", "code": result["code"], "code_verifier": verifier, "redirect_uri": back})
    if not set(SCOPES) <= set(str(value.get("scope", "")).split()):
        raise Problem("scopes")
    if not value.get("refresh_token"):
        raise Problem("refused")
    remove(cache_file)
    write_json(account_file, {"refresh": value["refresh_token"], "access": value["access_token"], "until": time.time() + int(value.get("expires_in", 3600))})
    return {"done": True}


def logout(_):
    account = read_json(account_file)
    for path in (account_file, cache_file, shown_file):
        remove(path)
    if account.get("refresh"):
        try:
            request(f"{OAUTH}/revoke", "POST", urllib.parse.urlencode({"token": account["refresh"]}).encode(), {"Content-Type": "application/x-www-form-urlencoded"})
        except Problem:
            pass
    return status({})


def main():
    os.umask(0o077)
    os.makedirs(data_dir, exist_ok=True)
    ask = json.load(sys.stdin)
    actions = {
        "status": status, "client": set_client, "login": login, "logout": logout, "cached": cached, "load": load, "show": show,
        "search": search, "save": save, "delete": delete, "respond": respond, "rule": rule,
    }
    try:
        answer(actions[ask["do"]](ask))
    except Problem as problem:
        answer({"error": problem.code, "message": str(problem)})


main()
