#!/usr/bin/env python3
"""
Rushell Google Tasks Backend CLI.

Handles:
- Google OAuth2 Desktop PKCE login via local loopback HTTP server + browser
- Persistent token storage & automatic refresh_token renewal
- Google Tasks API v1 CRUD (lists, tasks, due dates/times, completion)
- Local exact due-time preservation (since Google Tasks API truncates time)
- 24h, 6h, and 1h desktop reminder notifications via notify-send
"""

import argparse
import base64
import datetime
import hashlib
import html
import http.server
import json
import os
import secrets
import shutil
import subprocess
import sys
import threading
import urllib.parse
from typing import Any, Dict, List, Optional, Tuple

import requests

CONFIG_DIR = os.path.join(
    os.environ.get("XDG_CONFIG_HOME", os.path.expanduser("~/.config")),
    "rushell",
    "google_tasks",
)
CREDENTIALS_FILE = os.path.join(CONFIG_DIR, "credentials.json")
TOKEN_FILE = os.path.join(CONFIG_DIR, "token.json")
CACHE_FILE = os.path.join(CONFIG_DIR, "cache.json")
TIMES_FILE = os.path.join(CONFIG_DIR, "task_times.json")
REMINDERS_FILE = os.path.join(CONFIG_DIR, "reminders_sent.json")

OAUTH_AUTH_URL = "https://accounts.google.com/o/oauth2/v2/auth"
OAUTH_TOKEN_URL = "https://oauth2.googleapis.com/token"
USERINFO_URL = "https://www.googleapis.com/oauth2/v2/userinfo"
TASKS_BASE_URL = "https://tasks.googleapis.com/tasks/v1"
CALENDAR_BASE_URL = "https://www.googleapis.com/calendar/v3"

SCOPES = [
    "https://www.googleapis.com/auth/tasks",
    "https://www.googleapis.com/auth/calendar.readonly",
    "https://www.googleapis.com/auth/userinfo.email",
    "openid",
]


def ensure_config_dir() -> None:
    os.makedirs(CONFIG_DIR, mode=0o700, exist_ok=True)
    try:
        os.chmod(CONFIG_DIR, 0o700)
    except OSError:
        pass


def read_json(path: str, default: Any) -> Any:
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except (OSError, json.JSONDecodeError):
        return default


def write_json(path: str, data: Any, secret: bool = False) -> None:
    ensure_config_dir()
    tmp = f"{path}.tmp.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)
    if secret:
        try:
            os.chmod(tmp, 0o600)
        except OSError:
            pass
    os.replace(tmp, path)


def load_client_config() -> Tuple[Optional[str], Optional[str]]:
    env_id = os.environ.get("RUSHELL_GOOGLE_CLIENT_ID", "").strip()
    env_secret = os.environ.get("RUSHELL_GOOGLE_CLIENT_SECRET", "").strip()
    if env_id:
        return env_id, env_secret or None

    raw = read_json(CREDENTIALS_FILE, None)
    if not isinstance(raw, dict):
        return None, None

    block = raw.get("installed") or raw.get("web") or raw
    if isinstance(block, dict):
        cid = str(block.get("client_id", "")).strip()
        csec = str(block.get("client_secret", "")).strip()
        if cid:
            return cid, csec or None
    return None, None


def refresh_access_token(token_data: Dict[str, Any]) -> Dict[str, Any]:
    refresh_tok = token_data.get("refresh_token")
    if not refresh_tok:
        raise RuntimeError("No refresh token available. Please sign in again.")

    cid, csec = load_client_config()
    cid = cid or token_data.get("client_id")
    csec = csec or token_data.get("client_secret")
    if not cid:
        raise RuntimeError("Missing Google OAuth client_id.")

    payload = {
        "client_id": cid,
        "refresh_token": refresh_tok,
        "grant_type": "refresh_token",
    }
    if csec:
        payload["client_secret"] = csec

    resp = requests.post(OAUTH_TOKEN_URL, data=payload, timeout=15)
    if resp.status_code != 200:
        detail = resp.text
        try:
            err = resp.json()
            detail = err.get("error_description") or err.get("error") or detail
        except Exception:
            pass
        raise RuntimeError(f"Token refresh failed: {detail}")

    refreshed = resp.json()
    token_data["access_token"] = refreshed["access_token"]
    expires_in = int(refreshed.get("expires_in", 3600))
    token_data["expires_at"] = datetime.datetime.now(datetime.timezone.utc).timestamp() + expires_in
    if refreshed.get("refresh_token"):
        token_data["refresh_token"] = refreshed["refresh_token"]
    write_json(TOKEN_FILE, token_data, secret=True)
    return token_data


def get_valid_token() -> Dict[str, Any]:
    token_data = read_json(TOKEN_FILE, None)
    if not isinstance(token_data, dict) or not token_data.get("access_token"):
        raise RuntimeError("Not signed in")

    now_ts = datetime.datetime.now(datetime.timezone.utc).timestamp()
    expires_at = float(token_data.get("expires_at", 0))
    if now_ts >= expires_at - 60:
        token_data = refresh_access_token(token_data)
    return token_data


def api_request(
    method: str,
    path: str,
    token_data: Dict[str, Any],
    params: Optional[Dict[str, Any]] = None,
    json_body: Optional[Dict[str, Any]] = None,
    base_url: str = TASKS_BASE_URL,
) -> Any:
    url = f"{base_url}{path}"
    headers = {"Authorization": f"Bearer {token_data['access_token']}"}
    resp = requests.request(
        method, url, headers=headers, params=params, json=json_body, timeout=15
    )
    if resp.status_code == 401 and token_data.get("refresh_token"):
        token_data = refresh_access_token(token_data)
        headers["Authorization"] = f"Bearer {token_data['access_token']}"
        resp = requests.request(
            method, url, headers=headers, params=params, json=json_body, timeout=15
        )
    if resp.status_code == 204:
        return {}
    if resp.status_code >= 400:
        detail = resp.text
        try:
            err = resp.json().get("error", {})
            detail = err.get("message") or detail
        except Exception:
            pass
        raise RuntimeError(f"Google Tasks API error ({resp.status_code}): {detail}")
    return resp.json()


def parse_due_datetime(task: Dict[str, Any], local_times: Dict[str, Any]) -> Tuple[str, str, Optional[float]]:
    """
    Return (due_date_str, due_time_str, due_epoch_ms) in local time.
    Uses local_times[task_id] if its date matches Google's due date.
    """
    raw_due = task.get("due", "")
    if not raw_due:
        return "", "", None

    date_part = raw_due[:10]  # YYYY-MM-DD
    task_id = task.get("id", "")
    saved = local_times.get(task_id)

    time_part = ""
    if isinstance(saved, dict) and saved.get("date") == date_part:
        time_part = str(saved.get("time", "")).strip()
    elif "T" in raw_due and not raw_due.endswith("T00:00:00.000Z") and not raw_due.endswith("T00:00:00Z"):
        try:
            dt = datetime.datetime.fromisoformat(raw_due.replace("Z", "+00:00"))
            local_dt = dt.astimezone()
            date_part = local_dt.strftime("%Y-%m-%d")
            time_part = local_dt.strftime("%H:%M")
        except ValueError:
            pass

    effective_time = time_part if time_part else "23:59"
    try:
        y, m, d = [int(x) for x in date_part.split("-")]
        hh, mm = [int(x) for x in effective_time.split(":")]
        local_tz = datetime.datetime.now().astimezone().tzinfo
        dt_local = datetime.datetime(y, m, d, hh, mm, 0, tzinfo=local_tz)
        epoch_ms = dt_local.timestamp() * 1000.0
    except Exception:
        epoch_ms = None

    return date_part, time_part, epoch_ms


def format_due_rfc3339(due_date: str, due_time: str) -> str:
    # Google Tasks API expects RFC 3339 timestamp
    if not due_date:
        return ""
    if due_time:
        try:
            y, m, d = [int(x) for x in due_date.split("-")]
            hh, mm = [int(x) for x in due_time.split(":")]
            local_tz = datetime.datetime.now().astimezone().tzinfo
            dt_local = datetime.datetime(y, m, d, hh, mm, 0, tzinfo=local_tz)
            return dt_local.astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")
        except Exception:
            pass
    return f"{due_date}T00:00:00.000Z"


def normalize_tasks(raw_tasks: List[Dict[str, Any]], local_times: Dict[str, Any]) -> List[Dict[str, Any]]:
    normalized: List[Dict[str, Any]] = []
    for t in raw_tasks:
        if t.get("deleted") or t.get("hidden"):
            continue
        due_date, due_time, due_ms = parse_due_datetime(t, local_times)
        normalized.append(
            {
                "id": t.get("id", ""),
                "title": t.get("title", "").strip() or "(Untitled)",
                "notes": t.get("notes", ""),
                "status": t.get("status", "needsAction"),
                "completed": t.get("status") == "completed",
                "due_date": due_date,
                "due_time": due_time,
                "due_ms": due_ms,
                "updated": t.get("updated", ""),
                "position": t.get("position", ""),
            }
        )

    def sort_key(item: Dict[str, Any]) -> Tuple[int, float, str]:
        done = 1 if item["completed"] else 0
        due_val = item["due_ms"] if item["due_ms"] is not None else float("inf")
        return (done, due_val, item.get("position", ""))

    normalized.sort(key=sort_key)
    return normalized


def build_state(
    lists: List[Dict[str, Any]],
    selected_list: str,
    tasks: List[Dict[str, Any]],
    events: List[Dict[str, Any]],
    user_email: str,
    last_sync: str,
    error: str = "",
) -> Dict[str, Any]:
    cid, _ = load_client_config()
    token_data = read_json(TOKEN_FILE, None)
    authenticated = bool(isinstance(token_data, dict) and token_data.get("access_token"))
    return {
        "configured": bool(cid),
        "authenticated": authenticated,
        "user_email": user_email,
        "lists": lists,
        "selected_list": selected_list,
        "tasks": tasks,
        "events": events,
        "last_sync": last_sync,
        "error": error,
    }


def fetch_calendar_events(token_data: Dict[str, Any]) -> List[Dict[str, Any]]:
    now_utc = datetime.datetime.now(datetime.timezone.utc)
    time_min = (now_utc - datetime.timedelta(days=45)).strftime("%Y-%m-%dT00:00:00Z")
    time_max = (now_utc + datetime.timedelta(days=120)).strftime("%Y-%m-%dT23:59:59Z")
    resp = api_request(
        "GET",
        "/calendars/primary/events",
        token_data,
        params={
            "timeMin": time_min,
            "timeMax": time_max,
            "singleEvents": "true",
            "orderBy": "startTime",
            "maxResults": 250,
        },
        base_url=CALENDAR_BASE_URL,
    )
    items = resp.get("items", [])
    events: List[Dict[str, Any]] = []
    for ev in items:
        if ev.get("status") == "cancelled":
            continue
        start = ev.get("start", {})
        end = ev.get("end", {})
        all_day = "date" in start and "dateTime" not in start
        if all_day:
            start_date = str(start.get("date", ""))[:10]
            start_time = ""
            end_time = ""
        else:
            raw_s = str(start.get("dateTime", ""))
            raw_e = str(end.get("dateTime", ""))
            try:
                dt_s = datetime.datetime.fromisoformat(raw_s.replace("Z", "+00:00")).astimezone()
                start_date = dt_s.strftime("%Y-%m-%d")
                start_time = dt_s.strftime("%H:%M")
            except ValueError:
                start_date = raw_s[:10]
                start_time = ""
            try:
                dt_e = datetime.datetime.fromisoformat(raw_e.replace("Z", "+00:00")).astimezone()
                end_time = dt_e.strftime("%H:%M")
            except ValueError:
                end_time = ""

        events.append(
            {
                "id": ev.get("id", ""),
                "summary": (ev.get("summary") or "(No title)").strip(),
                "date": start_date,
                "start_time": start_time,
                "end_time": end_time,
                "all_day": all_day,
                "location": (ev.get("location") or "").strip(),
            }
        )
    return events


def cmd_status(_args: argparse.Namespace) -> None:
    cid, _ = load_client_config()
    token_data = read_json(TOKEN_FILE, None)
    authenticated = bool(isinstance(token_data, dict) and token_data.get("access_token"))
    cache = read_json(CACHE_FILE, {})
    user_email = ""
    if isinstance(token_data, dict):
        user_email = str(token_data.get("user_email", ""))
    if not user_email and isinstance(cache, dict):
        user_email = str(cache.get("user_email", ""))

    state = build_state(
        lists=cache.get("lists", []) if isinstance(cache, dict) else [],
        selected_list=cache.get("selected_list", "") if isinstance(cache, dict) else "",
        tasks=cache.get("tasks", []) if isinstance(cache, dict) else [],
        events=cache.get("events", []) if isinstance(cache, dict) else [],
        user_email=user_email,
        last_sync=cache.get("last_sync", "") if isinstance(cache, dict) else "",
    )
    state["configured"] = bool(cid)
    state["authenticated"] = authenticated
    print(json.dumps(state))


def cmd_save_credentials(args: argparse.Namespace) -> None:
    cid = args.client_id.strip()
    csec = args.client_secret.strip()
    if not cid:
        print(json.dumps({"error": "Client ID cannot be empty"}))
        return
    data = {
        "installed": {
            "client_id": cid,
            "client_secret": csec,
            "auth_uri": OAUTH_AUTH_URL,
            "token_uri": OAUTH_TOKEN_URL,
            "redirect_uris": ["http://127.0.0.1"],
        }
    }
    write_json(CREDENTIALS_FILE, data, secret=True)
    cmd_status(args)


def open_browser(url: str) -> None:
    if shutil.which("xdg-open"):
        subprocess.Popen(
            ["xdg-open", url],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    else:
        import webbrowser

        webbrowser.open(url)


def cmd_login(_args: argparse.Namespace) -> None:
    cid, csec = load_client_config()
    if not cid:
        print(json.dumps({"error": "Missing Google OAuth Client ID. Configure credentials first."}))
        return

    code_verifier = base64.urlsafe_b64encode(secrets.token_bytes(32)).rstrip(b"=").decode("ascii")
    code_challenge = (
        base64.urlsafe_b64encode(hashlib.sha256(code_verifier.encode("ascii")).digest())
        .rstrip(b"=")
        .decode("ascii")
    )
    state_token = secrets.token_urlsafe(24)

    result: Dict[str, Optional[str]] = {"code": None, "error": None}
    done_event = threading.Event()

    class CallbackHandler(http.server.BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            parsed = urllib.parse.urlparse(self.path)
            qs = urllib.parse.parse_qs(parsed.query)
            if qs.get("state", [None])[0] != state_token:
                result["error"] = "Invalid OAuth state"
                self._send_html("Authentication Failed", "Invalid OAuth state parameter.", 400)
            elif "error" in qs:
                result["error"] = qs["error"][0]
                self._send_html("Authentication Cancelled", f"Error: {html.escape(qs['error'][0])}", 400)
            elif "code" in qs:
                result["code"] = qs["code"][0]
                self._send_html(
                    "Signed in to Google Tasks",
                    "Authentication successful! You can close this browser tab and return to Rushell.",
                    200,
                )
            else:
                self._send_html("Invalid Request", "Missing authorization code.", 400)
            done_event.set()

        def _send_html(self, title: str, message: str, status: int) -> None:
            body = (
                f"<!doctype html><html><head><meta charset='utf-8'><title>{title}</title>"
                "<style>body{font-family:system-ui,sans-serif;background:#141218;color:#e6e0e9;"
                "display:flex;align-items:center;justify-content:center;height:100vh;margin:0;}"
                ".card{background:#211f26;padding:28px 32px;border-radius:16px;border:1px solid #49454f;"
                "max-width:420px;text-align:center;}h2{margin:0 0 10px;color:#d0bcff;}"
                "p{margin:0;color:#cac4d0;line-height:1.5;}</style></head>"
                f"<body><div class='card'><h2>{title}</h2><p>{message}</p></div></body></html>"
            ).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, format: str, *args: Any) -> None:
            return

    server = http.server.HTTPServer(("127.0.0.1", 0), CallbackHandler)
    port = server.server_address[1]
    redirect_uri = f"http://127.0.0.1:{port}"

    params = {
        "client_id": cid,
        "redirect_uri": redirect_uri,
        "response_type": "code",
        "scope": " ".join(SCOPES),
        "code_challenge": code_challenge,
        "code_challenge_method": "S256",
        "state": state_token,
        "access_type": "offline",
        "prompt": "consent",
    }
    auth_url = f"{OAUTH_AUTH_URL}?{urllib.parse.urlencode(params)}"

    srv_thread = threading.Thread(target=lambda: _serve_until_done(server, done_event), daemon=True)
    srv_thread.start()

    open_browser(auth_url)

    finished = done_event.wait(timeout=180)
    server.server_close()

    if not finished:
        print(json.dumps({"error": "Login timed out waiting for browser callback."}))
        return
    if result["error"] or not result["code"]:
        print(json.dumps({"error": result["error"] or "Authorization failed"}))
        return

    token_payload = {
        "client_id": cid,
        "code": result["code"],
        "code_verifier": code_verifier,
        "redirect_uri": redirect_uri,
        "grant_type": "authorization_code",
    }
    if csec:
        token_payload["client_secret"] = csec

    resp = requests.post(OAUTH_TOKEN_URL, data=token_payload, timeout=15)
    if resp.status_code != 200:
        print(json.dumps({"error": f"Token exchange failed: {resp.text}"}))
        return

    tok = resp.json()
    expires_in = int(tok.get("expires_in", 3600))
    token_data: Dict[str, Any] = {
        "access_token": tok["access_token"],
        "refresh_token": tok.get("refresh_token", ""),
        "expires_at": datetime.datetime.now(datetime.timezone.utc).timestamp() + expires_in,
        "client_id": cid,
        "client_secret": csec or "",
        "user_email": "",
    }

    try:
        u_resp = requests.get(
            USERINFO_URL,
            headers={"Authorization": f"Bearer {token_data['access_token']}"},
            timeout=10,
        )
        if u_resp.status_code == 200:
            token_data["user_email"] = u_resp.json().get("email", "")
    except Exception:
        pass

    write_json(TOKEN_FILE, token_data, secret=True)
    sync_and_print("")


def _serve_until_done(server: http.server.HTTPServer, done_event: threading.Event) -> None:
    server.timeout = 0.5
    while not done_event.is_set():
        server.handle_request()


def cmd_logout(_args: argparse.Namespace) -> None:
    for path in (TOKEN_FILE, CACHE_FILE):
        try:
            if os.path.exists(path):
                os.remove(path)
        except OSError:
            pass
    cmd_status(_args)


def sync_and_print(requested_list_id: str) -> None:
    try:
        token_data = get_valid_token()
    except Exception as exc:
        cache = read_json(CACHE_FILE, {})
        state = build_state(
            lists=cache.get("lists", []) if isinstance(cache, dict) else [],
            selected_list=cache.get("selected_list", "") if isinstance(cache, dict) else "",
            tasks=cache.get("tasks", []) if isinstance(cache, dict) else [],
            events=cache.get("events", []) if isinstance(cache, dict) else [],
            user_email=cache.get("user_email", "") if isinstance(cache, dict) else "",
            last_sync=cache.get("last_sync", "") if isinstance(cache, dict) else "",
            error=str(exc),
        )
        print(json.dumps(state))
        return

    try:
        lists_resp = api_request("GET", "/users/@me/lists", token_data, params={"maxResults": 50})
        raw_lists = lists_resp.get("items", [])
        lists = [{"id": l["id"], "title": l.get("title", "Tasks")} for l in raw_lists]

        cache = read_json(CACHE_FILE, {})
        prev_selected = cache.get("selected_list", "") if isinstance(cache, dict) else ""
        list_ids = {l["id"] for l in lists}
        selected_list = requested_list_id if requested_list_id in list_ids else (
            prev_selected if prev_selected in list_ids else (lists[0]["id"] if lists else "@default")
        )

        raw_tasks: List[Dict[str, Any]] = []
        page_token: Optional[str] = None
        while True:
            params: Dict[str, Any] = {
                "showCompleted": "true",
                "showHidden": "false",
                "maxResults": 100,
            }
            if page_token:
                params["pageToken"] = page_token
            t_resp = api_request("GET", f"/lists/{selected_list}/tasks", token_data, params=params)
            raw_tasks.extend(t_resp.get("items", []))
            page_token = t_resp.get("nextPageToken")
            if not page_token:
                break

        local_times = read_json(TIMES_FILE, {})
        if not isinstance(local_times, dict):
            local_times = {}

        tasks = normalize_tasks(raw_tasks, local_times)

        events: List[Dict[str, Any]] = cache.get("events", []) if isinstance(cache, dict) else []
        cal_error = ""
        try:
            events = fetch_calendar_events(token_data)
        except Exception as cal_exc:
            cal_error = str(cal_exc)

        now_iso = datetime.datetime.now().strftime("%H:%M:%S")
        user_email = str(token_data.get("user_email", ""))

        state = build_state(
            lists=lists,
            selected_list=selected_list,
            tasks=tasks,
            events=events,
            user_email=user_email,
            last_sync=now_iso,
            error=cal_error,
        )
        write_json(CACHE_FILE, state)
        print(json.dumps(state))
    except Exception as exc:
        cache = read_json(CACHE_FILE, {})
        state = build_state(
            lists=cache.get("lists", []) if isinstance(cache, dict) else [],
            selected_list=cache.get("selected_list", "") if isinstance(cache, dict) else "",
            tasks=cache.get("tasks", []) if isinstance(cache, dict) else [],
            events=cache.get("events", []) if isinstance(cache, dict) else [],
            user_email=str(token_data.get("user_email", "")),
            last_sync=cache.get("last_sync", "") if isinstance(cache, dict) else "",
            error=str(exc),
        )
        print(json.dumps(state))


def cmd_sync(args: argparse.Namespace) -> None:
    sync_and_print(args.list_id or "")


def cmd_add(args: argparse.Namespace) -> None:
    token_data = get_valid_token()
    list_id = args.list_id or "@default"
    body: Dict[str, Any] = {"title": args.title.strip()}
    if args.notes.strip():
        body["notes"] = args.notes.strip()
    if args.due_date:
        body["due"] = format_due_rfc3339(args.due_date, args.due_time)

    created = api_request("POST", f"/lists/{list_id}/tasks", token_data, json_body=body)
    task_id = created.get("id", "")
    if task_id and args.due_date and args.due_time:
        local_times = read_json(TIMES_FILE, {})
        if not isinstance(local_times, dict):
            local_times = {}
        local_times[task_id] = {"date": args.due_date, "time": args.due_time}
        write_json(TIMES_FILE, local_times)

    sync_and_print(list_id)


def cmd_update(args: argparse.Namespace) -> None:
    token_data = get_valid_token()
    list_id = args.list_id or "@default"
    body: Dict[str, Any] = {}
    if args.title is not None:
        body["title"] = args.title.strip()
    if args.notes is not None:
        body["notes"] = args.notes.strip()

    local_times = read_json(TIMES_FILE, {})
    if not isinstance(local_times, dict):
        local_times = {}

    if args.clear_due:
        body["due"] = None
        local_times.pop(args.task_id, None)
        write_json(TIMES_FILE, local_times)
    elif args.due_date:
        body["due"] = format_due_rfc3339(args.due_date, args.due_time or "")
        if args.due_time:
            local_times[args.task_id] = {"date": args.due_date, "time": args.due_time}
        else:
            local_times.pop(args.task_id, None)
        write_json(TIMES_FILE, local_times)

    api_request("PATCH", f"/lists/{list_id}/tasks/{args.task_id}", token_data, json_body=body)
    sync_and_print(list_id)


def cmd_toggle(args: argparse.Namespace) -> None:
    token_data = get_valid_token()
    list_id = args.list_id or "@default"
    completed = args.completed == "1"
    body: Dict[str, Any] = {
        "status": "completed" if completed else "needsAction",
    }
    if not completed:
        body["completed"] = None

    api_request("PATCH", f"/lists/{list_id}/tasks/{args.task_id}", token_data, json_body=body)
    sync_and_print(list_id)


def cmd_delete(args: argparse.Namespace) -> None:
    token_data = get_valid_token()
    list_id = args.list_id or "@default"
    api_request("DELETE", f"/lists/{list_id}/tasks/{args.task_id}", token_data)

    local_times = read_json(TIMES_FILE, {})
    if isinstance(local_times, dict) and args.task_id in local_times:
        local_times.pop(args.task_id, None)
        write_json(TIMES_FILE, local_times)

    sync_and_print(list_id)


def format_remaining(hours_left: float) -> str:
    mins = max(1, int(round(hours_left * 60)))
    if mins < 60:
        return f"{mins}m"
    h = mins // 60
    m = mins % 60
    if m == 0:
        return f"{h}h"
    return f"{h}h {m}m"


def send_desktop_reminder(title: str, body: str, urgency: str) -> None:
    if not shutil.which("notify-send"):
        return
    try:
        subprocess.run(
            [
                "notify-send",
                "-a",
                "Google Tasks",
                "-u",
                urgency,
                "-i",
                "checkbox-checked-symbolic",
                title,
                body,
            ],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
    except OSError:
        pass


def cmd_check_reminders(_args: argparse.Namespace) -> None:
    cache = read_json(CACHE_FILE, {})
    tasks = cache.get("tasks", []) if isinstance(cache, dict) else []
    if not isinstance(tasks, list) or not tasks:
        print(json.dumps({"sent": []}))
        return

    sent_map = read_json(REMINDERS_FILE, {})
    if not isinstance(sent_map, dict):
        sent_map = {}

    now_ms = datetime.datetime.now().timestamp() * 1000.0
    sent_now: List[Dict[str, str]] = []
    changed = False

    # Threshold windows: (tag, min_hours_exclusive, max_hours_inclusive, label, urgency)
    thresholds = [
        ("1h", 0.0, 1.0, "1 hour", "critical"),
        ("6h", 1.0, 6.0, "6 hours", "normal"),
        ("24h", 6.0, 24.0, "24 hours", "normal"),
    ]

    for t in tasks:
        if t.get("completed"):
            continue
        due_ms = t.get("due_ms")
        if due_ms is None:
            continue

        hours_left = (float(due_ms) - now_ms) / 3600000.0
        if hours_left <= 0 or hours_left > 24.0:
            continue

        due_key = f"{t.get('due_date', '')}T{t.get('due_time', '')}"
        for tag, min_h, max_h, _label, urgency in thresholds:
            if min_h < hours_left <= max_h:
                key = f"{t.get('id', '')}:{due_key}:{tag}"
                if key not in sent_map:
                    rem = format_remaining(hours_left)
                    due_disp = f"{t.get('due_date', '')} {t.get('due_time', '')}".strip()
                    summary = f"Task due in {rem}: {t.get('title', 'Task')}"
                    body = f"Due: {due_disp}"
                    if t.get("notes"):
                        body += f"\n{t['notes']}"
                    send_desktop_reminder(summary, body, urgency)
                    sent_map[key] = datetime.datetime.now().isoformat()
                    sent_now.append({"task_id": t.get("id", ""), "threshold": tag, "title": t.get("title", "")})
                    changed = True
                break

    if changed:
        # Prune old entries beyond 200 keys to keep file small
        if len(sent_map) > 200:
            keys = list(sent_map.keys())[-200:]
            sent_map = {k: sent_map[k] for k in keys}
        write_json(REMINDERS_FILE, sent_map)

    print(json.dumps({"sent": sent_now}))


def main() -> None:
    parser = argparse.ArgumentParser(description="Rushell Google Tasks CLI")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("status")

    p_creds = sub.add_parser("save-credentials")
    p_creds.add_argument("--client-id", required=True)
    p_creds.add_argument("--client-secret", default="")

    sub.add_parser("login")
    sub.add_parser("logout")

    p_sync = sub.add_parser("sync")
    p_sync.add_argument("--list-id", default="")

    p_add = sub.add_parser("add")
    p_add.add_argument("--list-id", default="@default")
    p_add.add_argument("--title", required=True)
    p_add.add_argument("--notes", default="")
    p_add.add_argument("--due-date", default="")
    p_add.add_argument("--due-time", default="")

    p_upd = sub.add_parser("update")
    p_upd.add_argument("--list-id", default="@default")
    p_upd.add_argument("--task-id", required=True)
    p_upd.add_argument("--title", default=None)
    p_upd.add_argument("--notes", default=None)
    p_upd.add_argument("--due-date", default="")
    p_upd.add_argument("--due-time", default="")
    p_upd.add_argument("--clear-due", action="store_true")

    p_tog = sub.add_parser("toggle")
    p_tog.add_argument("--list-id", default="@default")
    p_tog.add_argument("--task-id", required=True)
    p_tog.add_argument("--completed", choices=["0", "1"], required=True)

    p_del = sub.add_parser("delete")
    p_del.add_argument("--list-id", default="@default")
    p_del.add_argument("--task-id", required=True)

    sub.add_parser("check-reminders")

    args = parser.parse_args()
    handlers = {
        "status": cmd_status,
        "save-credentials": cmd_save_credentials,
        "login": cmd_login,
        "logout": cmd_logout,
        "sync": cmd_sync,
        "add": cmd_add,
        "update": cmd_update,
        "toggle": cmd_toggle,
        "delete": cmd_delete,
        "check-reminders": cmd_check_reminders,
    }
    try:
        handlers[args.cmd](args)
    except Exception as exc:
        print(json.dumps({"error": str(exc)}))


if __name__ == "__main__":
    main()
