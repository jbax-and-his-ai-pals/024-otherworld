"""Shared SDK for Cozy OS Python Spokes (zero external dependencies)."""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import socket
import struct
import urllib.parse
from pathlib import Path
from typing import Any


def resolve_cozy_os_home() -> Path:
    """Resolve the Cozy OS data directory identically to Godot CozyPaths."""
    env_home = os.environ.get("COZY_OS_HOME", "").strip()
    if env_home:
        return Path(env_home)

    if os.name == "nt":
        local_app = os.environ.get("LOCALAPPDATA", "").strip()
        if local_app:
            return Path(local_app) / "cozy_os"
        user_profile = os.environ.get("USERPROFILE", "").strip()
        if user_profile:
            return Path(user_profile) / ".local" / "share" / "cozy_os"
        return Path.home() / ".local" / "share" / "cozy_os"

    xdg_data = os.environ.get("XDG_DATA_HOME", "").strip()
    if xdg_data:
        return Path(xdg_data) / "cozy_os"
    return Path.home() / ".local" / "share" / "cozy_os"


def parse_spoke_args(argv: list[str] | None = None) -> argparse.Namespace:
    """Parse standard Cozy OS spoke CLI arguments."""
    parser = argparse.ArgumentParser(description="Cozy OS Spoke")
    parser.add_argument("--quest-file", type=str, default=None, help="Path to outbox req_<id>.json")
    parser.add_argument("--inbox-dir", type=str, default=None, help="Override inbox directory")
    parser.add_argument(
        "--ws-url",
        type=str,
        default="ws://127.0.0.1:9420",
        help="Local Hub WebSocket telemetry URL",
    )
    parser.add_argument("--cli", action="store_true", help="Run in interactive terminal CLI mode")
    parser.add_argument("--auto-pass", action="store_true", help="Headless auto-pass mode for testing")
    parser.add_argument(
        "--simulate-accuracy",
        type=float,
        default=1.0,
        help="Target accuracy (0.0-1.0) in --auto-pass mode",
    )
    parser.add_argument("--practice", action="store_true", help="Run in Practice Mode (no receipt written)")
    return parser.parse_args(argv)


def load_quest_request(quest_file: Path) -> dict[str, Any]:
    """Load and validate a Cozy OS v1.0 QuestRequirement JSON file."""
    with quest_file.open("r", encoding="utf-8") as fh:
        data = json.load(fh)
    required = ("protocol_version", "request_id", "spoke_id", "hook_type", "parameters", "rewards")
    missing = [key for key in required if key not in data]
    if missing:
        raise ValueError(f"Quest request missing required keys: {missing}")
    return data


def infer_inbox_dir(quest_file: Path | None, override: str | None = None) -> Path:
    """Infer inbox directory from explicit override, quest_file location, or COZY_OS_HOME."""
    if override:
        return Path(override)
    if quest_file is not None and quest_file.parent.name == "outbox":
        return quest_file.parent.parent / "inbox"
    return resolve_cozy_os_home() / "inbox"


def _receipt_filename(request_id: str) -> str:
    suffix = request_id[4:] if request_id.startswith("req_") else request_id
    return f"res_{suffix}.json"


def write_receipt(
    inbox_dir: Path,
    request_id: str,
    spoke_id: str,
    status: str,
    accuracy: float,
    max_streak: int,
    duration_seconds: int,
    extra_metrics: dict[str, Any] | None = None,
) -> Path:
    """Atomically write a Cozy OS v1.0 completion receipt to inbox/res_<id>.json."""
    inbox_dir.mkdir(parents=True, exist_ok=True)
    metrics: dict[str, Any] = {
        "accuracy": round(max(0.0, min(1.0, float(accuracy))), 4),
        "max_streak": max(0, int(max_streak)),
        "duration_seconds": max(0, int(duration_seconds)),
    }
    if extra_metrics:
        metrics.update(extra_metrics)

    payload = {
        "protocol_version": "1.0",
        "request_id": request_id,
        "spoke_id": spoke_id,
        "status": status,
        "metrics": metrics,
    }

    target = inbox_dir / _receipt_filename(request_id)
    tmp_path = target.with_suffix(".json.tmp")
    with tmp_path.open("w", encoding="utf-8") as fh:
        json.dump(payload, fh, indent=2)
        fh.flush()
        os.fsync(fh.fileno())
    os.replace(tmp_path, target)
    return target


class TelemetryClient:
    """Lightweight stdlib RFC 6455 WebSocket client for optional live Hub telemetry."""

    _WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

    def __init__(self, ws_url: str, spoke_id: str, request_id: str = "free_practice") -> None:
        self.ws_url = ws_url
        self.spoke_id = spoke_id
        self.request_id = request_id
        self._sock: socket.socket | None = None
        self.connected = False

    def connect(self, timeout: float = 0.5) -> bool:
        """Attempt WebSocket handshake; fail silently if Hub is offline."""
        try:
            parsed = urllib.parse.urlparse(self.ws_url)
            host = parsed.hostname or "127.0.0.1"
            port = parsed.port or 9420
            path = parsed.path or "/"
            if parsed.query:
                path = f"{path}?{parsed.query}"

            sock = socket.create_connection((host, port), timeout=timeout)
            sock.settimeout(timeout)

            key = base64.b64encode(os.urandom(16)).decode("ascii")
            handshake = (
                f"GET {path} HTTP/1.1\r\n"
                f"Host: {host}:{port}\r\n"
                f"Upgrade: websocket\r\n"
                f"Connection: Upgrade\r\n"
                f"Sec-WebSocket-Key: {key}\r\n"
                f"Sec-WebSocket-Version: 13\r\n\r\n"
            )
            sock.sendall(handshake.encode("ascii"))

            response = b""
            while b"\r\n\r\n" not in response:
                chunk = sock.recv(1024)
                if not chunk:
                    break
                response += chunk

            expected_accept = base64.b64encode(
                hashlib.sha1((key + self._WS_GUID).encode("ascii")).digest()
            ).decode("ascii")
            header_text = response.decode("ascii", errors="ignore")
            if "101" in header_text and expected_accept in header_text:
                self._sock = sock
                self.connected = True
                return True

            sock.close()
        except OSError:
            pass
        self.connected = False
        self._sock = None
        return False

    def send_event(self, event: str, payload: dict[str, Any] | None = None) -> bool:
        """Send a masked RFC 6455 JSON text frame to the Hub."""
        if not self.connected or self._sock is None:
            return False

        message = json.dumps(
            {
                "protocol_version": "1.0",
                "spoke_id": self.spoke_id,
                "request_id": self.request_id,
                "event": event,
                "payload": payload or {},
            }
        ).encode("utf-8")

        frame = self._encode_masked_text_frame(message)
        try:
            self._sock.sendall(frame)
            return True
        except OSError:
            self.close()
            return False

    def close(self) -> None:
        if self._sock is not None:
            try:
                self._sock.close()
            except OSError:
                pass
        self._sock = None
        self.connected = False

    @staticmethod
    def _encode_masked_text_frame(payload: bytes) -> bytes:
        length = len(payload)
        header = bytearray([0x81])  # FIN=1, opcode=0x1 (text)
        if length < 126:
            header.append(0x80 | length)
        elif length < 65536:
            header.append(0x80 | 126)
            header.extend(struct.pack("!H", length))
        else:
            header.append(0x80 | 127)
            header.extend(struct.pack("!Q", length))

        mask_key = os.urandom(4)
        header.extend(mask_key)
        masked = bytes(b ^ mask_key[i % 4] for i, b in enumerate(payload))
        return bytes(header) + masked
