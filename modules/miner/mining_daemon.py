#!/usr/bin/env python3
"""
Lightweight Stratum v1 Solo Bitcoin Lottery Mining Daemon for Rushell.

- Maintains a persistent TCP connection to a solo mining pool (Stratum v1).
- Performs ZERO hashing when idle.
- Hard-capped hashing:
  * Manual roll: strictly 10 double-SHA256 hashes per roll.
  * Auto mode: strictly 5 double-SHA256 hashes per second.
- Communicates with Quickshell via newline-delimited JSON over stdin/stdout:
  * stdin commands:
      {"cmd": "set_config", "pool_host": "...", "pool_port": 3333, "btc_address": "...", "worker": "rushell"}
      {"cmd": "connect"}
      {"cmd": "disconnect"}
      {"cmd": "roll"}
      {"cmd": "set_auto", "enabled": true|false}
      {"cmd": "status"}
      {"cmd": "quit"}
  * stdout events (JSON lines):
      {"type": "state", ...}
      {"type": "roll_result", "outcome": "normal"|"nearmiss"|"jackpot", "hashes": 10, ...}
"""

import binascii
import hashlib
import json
import os
import queue
import select
import socket
import struct
import sys
import threading
import time
from pathlib import Path


CONFIG_PATH = Path.home() / ".config" / "rushell" / "lottery_miner.json"
LOG_PATH = Path.home() / ".config" / "rushell" / "lottery_miner.log"

DEFAULT_CONFIG = {
    "pool_host": "public-pool.io",
    "pool_port": 3333,
    "btc_address": "",
    "worker": "jackpot-laptop",
    "test_mode": False,
    "auto_hash_rate": 5,
    "manual_hashes": 10,
}


def load_config() -> dict:
    cfg = dict(DEFAULT_CONFIG)
    try:
        if CONFIG_PATH.exists():
            with open(CONFIG_PATH, "r", encoding="utf-8") as f:
                data = json.load(f)
            if isinstance(data, dict):
                cfg.update(data)
    except Exception:
        pass
    return cfg


def save_config(cfg: dict) -> None:
    try:
        CONFIG_PATH.parent.mkdir(parents=True, exist_ok=True)
        with open(CONFIG_PATH, "w", encoding="utf-8") as f:
            json.dump(cfg, f, indent=2)
    except Exception:
        pass


def double_sha256(data: bytes) -> bytes:
    return hashlib.sha256(hashlib.sha256(data).digest()).digest()


def nbits_to_target(nbits_hex: str) -> int:
    nbits = int(nbits_hex, 16)
    exponent = nbits >> 24
    mantissa = nbits & 0x007FFFFF
    # Negative or zero compact target is invalid (0)
    if (nbits & 0x00800000) and mantissa != 0:
        return 0
    if exponent <= 3:
        return mantissa >> (8 * (3 - exponent))
    return mantissa << (8 * (exponent - 3))


def diff_to_target(difficulty: float) -> int:
    if difficulty <= 0:
        difficulty = 1.0
    # Bitcoin diff-1 target with full integer precision (avoid float64 truncation)
    diff1 = 0x00000000FFFF0000000000000000000000000000000000000000000000000000
    scale = 1_000_000_000_000
    d_scaled = max(1, int(round(float(difficulty) * scale)))
    return (diff1 * scale) // d_scaled


def swap_endian_words(hex_str: str) -> bytes:
    """Stratum prevhash uses 32-bit word-swapped little-endian format."""
    raw = bytes.fromhex(hex_str)
    out = bytearray()
    for i in range(0, len(raw), 4):
        out.extend(raw[i : i + 4][::-1])
    return bytes(out)


class StratumLotteryMiner:
    def __init__(self) -> None:
        self.cfg = load_config()
        self.lock = threading.Lock()
        self.cmd_queue: queue.Queue[dict] = queue.Queue()
        self.running = True

        # Connection state
        self.sock: socket.socket | None = None
        self.recv_buf = b""
        self.connected = False
        self.authorized = False
        self.connecting = False
        self.should_connect = not bool(self.cfg.get("test_mode", False)) and bool(
            str(self.cfg.get("btc_address", "")).strip()
        )
        self.last_error = ""
        self.msg_id = 1
        self.pending_requests: dict[int, dict] = {}

        # Stratum job state
        self.extranonce1 = ""
        self.extranonce2_size = 4
        self.extranonce2_counter = int.from_bytes(os.urandom(4), "big")
        self.difficulty = 1.0
        self.job: dict | None = None
        self.valid_job_ids: set[str] = set()
        self.job_received_at = 0.0
        self.nonce_cursor = 0

        # Controlled first-live-test guard
        self.controlled_live = False
        self.controlled_hash_budget = 10

        # Mining / stats state
        self.auto_enabled = False
        self.total_hashes = 0
        self.shares_submitted = 0
        self.shares_accepted = 0
        self.candidates_found = 0
        self.pool_submissions_accepted = 0
        self.network_confirmed_blocks = 0
        self.last_hash_hex = ""
        self.last_outcome = "normal"

        self._last_auto_tick = time.monotonic()
        self._last_reconnect_try = 0.0
        self._last_ping = 0.0

    def emit(self, payload: dict) -> None:
        try:
            sys.stdout.write(json.dumps(payload, separators=(",", ":")) + "\n")
            sys.stdout.flush()
        except Exception:
            pass

    def _audit_log(self, event: str, **fields: object) -> None:
        """Write sanitized Stratum audit event (never logs btc_address, worker, or password)."""
        record = {
            "type": "audit_log",
            "ts": round(time.time(), 3),
            "event": event,
        }
        for k, v in fields.items():
            if k in ("btc_address", "user", "password", "worker"):
                continue
            record[k] = v
        try:
            LOG_PATH.parent.mkdir(parents=True, exist_ok=True)
            with open(LOG_PATH, "a", encoding="utf-8") as f:
                f.write(json.dumps(record, separators=(",", ":")) + "\n")
        except Exception:
            pass
        self.emit(record)

    def emit_state(self) -> None:
        with self.lock:
            state = {
                "type": "state",
                "connected": self.connected,
                "authorized": self.authorized,
                "connecting": self.connecting,
                "has_job": self.job is not None,
                "difficulty": self.difficulty,
                "auto_enabled": self.auto_enabled,
                "total_hashes": self.total_hashes,
                "shares_submitted": self.shares_submitted,
                "shares_accepted": self.shares_accepted,
                "candidates_found": self.candidates_found,
                "pool_submissions_accepted": self.pool_submissions_accepted,
                "network_confirmed_blocks": self.network_confirmed_blocks,
                "last_error": self.last_error,
                "last_hash_hex": self.last_hash_hex,
                "pool_host": self.cfg.get("pool_host", "public-pool.io"),
                "pool_port": int(self.cfg.get("pool_port", 3333)),
                "btc_address": self.cfg.get("btc_address", ""),
                "worker": self.cfg.get("worker", "jackpot-laptop"),
                "test_mode": bool(self.cfg.get("test_mode", False)),
                "auto_hash_rate": max(1, min(1000, int(self.cfg.get("auto_hash_rate", 5)))),
                "manual_hashes": max(1, min(30, int(self.cfg.get("manual_hashes", 10)))),
            }
        self.emit(state)

    def _send_json(self, obj: dict) -> bool:
        if not self.sock:
            return False
        try:
            line = (json.dumps(obj) + "\n").encode("utf-8")
            self.sock.sendall(line)
            return True
        except Exception as e:
            self._close_socket(f"Send failed: {e}")
            return False

    def _next_id(self) -> int:
        mid = self.msg_id
        self.msg_id += 1
        return mid

    def _close_socket(self, err: str = "") -> None:
        if self.sock:
            try:
                self.sock.close()
            except Exception:
                pass
        self.sock = None
        self.recv_buf = b""
        self.connected = False
        self.authorized = False
        self.connecting = False
        self.job = None
        self.valid_job_ids.clear()
        self.job_received_at = 0.0
        self.pending_requests.clear()
        if err:
            self.last_error = err

    def _format_stratum_user(self) -> str:
        btc_addr = str(self.cfg.get("btc_address", "")).strip()
        worker = str(self.cfg.get("worker", "jackpot-laptop")).strip() or "jackpot-laptop"
        if "." in btc_addr:
            return btc_addr
        return f"{btc_addr}.{worker}"

    def connect_pool(self) -> None:
        host = str(self.cfg.get("pool_host", "")).strip()
        port = int(self.cfg.get("pool_port", 3333) or 3333)
        btc_addr = str(self.cfg.get("btc_address", "")).strip()
        worker = str(self.cfg.get("worker", "jackpot-laptop")).strip() or "jackpot-laptop"

        if not host:
            self.last_error = "Pool host is empty"
            self.emit_state()
            return
        if not btc_addr:
            self.last_error = "Set a BTC address before connecting live"
            self.emit_state()
            return

        self._close_socket()
        # Re-seed extranonce2 on every new connection/reconnect to avoid collisions
        self.extranonce2_counter = int.from_bytes(os.urandom(4), "big")
        self.connecting = True
        self.last_error = ""
        self.emit_state()

        try:
            sock = socket.create_connection((host, port), timeout=8.0)
            sock.settimeout(0.05)
            self.sock = sock
            self.connected = True
            self.connecting = False

            sub_id = self._next_id()
            self.pending_requests[sub_id] = {"method": "mining.subscribe"}
            self._send_json(
                {
                    "id": sub_id,
                    "method": "mining.subscribe",
                    "params": ["rushell-lottery/1.0"],
                }
            )

            auth_id = self._next_id()
            user = self._format_stratum_user()
            self.pending_requests[auth_id] = {"method": "mining.authorize"}
            self._send_json(
                {
                    "id": auth_id,
                    "method": "mining.authorize",
                    "params": [user, "x"],
                }
            )
            self._last_ping = time.monotonic()
        except Exception as e:
            self._close_socket(f"Pool connect error: {e}")

        self.emit_state()

    def _handle_stratum_message(self, msg: dict) -> None:
        mid = msg.get("id")
        method = msg.get("method")

        if mid is not None and mid in self.pending_requests:
            req = self.pending_requests.pop(mid)
            rmethod = req.get("method")
            err = msg.get("error")
            res = msg.get("result")

            if rmethod == "mining.subscribe":
                if err:
                    self.last_error = f"Subscribe error: {err}"
                elif isinstance(res, list) and len(res) >= 3:
                    en1 = str(res[1] or "")
                    en2_sz = int(res[2] or 4)
                    if en1 and 1 <= en2_sz <= 8:
                        self.extranonce1 = en1
                        self.extranonce2_size = en2_sz
                        self._audit_log(
                            "subscribe_ok",
                            extranonce1=self.extranonce1,
                            extranonce2_size=self.extranonce2_size,
                        )
                    else:
                        self.last_error = "Invalid extranonce from pool"
            elif rmethod == "mining.authorize":
                if err or res is False:
                    self.authorized = False
                    self.last_error = f"Auth rejected: {err or 'false'}"
                else:
                    self.authorized = True
                    self.last_error = ""
            elif rmethod == "mining.submit":
                candidate_found = bool(req.get("candidate_found", False))
                pool_accepted = not (err or res is False)
                # Stratum mining.submit only confirms pool receipt, NEVER Bitcoin network confirmation.
                network_confirmed = False
                if not pool_accepted:
                    outcome = "normal"
                    self.last_error = f"Share rejected: {err}"
                else:
                    self.shares_accepted += 1
                    if candidate_found:
                        self.pool_submissions_accepted += 1
                        outcome = "candidate_accepted"
                    else:
                        outcome = "nearmiss"
                self._audit_log(
                    "submit_response",
                    job_id=req.get("job_id", ""),
                    candidate_hash=req.get("hash_hex", ""),
                    candidate_found=candidate_found,
                    pool_submission_accepted=pool_accepted,
                    network_confirmed=network_confirmed,
                    error=str(err) if err else "",
                )
                self.emit(
                    {
                        "type": "roll_result",
                        "outcome": outcome,
                        "hashes": 0,
                        "accepted": pool_accepted,
                        "candidate_found": candidate_found,
                        "pool_submission_accepted": pool_accepted,
                        "network_confirmed": network_confirmed,
                        "hash_hex": req.get("hash_hex", ""),
                    }
                )
            self.emit_state()
            return

        if method == "mining.set_difficulty":
            params = msg.get("params") or []
            if params:
                try:
                    self.difficulty = max(1e-12, float(params[0]))
                except Exception:
                    pass
                self.emit_state()
        elif method == "mining.notify":
            params = msg.get("params") or []
            if len(params) >= 9:
                clean = bool(params[8])
                self.job = {
                    "job_id": str(params[0]),
                    "prevhash": str(params[1]),
                    "coinb1": str(params[2]),
                    "coinb2": str(params[3]),
                    "merkle_branch": [str(x) for x in (params[4] or [])],
                    "version": str(params[5]),
                    "nbits": str(params[6]),
                    "ntime": str(params[7]),
                    "clean_jobs": clean,
                }
                if clean:
                    self.valid_job_ids.clear()
                    self.nonce_cursor = 0
                self.valid_job_ids.add(self.job["job_id"])
                if len(self.valid_job_ids) > 16:
                    self.valid_job_ids = {self.job["job_id"]}
                self.job_received_at = time.monotonic()
                self._audit_log(
                    "job_notify",
                    job_id=self.job["job_id"],
                    difficulty=self.difficulty,
                    nbits=self.job["nbits"],
                    extranonce1=self.extranonce1,
                    extranonce2_size=self.extranonce2_size,
                    clean_jobs=clean,
                )
                self.emit_state()
        elif method == "mining.set_extranonce":
            params = msg.get("params") or []
            if len(params) >= 2:
                self.extranonce1 = str(params[0] or "")
                self.extranonce2_size = int(params[1] or 4)
                self.emit_state()
        elif method == "mining.ping":
            if mid is not None:
                self._send_json({"id": mid, "result": "pong", "error": None})

    def _poll_socket(self) -> None:
        if not self.sock:
            return
        try:
            ready, _, _ = select.select([self.sock], [], [], 0.0)
            if not ready:
                return
            chunk = self.sock.recv(65536)
            if not chunk:
                self._close_socket("Pool closed connection")
                self.emit_state()
                return
            self.recv_buf += chunk
            while b"\n" in self.recv_buf:
                line, self.recv_buf = self.recv_buf.split(b"\n", 1)
                text = line.decode("utf-8", errors="ignore").strip()
                if not text:
                    continue
                try:
                    msg = json.loads(text)
                    self._handle_stratum_message(msg)
                except Exception:
                    pass
        except BlockingIOError:
            pass
        except Exception as e:
            self._close_socket(f"Socket error: {e}")
            self.emit_state()

    def _build_merkle_root(self, coinbase_hash: bytes, branch: list[str]) -> bytes:
        cur = coinbase_hash
        for b_hex in branch:
            cur = double_sha256(cur + bytes.fromhex(b_hex))
        return cur

    def _build_header_prefix(self, job: dict, en2_hex: str) -> bytes:
        coinbase_bin = bytes.fromhex(job["coinb1"] + self.extranonce1 + en2_hex + job["coinb2"])
        coinbase_hash = double_sha256(coinbase_bin)
        merkle_root = self._build_merkle_root(coinbase_hash, job["merkle_branch"])

        version_le = bytes.fromhex(job["version"])[::-1]
        prevhash_le = swap_endian_words(job["prevhash"])
        ntime_le = bytes.fromhex(job["ntime"])[::-1]
        nbits_le = bytes.fromhex(job["nbits"])[::-1]

        header_prefix = version_le + prevhash_le + merkle_root + ntime_le + nbits_le
        if len(header_prefix) != 76:
            raise ValueError(f"Invalid header prefix length: {len(header_prefix)}")
        return header_prefix

    def perform_hashes(self, count: int, emit_roll_event: bool) -> None:
        """
        Compute strictly `count` double-SHA256 hashes against the current Stratum job.
        Hard-capped by caller: configured manual hashes or auto rate (1..30 H/s).
        """
        if self.cfg.get("test_mode", False) or count <= 0:
            return

        if not self.connected or not self.authorized or not self.job or not self.extranonce1:
            if emit_roll_event:
                self.emit(
                    {
                        "type": "roll_result",
                        "outcome": "normal",
                        "hashes": 0,
                        "error": self.last_error or "Waiting for pool job...",
                    }
                )
            return

        job = self.job
        if job["job_id"] not in self.valid_job_ids or (
            self.job_received_at > 0 and (time.monotonic() - self.job_received_at) > 300.0
        ):
            if emit_roll_event:
                self.emit(
                    {
                        "type": "roll_result",
                        "outcome": "normal",
                        "hashes": 0,
                        "error": "Waiting for fresh pool job...",
                    }
                )
            return

        if self.controlled_live:
            if self.controlled_hash_budget <= 0:
                if emit_roll_event:
                    self.emit(
                        {
                            "type": "roll_result",
                            "outcome": "normal",
                            "hashes": 0,
                            "error": "First live test budget (10 hashes) complete",
                        }
                    )
                return
            count = min(count, self.controlled_hash_budget, 10)

        en2_mask = (1 << (8 * self.extranonce2_size)) - 1
        self.extranonce2_counter = (self.extranonce2_counter + 1) & en2_mask
        en2_bytes = self.extranonce2_counter.to_bytes(self.extranonce2_size, "little")
        en2_hex = en2_bytes.hex()

        header_prefix = self._build_header_prefix(job, en2_hex)

        share_target = diff_to_target(self.difficulty)
        block_target = nbits_to_target(job["nbits"])

        best_outcome = "normal"
        last_hash_hex = ""
        submitted_share = False

        for _ in range(count):
            nonce = self.nonce_cursor & 0xFFFFFFFF
            self.nonce_cursor = (self.nonce_cursor + 1) & 0xFFFFFFFF
            header = header_prefix + struct.pack("<I", nonce)
            h_bytes = double_sha256(header)
            h_int = int.from_bytes(h_bytes[::-1], "big")
            last_hash_hex = h_bytes[::-1].hex()
            self.total_hashes += 1

            if h_int <= share_target:
                candidate_found = block_target > 0 and h_int <= block_target
                if candidate_found:
                    self.candidates_found += 1
                self.shares_submitted += 1
                submitted_share = True
                sub_id = self._next_id()
                self.pending_requests[sub_id] = {
                    "method": "mining.submit",
                    "job_id": job["job_id"],
                    "candidate_found": candidate_found,
                    "hash_hex": last_hash_hex,
                }
                user = self._format_stratum_user()
                self._send_json(
                    {
                        "id": sub_id,
                        "method": "mining.submit",
                        "params": [
                            user,
                            job["job_id"],
                            en2_hex,
                            job["ntime"],
                            f"{nonce:08x}",
                        ],
                    }
                )
                if candidate_found:
                    best_outcome = "candidate_accepted"
                elif best_outcome != "candidate_accepted":
                    best_outcome = "nearmiss"

            # If 32-bit nonce wrapped mid-batch, advance extranonce2 to avoid duplicate work
            if self.nonce_cursor == 0:
                self.extranonce2_counter = (self.extranonce2_counter + 1) & en2_mask
                en2_bytes = self.extranonce2_counter.to_bytes(self.extranonce2_size, "little")
                en2_hex = en2_bytes.hex()
                header_prefix = self._build_header_prefix(job, en2_hex)

        self.last_hash_hex = last_hash_hex
        self.last_outcome = best_outcome
        if self.controlled_live:
            self.controlled_hash_budget = max(0, self.controlled_hash_budget - count)

        if emit_roll_event and not submitted_share:
            self.emit(
                {
                    "type": "roll_result",
                    "outcome": best_outcome,
                    "hashes": count,
                    "hash_hex": last_hash_hex,
                }
            )
        self.emit_state()

    def handle_command(self, cmd_obj: dict) -> None:
        cmd = cmd_obj.get("cmd")
        if cmd == "quit":
            self.running = False
            self.should_connect = False
            self._close_socket()
            return
        if cmd == "status":
            self.emit_state()
            return
        if cmd == "set_config":
            for k in ("pool_host", "pool_port", "btc_address", "worker", "test_mode", "auto_hash_rate", "manual_hashes"):
                if k in cmd_obj:
                    self.cfg[k] = cmd_obj[k]
            self.cfg["auto_hash_rate"] = max(1, min(1000, int(self.cfg.get("auto_hash_rate", 5))))
            self.cfg["manual_hashes"] = max(1, min(30, int(self.cfg.get("manual_hashes", 10))))
            save_config(self.cfg)
            if self.cfg.get("test_mode", False):
                self.auto_enabled = False
                self.should_connect = False
                self._close_socket()
            self.emit_state()
            return
        if cmd == "connect_controlled":
            self.controlled_live = True
            self.controlled_hash_budget = 10
            self.auto_enabled = False
            self.should_connect = True
            self.cfg["test_mode"] = False
            save_config(self.cfg)
            self.connect_pool()
            return
        if cmd == "connect":
            self.controlled_live = False
            self.should_connect = True
            self.cfg["test_mode"] = False
            save_config(self.cfg)
            self.connect_pool()
            return
        if cmd == "disconnect":
            self.should_connect = False
            self.auto_enabled = False
            self._close_socket()
            self.emit_state()
            return
        if cmd == "set_auto":
            if self.controlled_live and bool(cmd_obj.get("enabled", False)):
                self.auto_enabled = False
                self.last_error = "Auto mode disabled in controlled live test"
                self.emit_state()
                return
            self.auto_enabled = bool(cmd_obj.get("enabled", False))
            self._last_auto_tick = time.monotonic()
            self.emit_state()
            return
        if cmd == "roll":
            count = max(1, min(30, int(self.cfg.get("manual_hashes", 10))))
            self.perform_hashes(count, emit_roll_event=True)
            return

    def run(self) -> None:
        def stdin_reader() -> None:
            for line in sys.stdin:
                text = line.strip()
                if not text:
                    continue
                try:
                    obj = json.loads(text)
                    self.cmd_queue.put(obj)
                except Exception:
                    pass
            self.cmd_queue.put({"cmd": "quit"})

        t = threading.Thread(target=stdin_reader, daemon=True)
        t.start()

        self._audit_log(
            "daemon_started",
            pool_host=self.cfg.get("pool_host", "public-pool.io"),
            pool_port=int(self.cfg.get("pool_port", 3333)),
            test_mode=bool(self.cfg.get("test_mode", False)),
        )
        self.emit_state()

        while self.running:
            while True:
                try:
                    cmd_obj = self.cmd_queue.get_nowait()
                except queue.Empty:
                    break
                self.handle_command(cmd_obj)
                if not self.running:
                    break

            if not self.running:
                break

            # Maintain persistent Stratum connection when in live mode
            if self.should_connect and not self.cfg.get("test_mode", False):
                if not self.connected and not self.connecting:
                    now = time.monotonic()
                    if now - self._last_reconnect_try >= 5.0:
                        self._last_reconnect_try = now
                        self.connect_pool()
                else:
                    self._poll_socket()

            # Auto-mining hard cap: configured hashes / sec (1..1000 H/s)
            if self.auto_enabled and not self.cfg.get("test_mode", False):
                now = time.monotonic()
                if now - self._last_auto_tick >= 1.0:
                    self._last_auto_tick = now
                    rate = max(1, min(1000, int(self.cfg.get("auto_hash_rate", 5))))
                    self.perform_hashes(rate, emit_roll_event=True)

            time.sleep(0.05)


if __name__ == "__main__":
    StratumLotteryMiner().run()
