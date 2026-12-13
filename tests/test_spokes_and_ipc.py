"""Automated tests for Cozy OS schemas, Math Forge, Reference CLI, and WebSocket telemetry."""

from __future__ import annotations

import base64
import hashlib
import json
import os
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "spokes" / "common"))
sys.path.insert(0, str(REPO_ROOT / "spokes" / "math_forge"))

from cozy_spoke_sdk import TelemetryClient, resolve_cozy_os_home  # noqa: E402
from problem_gen import generate_session  # noqa: E402


class TestSchemasAndSDK(unittest.TestCase):
    def test_schemas_are_valid_json(self) -> None:
        schema_dir = REPO_ROOT / "protocol" / "schemas"
        expected = [
            "manifest.schema.json",
            "quest_request.schema.json",
            "quest_receipt.schema.json",
            "hub_state.schema.json",
        ]
        for name in expected:
            path = schema_dir / name
            self.assertTrue(path.exists(), f"Missing schema: {path}")
            data = json.loads(path.read_text(encoding="utf-8"))
            self.assertIn("type", data)

    def test_resolve_cozy_os_home_respects_env(self) -> None:
        old = os.environ.get("COZY_OS_HOME")
        try:
            os.environ["COZY_OS_HOME"] = "C:/temp/custom_cozy"
            self.assertEqual(resolve_cozy_os_home(), Path("C:/temp/custom_cozy"))
        finally:
            if old is None:
                os.environ.pop("COZY_OS_HOME", None)
            else:
                os.environ["COZY_OS_HOME"] = old


class TestMathForgeProblemGen(unittest.TestCase):
    def test_problem_generation_all_hooks_and_difficulties(self) -> None:
        for hook in ("mental_math", "algebra_forge", "speed_drill"):
            for diff in range(1, 6):
                session = generate_session(hook_type=hook, difficulty=diff, count=8, seed=123)
                self.assertEqual(len(session), 8)
                for prob in session:
                    self.assertIsInstance(prob.answer, int)
                    self.assertTrue(len(prob.prompt) > 0)
                    self.assertTrue(len(prob.hint) > 0)


class TestSpokeEndToEndIPC(unittest.TestCase):
    def test_math_forge_auto_pass_writes_receipt(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            outbox = home / "outbox"
            inbox = home / "inbox"
            outbox.mkdir(parents=True)
            req_path = outbox / "req_001.json"
            req_path.write_text(
                json.dumps(
                    {
                        "protocol_version": "1.0",
                        "request_id": "req_001",
                        "spoke_id": "math_forge",
                        "hook_type": "mental_math",
                        "title": "Test Hearth Ledger",
                        "parameters": {"difficulty": 2, "count": 5, "min_accuracy": 0.75, "practice_allowed": True},
                        "rewards": {"skill_xp": 50, "town_aether": 100},
                    }
                ),
                encoding="utf-8",
            )
            proc = subprocess.run(
                [sys.executable, str(REPO_ROOT / "spokes" / "math_forge" / "main.py"), "--quest-file", str(req_path), "--auto-pass"],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            res_path = inbox / "res_001.json"
            self.assertTrue(res_path.exists(), "Expected res_001.json in inbox")
            receipt = json.loads(res_path.read_text(encoding="utf-8"))
            self.assertEqual(receipt["protocol_version"], "1.0")
            self.assertEqual(receipt["request_id"], "req_001")
            self.assertEqual(receipt["spoke_id"], "math_forge")
            self.assertEqual(receipt["status"], "success")
            self.assertEqual(receipt["metrics"]["accuracy"], 1.0)

    def test_math_forge_practice_mode_writes_no_receipt(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            outbox = home / "outbox"
            inbox = home / "inbox"
            outbox.mkdir(parents=True)
            req_path = outbox / "req_009.json"
            req_path.write_text(
                json.dumps(
                    {
                        "protocol_version": "1.0",
                        "request_id": "req_009",
                        "spoke_id": "math_forge",
                        "hook_type": "algebra_forge",
                        "parameters": {"difficulty": 1, "count": 4, "min_accuracy": 0.75, "practice_allowed": True},
                        "rewards": {"skill_xp": 40, "town_aether": 80},
                    }
                ),
                encoding="utf-8",
            )
            proc = subprocess.run(
                [
                    sys.executable,
                    str(REPO_ROOT / "spokes" / "math_forge" / "main.py"),
                    "--quest-file",
                    str(req_path),
                    "--auto-pass",
                    "--practice",
                ],
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            self.assertFalse((inbox / "res_009.json").exists())

    def test_reference_cli_spoke_writes_receipt(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            outbox = home / "outbox"
            inbox = home / "inbox"
            outbox.mkdir(parents=True)
            req_path = outbox / "req_002.json"
            req_path.write_text(
                json.dumps(
                    {
                        "protocol_version": "1.0",
                        "request_id": "req_002",
                        "spoke_id": "reference_cli",
                        "hook_type": "habit_check",
                        "parameters": {"prompt": "Confirm:"},
                        "rewards": {"skill_xp": 25, "town_aether": 40},
                    }
                ),
                encoding="utf-8",
            )
            proc = subprocess.run(
                [sys.executable, str(REPO_ROOT / "spokes" / "reference_cli" / "main.py"), "--quest-file", str(req_path)],
                input="ok\n",
                capture_output=True,
                text=True,
                check=False,
            )
            self.assertEqual(proc.returncode, 0, proc.stderr)
            res_path = inbox / "res_002.json"
            self.assertTrue(res_path.exists())
            receipt = json.loads(res_path.read_text(encoding="utf-8"))
            self.assertEqual(receipt["status"], "success")


class TestWebSocketTelemetry(unittest.TestCase):
    def test_telemetry_client_sends_masked_rfc6455_frames(self) -> None:
        received_events: list[dict] = []
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        srv.bind(("127.0.0.1", 0))
        srv.listen(1)
        port = srv.getsockname()[1]

        def server_worker() -> None:
            conn, _ = srv.accept()
            with conn:
                data = conn.recv(4096).decode("ascii", errors="ignore")
                key_line = [ln for ln in data.split("\r\n") if ln.lower().startswith("sec-websocket-key:")][0]
                key = key_line.split(":", 1)[1].strip()
                accept = base64.b64encode(
                    hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode("ascii")).digest()
                ).decode("ascii")
                conn.sendall(
                    (
                        "HTTP/1.1 101 Switching Protocols\r\n"
                        "Upgrade: websocket\r\n"
                        "Connection: Upgrade\r\n"
                        f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
                    ).encode("ascii")
                )
                for _ in range(2):
                    hdr = conn.recv(2)
                    if len(hdr) < 2:
                        break
                    length = hdr[1] & 0x7F
                    if length == 126:
                        length = struct.unpack("!H", conn.recv(2))[0]
                    mask = conn.recv(4)
                    masked = conn.recv(length)
                    unmasked = bytes(b ^ mask[i % 4] for i, b in enumerate(masked))
                    received_events.append(json.loads(unmasked.decode("utf-8")))

        t = threading.Thread(target=server_worker, daemon=True)
        t.start()

        client = TelemetryClient(f"ws://127.0.0.1:{port}", "math_forge", "req_ws_1")
        self.assertTrue(client.connect(timeout=1.0))
        self.assertTrue(client.send_event("spoke_connected", {"title": "WS Test"}))
        self.assertTrue(client.send_event("progress", {"completed": 1, "total": 2}))
        client.close()
        t.join(timeout=2.0)
        srv.close()

        self.assertEqual(len(received_events), 2)
        self.assertEqual(received_events[0]["event"], "spoke_connected")
        self.assertEqual(received_events[1]["event"], "progress")


if __name__ == "__main__":
    unittest.main()
