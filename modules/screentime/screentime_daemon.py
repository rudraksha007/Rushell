#!/usr/bin/env python3
"""
Rushell Screen Time Tracker Daemon & Query CLI.

- Stores raw, unaggregated window sessions in SQLite `logs` and split rules in `rules`.
- Listens to Hyprland IPC (.socket2.sock) for activewindowv2 and windowtitlev2 events.
- Immediately persists completed window/tab sessions to `logs` and computes
  dynamic two-level trees at query time with split rules and <10m "Others" bucketing.
"""

import argparse
import datetime
import fcntl
import hashlib
import json
import os
import re
import signal
import socket
import sqlite3
import subprocess
import sys
import threading
import time
from collections import defaultdict
from typing import Any, Dict, List, Optional, Tuple

OTHERS_THRESHOLD_SECONDS = 600  # 10 minutes

APP_PALETTE = [
    "#60A5FA",  # Blue
    "#A78BFA",  # Purple
    "#34D399",  # Emerald
    "#FBBF24",  # Amber
    "#F472B6",  # Pink
    "#22D3EE",  # Cyan
    "#FB923C",  # Orange
    "#818CF8",  # Indigo
    "#4ADE80",  # Green
    "#F87171",  # Red
    "#E879F9",  # Fuchsia
    "#2DD4BF",  # Teal
]
OTHERS_COLOR = "#71717A"

DELIMITER_RE = re.compile(r"\s+(?:—|–|-|\||·|::)\s+")

# Matches notification counters, unread message badges, or activity markers
# e.g.: "(5) WhatsApp", "[12] Discord", "WhatsApp (4)", "(•) Slack", "* Chat"
LEADING_BADGE_RE = re.compile(r"^(?:[\(\[\{]\s*(?:\d+\+?|[•*·])\s*[\)\]\}]|[*•·])\s*")
TRAILING_BADGE_RE = re.compile(r"\s*(?:[\(\[\{]\s*(?:\d+\+?|[•*·])\s*[\)\]\}]|[*•·])$")


def strip_notification_badges(text: str) -> str:
    """
    Strips notification counters and unread badges in brackets/parentheses from titles.
    Examples:
      - '(5) WhatsApp' -> 'WhatsApp'
      - 'WhatsApp (4)' -> 'WhatsApp'
      - '[12] Discord' -> 'Discord'
      - '(•) Slack' -> 'Slack'
    """
    if not text:
        return ""
    s = text.strip()
    prev = None
    while s != prev:
        prev = s
        s = LEADING_BADGE_RE.sub("", s).strip()
        s = TRAILING_BADGE_RE.sub("", s).strip()
    return s or text.strip()

BROWSER_SUFFIXES = {
    "mozilla firefox",
    "mozilla firefox private browsing",
    "firefox",
    "firefox developer edition",
    "nightly",
    "google chrome",
    "chromium",
    "brave",
    "brave browser",
    "zen",
    "zen browser",
    "vivaldi",
    "microsoft edge",
    "opera",
    "librewolf",
    "waterfox",
    "thorium",
    "floorp",
    "qutebrowser",
    "helium",
    "visual studio code",
    "vs code",
    "code",
    "cursor",
    "zed",
    "neovim",
    "konsole",
    "alacritty",
    "kitty",
    "wezterm",
    "ghostty",
}


def default_db_path() -> str:
    data_home = os.environ.get("XDG_DATA_HOME") or os.path.join(
        os.path.expanduser("~"), ".local", "share"
    )
    return os.path.join(data_home, "rushell", "screentime.db")


def default_sock_path() -> str:
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
    return os.path.join(runtime_dir, "rushell-screentime.sock")


def normalize_addr(addr: str) -> str:
    val = (addr or "").strip().lower()
    if val.startswith("0x"):
        val = val[2:]
    if val in ("", "0", "00000000"):
        return ""
    return val


def color_for_key(key: str) -> str:
    if not key:
        return OTHERS_COLOR
    digest = hashlib.sha256(key.encode("utf-8", errors="replace")).digest()
    idx = int.from_bytes(digest[:4], "big") % len(APP_PALETTE)
    return APP_PALETTE[idx]


def is_trailing_app_suffix(segment: str, app_class: str) -> bool:
    seg_lower = segment.strip().lower()
    if not seg_lower:
        return False
    if seg_lower in BROWSER_SUFFIXES:
        return True
    for prefix in ("mozilla firefox", "google chrome", "brave", "zen browser", "microsoft edge"):
        if seg_lower.startswith(prefix):
            return True
    cls_lower = (app_class or "").strip().lower()
    if len(cls_lower) >= 3 and (cls_lower in seg_lower or seg_lower in cls_lower):
        return True
    return False


def extract_child_name(app_class: str, title: str) -> str:
    """
    Extract nested child name from title by stripping trailing browser/app name
    and taking the last segment after -, —, or | (or ·, ::), then stripping notification badges.
    Example: 'Video Name - YouTube — Mozilla Firefox' -> 'YouTube'.
    Example: '(5) WhatsApp — Mozilla Firefox' -> 'WhatsApp'.
    """
    clean_title = (title or "").strip()
    clean_class = (app_class or "").strip() or "Desktop"
    if not clean_title:
        return clean_class

    parts = [p.strip() for p in DELIMITER_RE.split(clean_title) if p.strip()]
    if len(parts) <= 1:
        extracted = strip_notification_badges(clean_title)
        return extracted or clean_title

    if len(parts) >= 2 and is_trailing_app_suffix(parts[-1], clean_class):
        parts = parts[:-1]

    raw_child = parts[-1] if parts else clean_title
    extracted = strip_notification_badges(raw_child)
    return extracted or raw_child


def init_db(db_path: str) -> sqlite3.Connection:
    os.makedirs(os.path.dirname(db_path), exist_ok=True)
    conn = sqlite3.connect(db_path, check_same_thread=False)
    conn.execute("PRAGMA journal_mode=WAL;")
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            class TEXT NOT NULL,
            initial_title TEXT NOT NULL,
            title TEXT NOT NULL,
            start_ts INTEGER NOT NULL,
            duration INTEGER NOT NULL
        )
        """
    )
    conn.execute("CREATE INDEX IF NOT EXISTS idx_logs_start_ts ON logs(start_ts)")
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS rules (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            match_class TEXT NOT NULL,
            match_field TEXT NOT NULL,
            pattern TEXT NOT NULL,
            custom_label TEXT NOT NULL,
            UNIQUE(match_class, match_field, pattern)
        )
        """
    )
    conn.commit()
    return conn


def local_day_bounds(day_date: datetime.date) -> Tuple[int, int]:
    start_dt = datetime.datetime.combine(day_date, datetime.time.min)
    end_dt = start_dt + datetime.timedelta(days=1)
    return int(start_dt.timestamp()), int(end_dt.timestamp())


def parse_date_arg(value: Optional[str], fallback: datetime.date) -> datetime.date:
    if not value:
        return fallback
    try:
        return datetime.date.fromisoformat(value.strip())
    except ValueError:
        return fallback


def split_entry_by_local_day(
    app_class: str,
    initial_title: str,
    title: str,
    start_ts: int,
    duration: int,
    now_ts: int,
) -> List[Tuple[datetime.date, str, str, str, int]]:
    """Split a log interval across local midnight boundaries."""
    if duration <= 0:
        return []
    end_ts = min(start_ts + duration, now_ts + 1)
    if end_ts <= start_ts:
        return []

    slices: List[Tuple[datetime.date, str, str, str, int]] = []
    cur = start_ts
    while cur < end_ts:
        cur_dt = datetime.datetime.fromtimestamp(cur)
        day_date = cur_dt.date()
        _, next_day_ts = local_day_bounds(day_date)
        seg_end = min(end_ts, next_day_ts)
        seg_dur = seg_end - cur
        if seg_dur > 0:
            slices.append((day_date, app_class, initial_title, title, seg_dur))
        cur = seg_end
    return slices


class ScreenTimeStore:
    """Thread-safe tracker state with immediate raw `logs` persistence and `rules` evaluation."""

    def __init__(self, db_path: str):
        self.db_path = db_path
        self.conn = init_db(db_path)
        self.lock = threading.Lock()
        self.active_entry: Optional[Dict[str, Any]] = None
        self.active_addr: str = ""
        self.is_locked: bool = False

    def _write_log_locked(
        self, app_class: str, initial_title: str, title: str, start_ts: int, duration: int
    ) -> None:
        if duration <= 0:
            return
        with self.conn:
            self.conn.execute(
                "INSERT INTO logs (class, initial_title, title, start_ts, duration) VALUES (?, ?, ?, ?, ?)",
                (app_class, initial_title, title, start_ts, duration),
            )

    def _pause_active_locked(
        self, now: int, now_mono: Optional[float] = None, use_wall_clock: bool = False
    ) -> None:
        if self.active_entry is not None:
            mono_start = self.active_entry.get("mono_start")
            if not use_wall_clock and mono_start is not None:
                m_now = time.monotonic() if now_mono is None else now_mono
                dur = max(0, int(m_now - mono_start))
            else:
                dur = max(0, now - self.active_entry["start_ts"])
            self._write_log_locked(
                self.active_entry["class"],
                self.active_entry["initial_title"],
                self.active_entry["title"],
                self.active_entry["start_ts"],
                dur,
            )
            self.active_entry = None
        self.active_addr = ""

    def set_locked(self, locked: bool, now_ts: Optional[int] = None) -> Dict[str, Any]:
        now = int(time.time()) if now_ts is None else int(now_ts)
        now_mono = time.monotonic()
        with self.lock:
            self.is_locked = bool(locked)
            if self.is_locked:
                self._pause_active_locked(
                    now, now_mono=now_mono, use_wall_clock=(now_ts is not None)
                )
                return {"locked": True}

        # Unlocked: resume timing the currently focused window
        w_addr, cls, init_ttl, ttl = fetch_window_by_addr("")
        self.on_window_change(cls, init_ttl, ttl, addr=w_addr, now_ts=now)
        return {"locked": False}

    def on_window_change(
        self,
        new_class: str,
        new_initial_title: str,
        new_title: str,
        addr: str = "",
        now_ts: Optional[int] = None,
    ) -> None:
        use_wall = now_ts is not None
        now = int(time.time()) if now_ts is None else int(now_ts)
        now_mono = time.monotonic()
        cls = (new_class or "").strip() or "Desktop"
        init_ttl = (new_initial_title or "").strip()
        ttl = (new_title or "").strip()
        norm_addr = normalize_addr(addr)

        with self.lock:
            if self.is_locked:
                return
            if self.active_entry is not None:
                if (
                    self.active_entry["class"] == cls
                    and self.active_entry["initial_title"] == init_ttl
                    and self.active_entry["title"] == ttl
                ):
                    self.active_addr = norm_addr
                    return
                mono_start = self.active_entry.get("mono_start")
                if not use_wall and mono_start is not None:
                    dur = max(0, int(now_mono - mono_start))
                else:
                    dur = max(0, now - self.active_entry["start_ts"])
                self._write_log_locked(
                    self.active_entry["class"],
                    self.active_entry["initial_title"],
                    self.active_entry["title"],
                    self.active_entry["start_ts"],
                    dur,
                )
                self.active_entry = None

            self.active_addr = norm_addr
            self.active_entry = {
                "class": cls,
                "initial_title": init_ttl,
                "title": ttl,
                "start_ts": now,
                "mono_start": None if use_wall else now_mono,
            }

    def on_title_change(
        self, addr: str, new_title: str, now_ts: Optional[int] = None
    ) -> bool:
        norm_addr = normalize_addr(addr)
        ttl = (new_title or "").strip()
        with self.lock:
            if (
                self.is_locked
                or not norm_addr
                or norm_addr != self.active_addr
                or self.active_entry is None
            ):
                return False
            cur_cls = self.active_entry["class"]
            cur_init = self.active_entry["initial_title"]
        self.on_window_change(cur_cls, cur_init, ttl, addr=norm_addr, now_ts=now_ts)
        return True

    def pause_active(self, now_ts: Optional[int] = None) -> None:
        now = int(time.time()) if now_ts is None else int(now_ts)
        now_mono = time.monotonic()
        with self.lock:
            self._pause_active_locked(
                now, now_mono=now_mono, use_wall_clock=(now_ts is not None)
            )

    def list_rules_locked(self) -> List[Dict[str, Any]]:
        rows = self.conn.execute(
            """
            SELECT id, match_class, match_field, pattern, custom_label
            FROM rules
            ORDER BY CASE WHEN match_class = '*' THEN 1 ELSE 0 END ASC, id ASC
            """
        ).fetchall()
        return [
            {
                "id": r[0],
                "match_class": r[1],
                "match_field": r[2],
                "pattern": r[3],
                "custom_label": r[4],
            }
            for r in rows
        ]

    def list_rules(self) -> List[Dict[str, Any]]:
        with self.lock:
            return self.list_rules_locked()

    def _collect_rows_for_range_locked(
        self, start_date: Optional[datetime.date], end_date: Optional[datetime.date]
    ) -> List[Tuple[str, str, str, int, int]]:
        if start_date is not None and end_date is not None:
            start_ts, _ = local_day_bounds(start_date)
            _, end_ts = local_day_bounds(end_date)
            rows = self.conn.execute(
                """
                SELECT class, initial_title, title, start_ts, duration
                FROM logs
                WHERE start_ts >= ? AND start_ts < ?
                """,
                (start_ts - 86400, end_ts),
            ).fetchall()
        else:
            rows = self.conn.execute(
                "SELECT class, initial_title, title, start_ts, duration FROM logs"
            ).fetchall()

        combined: List[Tuple[str, str, str, int, int]] = list(rows)
        if self.active_entry is not None:
            mono_start = self.active_entry.get("mono_start")
            if mono_start is not None:
                live_dur = max(0, int(time.monotonic() - mono_start))
            else:
                now = int(time.time())
                live_dur = max(0, now - self.active_entry["start_ts"])
            if live_dur > 0:
                combined.append(
                    (
                        self.active_entry["class"],
                        self.active_entry["initial_title"],
                        self.active_entry["title"],
                        self.active_entry["start_ts"],
                        live_dur,
                    )
                )
        return combined

    @staticmethod
    def _match_rule(
        rules: List[Dict[str, Any]], app_class: str, initial_title: str, title: str
    ) -> Optional[Dict[str, Any]]:
        cls_lower = (app_class or "").lower()
        for rule in rules:
            mc = (rule.get("match_class") or "*").strip()
            if mc != "*" and mc.lower() != cls_lower:
                continue
            field = rule.get("match_field", "title")
            target = initial_title if field == "initial_title" else title
            pat = (rule.get("pattern") or "").strip()
            if pat and pat.lower() in (target or "").lower():
                return rule
        return None

    def compute_stats(
        self,
        start_date: Optional[str] = None,
        end_date: Optional[str] = None,
    ) -> Dict[str, Any]:
        now = int(time.time())
        today = datetime.datetime.fromtimestamp(now).date()

        is_all_time = (start_date == "all" or end_date == "all")
        if is_all_time:
            s_date = None
            e_date = None
        else:
            s_date = parse_date_arg(start_date, today)
            e_date = parse_date_arg(end_date, s_date)
            if e_date < s_date:
                s_date, e_date = e_date, s_date

        with self.lock:
            rows = self._collect_rows_for_range_locked(s_date, e_date)
            rules = self.list_rules_locked()

        # Top-level aggregation keyed by ("rule", rule_id) or ("class", cls)
        group_totals: Dict[Tuple[str, Any], int] = defaultdict(int)
        group_meta: Dict[Tuple[str, Any], Dict[str, Any]] = {}
        child_totals: Dict[Tuple[str, Any], Dict[str, int]] = defaultdict(
            lambda: defaultdict(int)
        )

        min_seen_date: Optional[datetime.date] = None
        max_seen_date: Optional[datetime.date] = None

        for cls, init_ttl, ttl, start_ts, dur in rows:
            for d_date, d_cls, d_init, d_ttl, seg_dur in split_entry_by_local_day(
                cls, init_ttl, ttl, start_ts, dur, now
            ):
                if s_date is not None and (d_date < s_date or d_date > e_date):
                    continue
                if min_seen_date is None or d_date < min_seen_date:
                    min_seen_date = d_date
                if max_seen_date is None or d_date > max_seen_date:
                    max_seen_date = d_date

                matched = self._match_rule(rules, d_cls, d_init, d_ttl)
                if matched is not None:
                    g_key: Tuple[str, Any] = ("rule", matched["id"])
                    if g_key not in group_meta:
                        group_meta[g_key] = {
                            "name": matched["custom_label"],
                            "is_promoted": True,
                            "rule_id": matched["id"],
                            "rule": matched,
                            "source_class": d_cls,
                        }
                    raw_child = d_ttl or d_init or d_cls
                    child_name = strip_notification_badges(raw_child) or raw_child
                else:
                    g_key = ("class", d_cls)
                    if g_key not in group_meta:
                        group_meta[g_key] = {
                            "name": d_cls,
                            "is_promoted": False,
                            "rule_id": None,
                            "rule": None,
                            "source_class": d_cls,
                        }
                    child_name = extract_child_name(d_cls, d_ttl)

                group_totals[g_key] += seg_dur
                child_totals[g_key][child_name] += seg_dur

        total_seconds = sum(group_totals.values())
        major_groups: List[Dict[str, Any]] = []
        others_children: List[Dict[str, Any]] = []
        others_seconds = 0

        for g_key, g_dur in sorted(group_totals.items(), key=lambda x: x[1], reverse=True):
            if g_dur <= 0:
                continue
            meta = group_meta[g_key]
            is_promoted = meta["is_promoted"]

            if not is_promoted and g_dur < OTHERS_THRESHOLD_SECONDS:
                others_seconds += g_dur
                pct_total = round((g_dur / total_seconds * 100.0), 1) if total_seconds > 0 else 0.0
                others_children.append(
                    {
                        "name": meta["name"],
                        "duration": g_dur,
                        "percent": pct_total,
                        "can_promote": False,
                        "match_class": meta["name"],
                        "pattern": "",
                    }
                )
                continue

            g_pct = round((g_dur / total_seconds * 100.0), 1) if total_seconds > 0 else 0.0
            children = []
            for c_name, c_dur in sorted(
                child_totals[g_key].items(), key=lambda x: x[1], reverse=True
            ):
                if c_dur <= 0:
                    continue
                c_pct = round((c_dur / total_seconds * 100.0), 1) if total_seconds > 0 else 0.0
                children.append(
                    {
                        "name": c_name,
                        "duration": c_dur,
                        "percent": c_pct,
                        "can_promote": (not is_promoted and meta["name"] != "Desktop"),
                        "match_class": meta["name"],
                        "pattern": c_name,
                    }
                )

            major_groups.append(
                {
                    "name": meta["name"],
                    "total_duration": g_dur,
                    "percent": g_pct,
                    "color": color_for_key(meta["name"]),
                    "is_others": False,
                    "is_promoted": is_promoted,
                    "rule_id": meta["rule_id"],
                    "rule": meta["rule"],
                    "children": children,
                }
            )

        if others_seconds > 0:
            others_pct = (
                round((others_seconds / total_seconds * 100.0), 1)
                if total_seconds > 0
                else 0.0
            )
            others_children.sort(key=lambda c: c["duration"], reverse=True)
            major_groups.append(
                {
                    "name": "Others",
                    "total_duration": others_seconds,
                    "percent": others_pct,
                    "color": OTHERS_COLOR,
                    "is_others": True,
                    "is_promoted": False,
                    "rule_id": None,
                    "rule": None,
                    "children": others_children,
                }
            )

        eff_start = (
            s_date.isoformat()
            if s_date is not None
            else (min_seen_date.isoformat() if min_seen_date else today.isoformat())
        )
        eff_end = (
            e_date.isoformat()
            if e_date is not None
            else (max_seen_date.isoformat() if max_seen_date else today.isoformat())
        )

        return {
            "start_date": eff_start,
            "end_date": eff_end,
            "all_time": is_all_time,
            "total_seconds": total_seconds,
            "groups": major_groups,
            "rules": rules,
        }

    def query_today(self) -> Dict[str, Any]:
        today_str = datetime.datetime.fromtimestamp(int(time.time())).date().isoformat()
        res = self.compute_stats(today_str, today_str)
        res["date"] = today_str
        return res

    def query_calendar(
        self,
        start_date: Optional[str] = None,
        end_date: Optional[str] = None,
    ) -> Dict[str, Any]:
        now = int(time.time())
        today = datetime.datetime.fromtimestamp(now).date()
        default_start = today.replace(day=1)
        s_date = parse_date_arg(start_date, default_start)
        e_date = parse_date_arg(end_date, today)
        if e_date < s_date:
            s_date, e_date = e_date, s_date

        with self.lock:
            rows = self._collect_rows_for_range_locked(s_date, e_date)

        days: Dict[str, int] = defaultdict(int)
        for cls, init_ttl, ttl, start_ts, dur in rows:
            for d_date, _cls, _init, _ttl, seg_dur in split_entry_by_local_day(
                cls, init_ttl, ttl, start_ts, dur, now
            ):
                if s_date <= d_date <= e_date:
                    days[d_date.isoformat()] += seg_dur

        return {
            "start_date": s_date.isoformat(),
            "end_date": e_date.isoformat(),
            "days": dict(days),
        }

    def add_rule(
        self,
        match_class: str,
        match_field: str,
        pattern: str,
        custom_label: str,
        start_date: Optional[str] = None,
        end_date: Optional[str] = None,
    ) -> Dict[str, Any]:
        mc = (match_class or "*").strip() or "*"
        mf = "initial_title" if (match_field or "").strip() == "initial_title" else "title"
        pat = (pattern or "").strip()
        lbl = (custom_label or "").strip() or pat
        if not pat:
            return {"error": "pattern must not be empty"}

        with self.lock:
            existing = self.conn.execute(
                """
                SELECT id FROM rules
                WHERE lower(match_class) = lower(?) AND match_field = ? AND lower(pattern) = lower(?)
                """,
                (mc, mf, pat),
            ).fetchone()
            if existing is None:
                with self.conn:
                    self.conn.execute(
                        """
                        INSERT INTO rules (match_class, match_field, pattern, custom_label)
                        VALUES (?, ?, ?, ?)
                        """,
                        (mc, mf, pat, lbl),
                    )

        stats = self.compute_stats(start_date, end_date)
        stats["today"] = self.query_today()
        return stats

    def delete_rule(
        self,
        rule_id: int,
        start_date: Optional[str] = None,
        end_date: Optional[str] = None,
    ) -> Dict[str, Any]:
        with self.lock:
            with self.conn:
                self.conn.execute("DELETE FROM rules WHERE id = ?", (int(rule_id),))
        stats = self.compute_stats(start_date, end_date)
        stats["today"] = self.query_today()
        return stats

    def clear_old_logs(self, days: int = 30) -> Dict[str, Any]:
        cutoff_ts = int(time.time()) - (max(1, int(days)) * 86400)
        with self.lock:
            with self.conn:
                cur = self.conn.execute(
                    "DELETE FROM logs WHERE start_ts < ?", (cutoff_ts,)
                )
                deleted = cur.rowcount if cur.rowcount is not None else 0
        return {"deleted": deleted, "cutoff_ts": cutoff_ts, "days": days}

    def close(self) -> None:
        self.pause_active()
        with self.lock:
            self.conn.close()


def _hypr_query_json(cmd: str) -> Any:
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
    if sig:
        sock_path = os.path.join(runtime, "hypr", sig, ".socket.sock")
        if os.path.exists(sock_path):
            try:
                with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                    s.settimeout(1.5)
                    s.connect(sock_path)
                    s.sendall(cmd.encode("utf-8"))
                    chunks = []
                    while True:
                        chunk = s.recv(65536)
                        if not chunk:
                            break
                        chunks.append(chunk)
                    raw = b"".join(chunks).decode("utf-8", errors="replace").strip()
                    if raw:
                        return json.loads(raw)
            except Exception:
                pass

    hyprctl_cmd = "activewindow" if "activewindow" in cmd else "clients"
    try:
        out = subprocess.check_output(
            ["hyprctl", hyprctl_cmd, "-j"],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=2,
        )
        return json.loads(out)
    except Exception:
        return {}


def fetch_window_by_addr(target_addr: str = "") -> Tuple[str, str, str, str]:
    """Return (norm_addr, class, initial_title, title) from Hyprland."""
    norm_target = normalize_addr(target_addr)
    data = _hypr_query_json("j/activewindow")
    if isinstance(data, dict) and data:
        w_addr = normalize_addr(data.get("address", ""))
        if not norm_target or w_addr == norm_target:
            cls = (data.get("class") or "").strip()
            init_ttl = (data.get("initialTitle") or "").strip()
            ttl = (data.get("title") or "").strip()
            if cls or ttl:
                return w_addr, cls, init_ttl, ttl

    if norm_target:
        clients = _hypr_query_json("j/clients")
        if isinstance(clients, list):
            for c in clients:
                if normalize_addr(c.get("address", "")) == norm_target:
                    cls = (c.get("class") or "").strip()
                    init_ttl = (c.get("initialTitle") or "").strip()
                    ttl = (c.get("title") or "").strip()
                    return norm_target, cls, init_ttl, ttl

    return "", "Desktop", "", "Desktop"


def handle_hypr_event(store: ScreenTimeStore, line: str) -> None:
    if ">>" not in line:
        return
    event, payload = line.split(">>", 1)

    if event == "activewindowv2":
        norm_addr = normalize_addr(payload)
        if not norm_addr:
            store.on_window_change("Desktop", "", "Desktop", addr="")
            return
        w_addr, cls, init_ttl, ttl = fetch_window_by_addr(norm_addr)
        store.on_window_change(cls, init_ttl, ttl, addr=w_addr or norm_addr)

    elif event == "windowtitlev2":
        if "," in payload:
            addr_raw, new_ttl = payload.split(",", 1)
            norm_addr = normalize_addr(addr_raw)
            if not store.on_title_change(norm_addr, new_ttl):
                # Fallback if active_addr wasn't synced yet
                w_addr, cls, init_ttl, ttl = fetch_window_by_addr("")
                if w_addr and w_addr == norm_addr:
                    store.on_window_change(cls, init_ttl, new_ttl or ttl, addr=w_addr)


def run_hyprland_listener(store: ScreenTimeStore, stop_event: threading.Event) -> None:
    while not stop_event.is_set():
        sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
        runtime = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
        if not sig:
            time.sleep(2)
            continue

        sock2_path = os.path.join(runtime, "hypr", sig, ".socket2.sock")
        if not os.path.exists(sock2_path):
            time.sleep(2)
            continue

        w_addr, cls, init_ttl, ttl = fetch_window_by_addr("")
        store.on_window_change(cls, init_ttl, ttl, addr=w_addr)

        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(2.0)
                s.connect(sock2_path)
                buf = ""
                while not stop_event.is_set():
                    try:
                        chunk = s.recv(4096)
                        if not chunk:
                            break
                        buf += chunk.decode("utf-8", errors="replace")
                        while "\n" in buf:
                            line, buf = buf.split("\n", 1)
                            handle_hypr_event(store, line.rstrip("\r"))
                    except socket.timeout:
                        continue
        except Exception:
            time.sleep(1.5)


def run_sleep_listener(store: ScreenTimeStore, stop_event: threading.Event) -> None:
    """Pause tracking on PrepareForSleep(true) and resume on wake."""
    while not stop_event.is_set():
        try:
            proc = subprocess.Popen(
                [
                    "gdbus",
                    "monitor",
                    "--system",
                    "--dest",
                    "org.freedesktop.login1",
                    "--object-path",
                    "/org/freedesktop/login1",
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
                text=True,
            )
        except Exception:
            return

        try:
            assert proc.stdout is not None
            while not stop_event.is_set():
                line = proc.stdout.readline()
                if not line:
                    break
                if "PrepareForSleep (true,)" in line:
                    store.pause_active()
                elif "PrepareForSleep (false,)" in line:
                    with store.lock:
                        currently_locked = store.is_locked
                    if not currently_locked:
                        w_addr, cls, init_ttl, ttl = fetch_window_by_addr("")
                        store.on_window_change(cls, init_ttl, ttl, addr=w_addr)
        finally:
            try:
                proc.terminate()
                proc.wait(timeout=2)
            except Exception:
                pass
        if not stop_event.is_set():
            time.sleep(3)


def dispatch_ipc_request(store: ScreenTimeStore, req: Dict[str, Any]) -> Dict[str, Any]:
    cmd = req.get("cmd", "today")
    if cmd == "today":
        return store.query_today()
    if cmd == "dashboard":
        return store.compute_stats(
            start_date=req.get("start_date"),
            end_date=req.get("end_date"),
        )
    if cmd == "calendar":
        return store.query_calendar(
            start_date=req.get("start_date"),
            end_date=req.get("end_date"),
        )
    if cmd == "add-rule":
        return store.add_rule(
            match_class=req.get("match_class", "*"),
            match_field=req.get("match_field", "title"),
            pattern=req.get("pattern", ""),
            custom_label=req.get("custom_label", ""),
            start_date=req.get("start_date"),
            end_date=req.get("end_date"),
        )
    if cmd == "delete-rule":
        return store.delete_rule(
            rule_id=int(req.get("rule_id", 0)),
            start_date=req.get("start_date"),
            end_date=req.get("end_date"),
        )
    if cmd == "list-rules":
        return {"rules": store.list_rules()}
    if cmd == "lock":
        return store.set_locked(True)
    if cmd == "unlock":
        return store.set_locked(False)
    if cmd == "clear-old":
        return store.clear_old_logs(days=req.get("days", 30))
    return {"error": f"unknown command: {cmd}"}


def run_ipc_server(
    store: ScreenTimeStore, sock_path: str, stop_event: threading.Event
) -> None:
    if os.path.exists(sock_path):
        try:
            os.unlink(sock_path)
        except OSError:
            pass

    srv = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    srv.bind(sock_path)
    srv.listen(16)
    srv.settimeout(1.0)

    try:
        while not stop_event.is_set():
            try:
                conn, _ = srv.accept()
            except socket.timeout:
                continue
            except OSError:
                break

            with conn:
                try:
                    conn.settimeout(2.0)
                    raw = b""
                    while not raw.endswith(b"\n"):
                        chunk = conn.recv(4096)
                        if not chunk:
                            break
                        raw += chunk
                    req = json.loads(raw.decode("utf-8").strip() or "{}")
                    resp = dispatch_ipc_request(store, req)
                except Exception as exc:
                    resp = {"error": str(exc)}

                conn.sendall((json.dumps(resp) + "\n").encode("utf-8"))
    finally:
        srv.close()
        if os.path.exists(sock_path):
            try:
                os.unlink(sock_path)
            except OSError:
                pass


def query_daemon_or_db(
    sock_path: str, db_path: str, request: Dict[str, Any]
) -> Dict[str, Any]:
    if os.path.exists(sock_path):
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as cli:
                cli.settimeout(2.5)
                cli.connect(sock_path)
                cli.sendall((json.dumps(request) + "\n").encode("utf-8"))
                chunks = []
                while True:
                    data = cli.recv(65536)
                    if not data:
                        break
                    chunks.append(data)
                    if b"\n" in data:
                        break
                raw = b"".join(chunks).decode("utf-8").strip()
                if raw:
                    resp = json.loads(raw)
                    if not (
                        isinstance(resp, dict)
                        and str(resp.get("error", "")).startswith("unknown command:")
                    ):
                        return resp
        except Exception:
            pass

    if request.get("cmd") in ("lock", "unlock"):
        return {"locked": request["cmd"] == "lock", "daemon_running": False}

    store = ScreenTimeStore(db_path)
    try:
        return dispatch_ipc_request(store, request)
    finally:
        with store.lock:
            store.conn.close()


def run_daemon(db_path: str, sock_path: str) -> int:
    lock_path = f"{sock_path}.lock"
    lock_dir = os.path.dirname(lock_path)
    if lock_dir:
        os.makedirs(lock_dir, exist_ok=True)
    lock_fd = open(lock_path, "w")
    try:
        fcntl.flock(lock_fd.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        lock_fd.close()
        print("screentime_daemon is already running", file=sys.stderr)
        return 0
    lock_fd.write(f"{os.getpid()}\n")
    lock_fd.flush()

    store = ScreenTimeStore(db_path)
    stop_event = threading.Event()

    def handle_sig(_signum: int, _frame: Any) -> None:
        stop_event.set()

    signal.signal(signal.SIGTERM, handle_sig)
    signal.signal(signal.SIGINT, handle_sig)

    t_hypr = threading.Thread(
        target=run_hyprland_listener, args=(store, stop_event), daemon=True
    )
    t_sleep = threading.Thread(
        target=run_sleep_listener, args=(store, stop_event), daemon=True
    )
    t_hypr.start()
    t_sleep.start()

    try:
        run_ipc_server(store, sock_path, stop_event)
    finally:
        stop_event.set()
        store.close()
        try:
            fcntl.flock(lock_fd.fileno(), fcntl.LOCK_UN)
        except OSError:
            pass
        lock_fd.close()
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Rushell Screen Time Tracker")
    parser.add_argument("--db", default=default_db_path(), help="SQLite DB path")
    parser.add_argument("--sock", default=default_sock_path(), help="Unix socket path")
    parser.add_argument("--today", action="store_true", help="Query today's live summary")
    parser.add_argument("--dashboard", action="store_true", help="Query stats tree for date range")
    parser.add_argument("--calendar", action="store_true", help="Query per-day totals for calendar range")
    parser.add_argument("--start-date", default=None, help="Start date (YYYY-MM-DD or 'all')")
    parser.add_argument("--end-date", default=None, help="End date (YYYY-MM-DD or 'all')")
    parser.add_argument("--add-rule", action="store_true", help="Add a split rule")
    parser.add_argument("--delete-rule", action="store_true", help="Delete a split rule")
    parser.add_argument("--list-rules", action="store_true", help="List split rules")
    parser.add_argument("--match-class", default="*", help="Rule match_class (or '*')")
    parser.add_argument("--match-field", choices=["title", "initial_title"], default="title")
    parser.add_argument("--pattern", default="", help="Rule substring pattern")
    parser.add_argument("--custom-label", default="", help="Rule custom top-level label")
    parser.add_argument("--rule-id", type=int, default=0, help="Rule ID for delete-rule")
    parser.add_argument("--clear-old", action="store_true", help="Delete logs older than --days")
    parser.add_argument("--days", type=int, default=30, help="Retention days for clear-old")
    parser.add_argument("--lock", action="store_true", help="Pause screentime tracking while locked")
    parser.add_argument("--unlock", action="store_true", help="Resume screentime tracking on unlock")

    args = parser.parse_args()

    if args.lock:
        res = query_daemon_or_db(args.sock, args.db, {"cmd": "lock"})
        print(json.dumps(res))
        return 0

    if args.unlock:
        res = query_daemon_or_db(args.sock, args.db, {"cmd": "unlock"})
        print(json.dumps(res))
        return 0

    if args.today:
        res = query_daemon_or_db(args.sock, args.db, {"cmd": "today"})
        print(json.dumps(res))
        return 0

    if args.dashboard:
        res = query_daemon_or_db(
            args.sock,
            args.db,
            {
                "cmd": "dashboard",
                "start_date": args.start_date,
                "end_date": args.end_date,
            },
        )
        print(json.dumps(res))
        return 0

    if args.calendar:
        res = query_daemon_or_db(
            args.sock,
            args.db,
            {
                "cmd": "calendar",
                "start_date": args.start_date,
                "end_date": args.end_date,
            },
        )
        print(json.dumps(res))
        return 0

    if args.add_rule:
        res = query_daemon_or_db(
            args.sock,
            args.db,
            {
                "cmd": "add-rule",
                "match_class": args.match_class,
                "match_field": args.match_field,
                "pattern": args.pattern,
                "custom_label": args.custom_label,
                "start_date": args.start_date,
                "end_date": args.end_date,
            },
        )
        print(json.dumps(res))
        return 0

    if args.delete_rule:
        res = query_daemon_or_db(
            args.sock,
            args.db,
            {
                "cmd": "delete-rule",
                "rule_id": args.rule_id,
                "start_date": args.start_date,
                "end_date": args.end_date,
            },
        )
        print(json.dumps(res))
        return 0

    if args.list_rules:
        res = query_daemon_or_db(args.sock, args.db, {"cmd": "list-rules"})
        print(json.dumps(res))
        return 0

    if args.clear_old:
        res = query_daemon_or_db(
            args.sock, args.db, {"cmd": "clear-old", "days": args.days}
        )
        print(json.dumps(res))
        return 0

    return run_daemon(args.db, args.sock)


if __name__ == "__main__":
    sys.exit(main())
