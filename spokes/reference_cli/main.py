"""Reference CLI Spoke for Cozy OS (Milestone 2 end-to-end verifier)."""

from __future__ import annotations

import sys
import time
from pathlib import Path

_SPOKE_ROOT = Path(__file__).resolve().parent.parent
if str(_SPOKE_ROOT / "common") not in sys.path:
    sys.path.insert(0, str(_SPOKE_ROOT / "common"))

from cozy_spoke_sdk import (  # noqa: E402
    TelemetryClient,
    infer_inbox_dir,
    load_quest_request,
    parse_spoke_args,
    write_receipt,
)


def main(argv: list[str] | None = None) -> int:
    args = parse_spoke_args(argv)
    quest_path = Path(args.quest_file) if args.quest_file else None
    request = load_quest_request(quest_path) if quest_path else {
        "request_id": "req_ref_001",
        "spoke_id": "reference_cli",
        "hook_type": "habit_check",
        "title": "Reference CLI Verification",
        "parameters": {"prompt": "Type 'ok' to complete the reference challenge:"},
    }

    inbox_dir = infer_inbox_dir(quest_path, args.inbox_dir)
    telemetry = TelemetryClient(args.ws_url, request["spoke_id"], request["request_id"])
    telemetry.connect()
    telemetry.send_event("spoke_connected", {"title": request.get("title", "Reference CLI")})

    start_ts = time.monotonic()
    print(f"[reference_cli] Contract {request['request_id']} ({request['hook_type']})")
    prompt = request.get("parameters", {}).get("prompt", "Complete challenge? [Y/n]: ")
    response = input(f"{prompt} ").strip().lower()
    success = response in ("", "y", "yes", "ok", "done")

    duration_seconds = max(1, int(time.monotonic() - start_ts))
    accuracy = 1.0 if success else 0.0
    status = "success" if success else "failed"

    out_path = write_receipt(
        inbox_dir=inbox_dir,
        request_id=request["request_id"],
        spoke_id=request["spoke_id"],
        status=status,
        accuracy=accuracy,
        max_streak=1 if success else 0,
        duration_seconds=duration_seconds,
    )
    telemetry.send_event("receipt_ready", {"status": status, "accuracy": accuracy})
    telemetry.close()
    print(f"[reference_cli] Wrote receipt: {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
