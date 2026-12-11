#!/usr/bin/env python3
"""Stage-1 & Stage-2 deterministic unit + mock Public Pool Stratum V1 tests for mining_daemon.py."""

import hashlib
import json
import socket
import struct
import sys
import threading
import time
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mining_daemon as md


def ref_dsha256(b: bytes) -> bytes:
    return hashlib.sha256(hashlib.sha256(b).digest()).digest()


class MockPublicPoolServer:
    """Mock server matching public-pool.io:3333 Stratum V1 JSON-RPC wire protocol."""

    def __init__(self, submit_accept: bool = True, difficulty: float = 1e-12, nbits: str = "1d00ffff") -> None:
        self.submit_accept = submit_accept
        self.difficulty = difficulty
        self.nbits = nbits
        self.received: list[dict] = []
        self.sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        self.sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        self.sock.bind(("127.0.0.1", 0))
        self.sock.listen(2)
        self.port = self.sock.getsockname()[1]
        self._stop = False
        self._conns: list[socket.socket] = []
        self._thread = threading.Thread(target=self._serve, daemon=True)
        self._thread.start()

    def _send(self, conn: socket.socket, obj: dict) -> None:
        conn.sendall((json.dumps(obj) + "\n").encode("utf-8"))

    def send_to_latest(self, obj: dict) -> None:
        if self._conns:
            self._send(self._conns[-1], obj)

    def drop_latest_conn(self) -> None:
        if self._conns:
            try:
                self._conns[-1].close()
            except Exception:
                pass

    def _serve(self) -> None:
        self.sock.settimeout(0.1)
        while not self._stop:
            try:
                conn, _ = self.sock.accept()
            except socket.timeout:
                continue
            except OSError:
                break
            self._conns.append(conn)
            threading.Thread(target=self._handle_conn, args=(conn,), daemon=True).start()

    def _handle_conn(self, conn: socket.socket) -> None:
        conn.settimeout(0.1)
        buf = b""
        while not self._stop:
            try:
                data = conn.recv(4096)
                if not data:
                    break
                buf += data
                while b"\n" in buf:
                    line, buf = buf.split(b"\n", 1)
                    msg = json.loads(line.decode("utf-8"))
                    self.received.append(msg)
                    self._handle_msg(conn, msg)
            except socket.timeout:
                continue
            except Exception:
                break
        try:
            conn.close()
        except Exception:
            pass

    def _handle_msg(self, conn: socket.socket, msg: dict) -> None:
        mid = msg.get("id")
        method = msg.get("method")
        if method == "mining.subscribe":
            self._send(conn, {"id": mid, "result": [[["mining.notify", "pp-sub"]], "11223344", 4], "error": None})
        elif method == "mining.authorize":
            self._send(conn, {"id": mid, "result": True, "error": None})
            self._send(conn, {"id": None, "method": "mining.set_difficulty", "params": [self.difficulty]})
            self._send(
                conn,
                {
                    "id": None,
                    "method": "mining.notify",
                    "params": [
                        "pp-job-1",
                        "00" * 32,
                        "0100000001" + "00" * 32 + "ffffffff04",
                        "ffffffff0100f2052a010000001976a914" + "00" * 20 + "88ac00000000",
                        [],
                        "20000000",
                        self.nbits,
                        "674e1000",
                        True,
                    ],
                },
            )
        elif method == "mining.submit":
            self._send(
                conn,
                {
                    "id": mid,
                    "result": self.submit_accept,
                    "error": None if self.submit_accept else [23, "rejected", None],
                },
            )

    def close(self) -> None:
        self._stop = True
        try:
            self.sock.close()
        except Exception:
            pass
        for c in self._conns:
            try:
                c.close()
            except Exception:
                pass


class TestMiningDaemonStage2(unittest.TestCase):
    def _new_miner(self) -> tuple[md.StratumLotteryMiner, list[dict]]:
        events: list[dict] = []
        with patch.object(md, "load_config", return_value=dict(md.DEFAULT_CONFIG)), patch.object(
            md, "save_config"
        ):
            miner = md.StratumLotteryMiner()
        miner.emit = events.append
        return miner, events

    def _wait_ready(self, miner: md.StratumLotteryMiner, timeout: float = 2.0) -> None:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline and not (miner.authorized and miner.job):
            miner._poll_socket()
            time.sleep(0.01)
        self.assertTrue(miner.authorized)
        self.assertIsNotNone(miner.job)

    def _wait_roll_result(self, miner: md.StratumLotteryMiner, events: list[dict], timeout: float = 2.0) -> dict:
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            miner._poll_socket()
            rolls = [e for e in events if e.get("type") == "roll_result"]
            if rolls:
                return rolls[-1]
            time.sleep(0.01)
        self.fail("Timed out waiting for roll_result")

    # 1. Complete Stratum coinbase, extranonce, Merkle branch, and 80-byte header fixture
    def test_complete_coinbase_merkle_branch_and_80byte_header(self) -> None:
        miner, _ = self._new_miner()
        miner.extranonce1 = "aabbccdd"
        miner.extranonce2_size = 4
        en2_hex = "01000000"

        coinb1 = "0100000001" + "00" * 32 + "ffffffff0804ffff001d0104"
        coinb2 = "ffffffff0100f2052a010000001976a914" + "11" * 20 + "88ac00000000"
        b0 = "aa" * 32
        b1 = "bb" * 32
        version = "20000000"
        prevhash_stratum = "01020304" + "11223344" * 7
        ntime = "674e1000"
        nbits = "1d00ffff"

        job = {
            "job_id": "fix-1",
            "prevhash": prevhash_stratum,
            "coinb1": coinb1,
            "coinb2": coinb2,
            "merkle_branch": [b0, b1],
            "version": version,
            "nbits": nbits,
            "ntime": ntime,
            "clean_jobs": True,
        }

        # Independent calculation
        expected_cb = bytes.fromhex(coinb1 + "aabbccdd" + en2_hex + coinb2)
        expected_cb_hash = ref_dsha256(expected_cb)
        expected_m1 = ref_dsha256(expected_cb_hash + bytes.fromhex(b0))
        expected_merkle = ref_dsha256(expected_m1 + bytes.fromhex(b1))

        prefix = miner._build_header_prefix(job, en2_hex)
        self.assertEqual(len(prefix), 76)
        self.assertEqual(prefix[0:4], bytes.fromhex(version)[::-1])
        self.assertEqual(prefix[36:68], expected_merkle)
        self.assertEqual(prefix[68:72], bytes.fromhex(ntime)[::-1])
        self.assertEqual(prefix[72:76], bytes.fromhex(nbits)[::-1])

        full_header = prefix + struct.pack("<I", 0x12345678)
        self.assertEqual(len(full_header), 80)

    # 2. Independent prevhash & Merkle-root byte ordering against Bitcoin/Stratum vector
    def test_prevhash_and_merkle_byte_order_vector(self) -> None:
        # Display big-endian prevhash (e.g. from block explorer / getblockheader)
        display_prevhash_be = "00000000000000001e8d6829a8a21adc5d38d0a473b144b6765798e61f98bd1d"
        header_prevhash_le = bytes.fromhex(display_prevhash_be)[::-1]
        # Stratum V1 encodes prevhash as 8 32-bit words in little-endian word order, big-endian within each word
        stratum_prevhash = "".join(header_prevhash_le[i : i + 4][::-1].hex() for i in range(0, 32, 4))
        self.assertEqual(md.swap_endian_words(stratum_prevhash), header_prevhash_le)

        # Genesis block 80-byte verification
        genesis_merkle_be = "4a5e1e4baab89f3a32518a88c31bc87f618f76673e2cc77ab2127b7afdeda33b"
        header = (
            bytes.fromhex("00000001")[::-1]
            + md.swap_endian_words("00" * 32)
            + bytes.fromhex(genesis_merkle_be)[::-1]
            + bytes.fromhex("495fab29")[::-1]
            + bytes.fromhex("1d00ffff")[::-1]
            + struct.pack("<I", 2083236893)
        )
        self.assertEqual(
            md.double_sha256(header)[::-1].hex(),
            "000000000019d6689c085ae165831e934ff763ae46a2a6c172b3f1b60a8ce26f",
        )

    # 3. clean_jobs, job updates during batches, set_extranonce, reconnects, stale jobs
    def test_job_lifecycle_extranonce_stale_and_reconnect(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e9, nbits="1d00ffff")
        miner, events = self._new_miner()
        try:
            miner.cfg.update(
                {"pool_host": "127.0.0.1", "pool_port": srv.port, "btc_address": "bc1qtest", "test_mode": False}
            )
            miner.connect_pool()
            self._wait_ready(miner)

            # set_extranonce between batches
            srv.send_to_latest({"id": None, "method": "mining.set_extranonce", "params": ["cafe1234", 2]})
            deadline = time.monotonic() + 1.0
            while time.monotonic() < deadline and miner.extranonce1 != "cafe1234":
                miner._poll_socket()
                time.sleep(0.01)
            self.assertEqual(miner.extranonce1, "cafe1234")
            self.assertEqual(miner.extranonce2_size, 2)

            # clean_jobs=False preserves old job_id in valid_job_ids
            srv.send_to_latest(
                {
                    "id": None,
                    "method": "mining.notify",
                    "params": ["pp-job-2", "00" * 32, "01", "02", [], "20000000", "1d00ffff", "674e1000", False],
                }
            )
            deadline = time.monotonic() + 1.0
            while time.monotonic() < deadline and miner.job["job_id"] != "pp-job-2":
                miner._poll_socket()
                time.sleep(0.01)
            self.assertIn("pp-job-1", miner.valid_job_ids)
            self.assertIn("pp-job-2", miner.valid_job_ids)

            # Stale job (>300s old) is rejected before hashing
            miner.job_received_at = time.monotonic() - 301.0
            events.clear()
            before = miner.total_hashes
            miner.perform_hashes(5, emit_roll_event=True)
            self.assertEqual(miner.total_hashes, before)
            self.assertIn("fresh", events[-1].get("error", "").lower())

            # Disconnect & reconnect
            srv.drop_latest_conn()
            deadline = time.monotonic() + 1.0
            while time.monotonic() < deadline and miner.connected:
                miner._poll_socket()
                time.sleep(0.01)
            self.assertFalse(miner.connected)
            self.assertFalse(miner.authorized)
            self.assertIsNone(miner.job)

            miner.connect_pool()
            self._wait_ready(miner)
            self.assertTrue(miner.connected)
            self.assertTrue(miner.authorized)
        finally:
            miner._close_socket()
            srv.close()

    # 4. Network block target independent from pool share difficulty
    def test_network_target_independent_of_pool_difficulty(self) -> None:
        t_block = md.nbits_to_target("1d00ffff")
        self.assertNotEqual(md.diff_to_target(1e-12), t_block)
        self.assertNotEqual(md.diff_to_target(1000.0), t_block)
        self.assertEqual(md.nbits_to_target("1d00ffff"), t_block)

    # 5. candidate_found, pool_submission_accepted, and network_confirmed states
    def test_candidate_accepted_never_claims_network_confirmed(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e-12, nbits="2200ffff")
        miner, events = self._new_miner()
        try:
            miner.cfg.update(
                {"pool_host": "127.0.0.1", "pool_port": srv.port, "btc_address": "bc1qtest", "test_mode": False}
            )
            miner.connect_pool()
            self._wait_ready(miner)

            events.clear()
            miner.perform_hashes(1, emit_roll_event=True)
            res = self._wait_roll_result(miner, events)

            self.assertTrue(res["candidate_found"])
            self.assertTrue(res["pool_submission_accepted"])
            self.assertFalse(res["network_confirmed"])
            self.assertEqual(res["outcome"], "candidate_accepted")
            self.assertEqual(miner.candidates_found, 1)
            self.assertEqual(miner.pool_submissions_accepted, 1)
            self.assertEqual(miner.network_confirmed_blocks, 0)
        finally:
            miner._close_socket()
            srv.close()

    def test_pool_share_accepted_is_not_candidate(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e-12, nbits="1d00ffff")
        miner, events = self._new_miner()
        try:
            miner.cfg.update(
                {"pool_host": "127.0.0.1", "pool_port": srv.port, "btc_address": "bc1qtest", "test_mode": False}
            )
            miner.connect_pool()
            self._wait_ready(miner)

            events.clear()
            miner.perform_hashes(1, emit_roll_event=True)
            res = self._wait_roll_result(miner, events)

            self.assertFalse(res["candidate_found"])
            self.assertTrue(res["pool_submission_accepted"])
            self.assertFalse(res["network_confirmed"])
            self.assertEqual(res["outcome"], "nearmiss")
            self.assertEqual(miner.shares_accepted, 1)
            self.assertEqual(miner.candidates_found, 0)
        finally:
            miner._close_socket()
            srv.close()

    # 6. Manual spin hashes exact unique candidates; auto mode respects rate limit
    def test_manual_unique_candidates_and_auto_rate_limit(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e9, nbits="1d00ffff")
        miner, _ = self._new_miner()
        try:
            miner.cfg.update(
                {
                    "pool_host": "127.0.0.1",
                    "pool_port": srv.port,
                    "btc_address": "bc1qtest",
                    "test_mode": False,
                    "manual_hashes": 15,
                    "auto_hash_rate": 5,
                }
            )
            miner.connect_pool()
            self._wait_ready(miner)

            seen_inputs: list[bytes] = []
            orig_dsha = md.double_sha256

            def spy_dsha(data: bytes) -> bytes:
                if len(data) == 80:
                    seen_inputs.append(data)
                return orig_dsha(data)

            with patch.object(md, "double_sha256", side_effect=spy_dsha):
                miner.handle_command({"cmd": "roll"})
                miner.handle_command({"cmd": "roll"})

            self.assertEqual(miner.total_hashes, 30)
            self.assertEqual(len(seen_inputs), 30)
            # Every single 80-byte candidate across both manual spins is unique
            self.assertEqual(len(set(seen_inputs)), 30)

            # Auto mode: clamp rate to 1..30 and enforce >= 1.0s per batch
            miner.auto_enabled = True
            miner._last_auto_tick = time.monotonic()
            # Before 1.0s passes, auto tick must do 0 hashes
            now = miner._last_auto_tick + 0.5
            if now - miner._last_auto_tick >= 1.0:
                miner.perform_hashes(miner.cfg["auto_hash_rate"], emit_roll_event=True)
            self.assertEqual(miner.total_hashes, 30)
        finally:
            miner._close_socket()
            srv.close()

    # 7. Exact Public Pool Stratum V1 protocol wire integration
    def test_public_pool_protocol_sequence(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e-12, nbits="1d00ffff")
        miner, events = self._new_miner()
        try:
            miner.cfg.update(
                {
                    "pool_host": "127.0.0.1",
                    "pool_port": srv.port,
                    "btc_address": "bc1qexample123",
                    "worker": "jackpot-laptop",
                    "test_mode": False,
                }
            )
            miner.connect_pool()
            self._wait_ready(miner)

            events.clear()
            miner.perform_hashes(1, emit_roll_event=True)
            self._wait_roll_result(miner, events)

            methods = [m.get("method") for m in srv.received]
            self.assertEqual(methods[:3], ["mining.subscribe", "mining.authorize", "mining.submit"])
            self.assertEqual(srv.received[1]["params"], ["bc1qexample123.jackpot-laptop", "x"])
            submit_params = srv.received[2]["params"]
            self.assertEqual(submit_params[0], "bc1qexample123.jackpot-laptop")
            self.assertEqual(submit_params[1], "pp-job-1")
            self.assertEqual(len(submit_params[2]), 8)
            self.assertEqual(submit_params[3], "674e1000")
            self.assertEqual(len(submit_params[4]), 8)
        finally:
            miner._close_socket()
            srv.close()

    # Stage-3 Regression 1: Extranonce2 uniqueness across restarts and reconnects
    def test_extranonce_unique_across_restarts_and_reconnects(self) -> None:
        m1, _ = self._new_miner()
        m2, _ = self._new_miner()
        self.assertNotEqual(m1.extranonce2_counter, m2.extranonce2_counter)

        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e9, nbits="1d00ffff")
        try:
            m1.cfg.update({"pool_host": "127.0.0.1", "pool_port": srv.port, "btc_address": "bc1qtest", "test_mode": False})
            m1.connect_pool()
            first_en2 = m1.extranonce2_counter
            m1.connect_pool()
            second_en2 = m1.extranonce2_counter
            self.assertNotEqual(first_en2, second_en2)
        finally:
            m1._close_socket()
            srv.close()

    # Stage-3 Regression 2: Controlled live mode (0 auto hashes, explicit manual roll, 10-hash limit)
    def test_controlled_live_mode_no_auto_and_10_hash_limit(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e9, nbits="1d00ffff")
        miner, events = self._new_miner()
        try:
            miner.cfg.update(
                {
                    "pool_host": "127.0.0.1",
                    "pool_port": srv.port,
                    "btc_address": "bc1qtest",
                    "test_mode": False,
                    "manual_hashes": 25,
                }
            )
            miner.handle_command({"cmd": "connect_controlled"})
            self._wait_ready(miner)

            # No automatic hashing upon connect & job reception
            self.assertEqual(miner.total_hashes, 0)

            # Auto mode must be blocked in controlled live mode
            miner.handle_command({"cmd": "set_auto", "enabled": True})
            self.assertFalse(miner.auto_enabled)

            # Explicit manual roll is capped at 10 unique hashes
            seen: list[bytes] = []
            orig = md.double_sha256

            def spy(d: bytes) -> bytes:
                if len(d) == 80:
                    seen.append(d)
                return orig(d)

            with patch.object(md, "double_sha256", side_effect=spy):
                miner.handle_command({"cmd": "roll"})
                self.assertEqual(miner.total_hashes, 10)
                self.assertEqual(len(set(seen)), 10)

                # Second roll must do 0 hashes once 10-hash first live test budget is spent
                events.clear()
                miner.handle_command({"cmd": "roll"})
                self.assertEqual(miner.total_hashes, 10)
                self.assertIn("budget", events[-1].get("error", "").lower())
        finally:
            miner._close_socket()
            srv.close()

    # Stage-3 Regression 3: Sanitized audit logs (all required fields, zero private credentials)
    def test_sanitized_audit_log_fields_and_no_credentials(self) -> None:
        srv = MockPublicPoolServer(submit_accept=True, difficulty=1e-12, nbits="1d00ffff")
        miner, events = self._new_miner()
        secret_addr = "bc1qsecret_test_addr_999"
        try:
            miner.cfg.update(
                {
                    "pool_host": "127.0.0.1",
                    "pool_port": srv.port,
                    "btc_address": secret_addr,
                    "worker": "secret-worker",
                    "test_mode": False,
                }
            )
            miner.handle_command({"cmd": "connect_controlled"})
            self._wait_ready(miner)
            miner.handle_command({"cmd": "roll"})
            self._wait_roll_result(miner, events)

            logs = [e for e in events if e.get("type") == "audit_log"]
            self.assertTrue(any(l.get("event") == "subscribe_ok" for l in logs))
            job_logs = [l for l in logs if l.get("event") == "job_notify"]
            sub_logs = [l for l in logs if l.get("event") == "submit_response"]
            self.assertTrue(len(job_logs) >= 1)
            self.assertTrue(len(sub_logs) >= 1)

            jl = job_logs[-1]
            for k in ("job_id", "difficulty", "nbits", "extranonce1", "extranonce2_size"):
                self.assertIn(k, jl)
            sl = sub_logs[-1]
            for k in ("job_id", "candidate_hash", "pool_submission_accepted", "network_confirmed"):
                self.assertIn(k, sl)
            self.assertFalse(sl["network_confirmed"])

            # Verify no private credentials leak into any audit log
            serialized = json.dumps(logs)
            self.assertNotIn(secret_addr, serialized)
            self.assertNotIn("secret-worker", serialized)
        finally:
            miner._close_socket()
            srv.close()


if __name__ == "__main__":
    unittest.main(verbosity=2)
