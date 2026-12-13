"""Arithmancy / Math Forge Spoke for Cozy OS.

Supports Tkinter GUI (default), interactive terminal CLI (--cli), and headless
auto-pass verification (--auto-pass).
"""

from __future__ import annotations

import sys
import time
from pathlib import Path
from typing import Any

# Ensure spokes/common is importable regardless of cwd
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
from problem_gen import MathProblem, generate_session  # noqa: E402


SPOKE_ID = "math_forge"


def build_session_config(args: Any) -> dict[str, Any]:
    quest_path = Path(args.quest_file) if args.quest_file else None
    request: dict[str, Any] | None = None
    if quest_path is not None and quest_path.exists():
        request = load_quest_request(quest_path)

    params = request.get("parameters", {}) if request else {}
    return {
        "quest_path": quest_path,
        "inbox_dir": infer_inbox_dir(quest_path, args.inbox_dir),
        "request_id": request["request_id"] if request else "free_practice",
        "title": request.get("title", "Arithmancy Forge Session") if request else "Free Forge Practice",
        "hook_type": request["hook_type"] if request else "mental_math",
        "difficulty": int(params.get("difficulty", 2)),
        "count": int(params.get("count", 6)),
        "min_accuracy": float(params.get("min_accuracy", 0.75)),
        "practice_allowed": bool(params.get("practice_allowed", True)),
        "is_live": (request is not None) and (not args.practice),
        "ws_url": args.ws_url,
    }


def compute_status(accuracy: float, min_accuracy: float) -> str:
    if accuracy >= min_accuracy:
        return "success"
    if accuracy >= 0.5:
        return "partial"
    return "failed"


def run_auto_pass(cfg: dict[str, Any], simulate_accuracy: float) -> int:
    problems = generate_session(cfg["hook_type"], cfg["difficulty"], cfg["count"], seed=42)
    total = len(problems)
    target_correct = max(0, min(total, round(total * max(0.0, min(1.0, simulate_accuracy)))))

    telemetry = TelemetryClient(cfg["ws_url"], SPOKE_ID, cfg["request_id"])
    telemetry.connect()
    telemetry.send_event("spoke_connected", {"title": cfg["title"], "mode": "auto_pass"})

    correct = 0
    streak = 0
    max_streak = 0
    for idx, _prob in enumerate(problems):
        is_ok = idx < target_correct
        if is_ok:
            correct += 1
            streak += 1
            max_streak = max(max_streak, streak)
        else:
            streak = 0
        telemetry.send_event(
            "progress",
            {
                "completed": idx + 1,
                "total": total,
                "accuracy": round(correct / (idx + 1), 3),
                "streak": streak,
            },
        )

    accuracy = correct / total if total else 1.0
    duration_seconds = max(12, total * 4)
    status = compute_status(accuracy, cfg["min_accuracy"])

    if cfg["is_live"]:
        out_path = write_receipt(
            inbox_dir=cfg["inbox_dir"],
            request_id=cfg["request_id"],
            spoke_id=SPOKE_ID,
            status=status,
            accuracy=accuracy,
            max_streak=max_streak,
            duration_seconds=duration_seconds,
        )
        telemetry.send_event("receipt_ready", {"status": status, "accuracy": accuracy})
        print(f"[math_forge] Receipt written: {out_path}")
    else:
        print("[math_forge] Practice mode: no receipt written.")

    telemetry.close()
    return 0


def run_cli(cfg: dict[str, Any]) -> int:
    problems = generate_session(cfg["hook_type"], cfg["difficulty"], cfg["count"])
    total = len(problems)
    mode_label = "LIVE CONTRACT" if cfg["is_live"] else "PRACTICE (no receipt)"

    print("=" * 56)
    print(f"  Arithmancy / Math Forge  |  {cfg['title']}")
    print(f"  Hook: {cfg['hook_type']}  |  Difficulty: {cfg['difficulty']}  |  {mode_label}")
    print("=" * 56)

    telemetry = TelemetryClient(cfg["ws_url"], SPOKE_ID, cfg["request_id"])
    telemetry.connect()
    telemetry.send_event("spoke_connected", {"title": cfg["title"], "mode": "cli"})

    start_ts = time.monotonic()
    correct = 0
    streak = 0
    max_streak = 0

    for idx, prob in enumerate(problems, start=1):
        print(f"\n[{idx}/{total}] {prob.prompt}  (type 'h' for hint)")
        while True:
            raw = input("  > ").strip()
            if raw.lower() == "h":
                print(f"  Hint: {prob.hint}")
                continue
            try:
                guess = int(raw)
                break
            except ValueError:
                print("  Please enter an integer (or 'h' for hint).")

        if guess == prob.answer:
            correct += 1
            streak += 1
            max_streak = max(max_streak, streak)
            print(f"  Correct! (Streak: {streak})")
        else:
            streak = 0
            print(f"  Not quite — answer was {prob.answer}. ({prob.hint})")

        telemetry.send_event(
            "progress",
            {
                "completed": idx,
                "total": total,
                "accuracy": round(correct / idx, 3),
                "streak": streak,
            },
        )

    duration_seconds = max(1, int(time.monotonic() - start_ts))
    accuracy = correct / total if total else 1.0
    status = compute_status(accuracy, cfg["min_accuracy"])

    print("\n" + "-" * 56)
    print(f"  Session Complete: {correct}/{total} ({accuracy * 100:.0f}%) | Max Streak: {max_streak} | {duration_seconds}s")
    if cfg["is_live"]:
        out_path = write_receipt(
            inbox_dir=cfg["inbox_dir"],
            request_id=cfg["request_id"],
            spoke_id=SPOKE_ID,
            status=status,
            accuracy=accuracy,
            max_streak=max_streak,
            duration_seconds=duration_seconds,
        )
        telemetry.send_event("receipt_ready", {"status": status, "accuracy": accuracy})
        print(f"  Receipt submitted to Hub: {out_path}")
    else:
        print("  Practice Mode: no receipt written to Hub.")
    print("-" * 56)
    telemetry.close()
    return 0


def run_gui(cfg: dict[str, Any]) -> int:
    import tkinter as tk

    problems: list[MathProblem] = generate_session(cfg["hook_type"], cfg["difficulty"], cfg["count"])
    total = len(problems)

    telemetry = TelemetryClient(cfg["ws_url"], SPOKE_ID, cfg["request_id"])
    telemetry.connect()
    telemetry.send_event("spoke_connected", {"title": cfg["title"], "mode": "gui"})

    BG = "#231b17"
    CARD = "#2f241e"
    INK = "#f4ead5"
    MUTED = "#b8a892"
    EMBER = "#e59a3c"
    SAGE = "#6ca978"
    CORAL = "#d96b6b"

    root = tk.Tk()
    root.title(f"Arithmancy Forge — {cfg['title']}")
    root.geometry("560x440")
    root.configure(bg=BG)
    root.resizable(False, False)

    state: dict[str, Any] = {
        "index": 0,
        "correct": 0,
        "streak": 0,
        "max_streak": 0,
        "start_ts": time.monotonic(),
        "is_live": cfg["is_live"],
        "finished": False,
        "awaiting_next": False,
    }

    # Header
    header = tk.Frame(root, bg=CARD, padx=16, pady=12)
    header.pack(fill="x", padx=16, pady=(14, 8))

    tk.Label(
        header,
        text=cfg["title"],
        font=("Georgia", 14, "bold"),
        bg=CARD,
        fg=INK,
        anchor="w",
    ).pack(side="left")

    mode_var = tk.StringVar(value="LIVE CONTRACT" if state["is_live"] else "PRACTICE MODE")
    mode_lbl = tk.Label(
        header,
        textvariable=mode_var,
        font=("Segoe UI", 9, "bold"),
        bg=EMBER if state["is_live"] else "#4d4037",
        fg="#1b1410" if state["is_live"] else INK,
        padx=8,
        pady=3,
    )
    mode_lbl.pack(side="right")

    def toggle_mode() -> None:
        if not cfg["practice_allowed"] or cfg["request_id"] == "free_practice" or state["finished"]:
            return
        state["is_live"] = not state["is_live"]
        mode_var.set("LIVE CONTRACT" if state["is_live"] else "PRACTICE MODE")
        mode_lbl.configure(
            bg=EMBER if state["is_live"] else "#4d4037",
            fg="#1b1410" if state["is_live"] else INK,
        )

    if cfg["practice_allowed"] and cfg["request_id"] != "free_practice":
        mode_lbl.bind("<Button-1>", lambda _e: toggle_mode())

    # Stats bar
    stats_frame = tk.Frame(root, bg=BG)
    stats_frame.pack(fill="x", padx=20, pady=4)
    progress_var = tk.StringVar(value=f"Problem 1 / {total}")
    accuracy_var = tk.StringVar(value="Accuracy: 100%")
    streak_var = tk.StringVar(value="Streak: 0")
    timer_var = tk.StringVar(value="00:00")

    for var in (progress_var, accuracy_var, streak_var, timer_var):
        tk.Label(stats_frame, textvariable=var, font=("Segoe UI", 10, "bold"), bg=BG, fg=MUTED).pack(
            side="left", expand=True
        )

    # Main Card
    card = tk.Frame(root, bg=CARD, padx=24, pady=24)
    card.pack(fill="both", expand=True, padx=16, pady=8)

    meta_lbl = tk.Label(
        card,
        text=f"{cfg['hook_type'].replace('_', ' ').title()}  •  Difficulty {cfg['difficulty']}/5",
        font=("Segoe UI", 9),
        bg=CARD,
        fg=MUTED,
    )
    meta_lbl.pack(pady=(0, 12))

    prompt_var = tk.StringVar(value=problems[0].prompt)
    prompt_lbl = tk.Label(card, textvariable=prompt_var, font=("Georgia", 26, "bold"), bg=CARD, fg=INK)
    prompt_lbl.pack(pady=(8, 16))

    entry_var = tk.StringVar()
    entry = tk.Entry(
        card,
        textvariable=entry_var,
        font=("Segoe UI", 18, "bold"),
        justify="center",
        width=12,
        bg="#1b1410",
        fg=INK,
        insertbackground=EMBER,
        relief="flat",
        bd=6,
    )
    entry.pack(pady=6)
    entry.focus_set()

    feedback_var = tk.StringVar(value="")
    feedback_lbl = tk.Label(card, textvariable=feedback_var, font=("Segoe UI", 10), bg=CARD, fg=MUTED)
    feedback_lbl.pack(pady=(10, 6))

    btn_row = tk.Frame(card, bg=CARD)
    btn_row.pack(pady=(8, 0))

    def show_hint() -> None:
        if state["finished"]:
            return
        prob = problems[state["index"]]
        feedback_lbl.configure(fg=EMBER)
        feedback_var.set(f"Hint: {prob.hint}")

    def finish_session() -> None:
        state["finished"] = True
        duration_seconds = max(1, int(time.monotonic() - state["start_ts"]))
        accuracy = state["correct"] / total if total else 1.0
        status = compute_status(accuracy, cfg["min_accuracy"])
        target_pct = int(cfg["min_accuracy"] * 100)

        prompt_var.set(f"Forge Complete: {state['correct']}/{total}")
        entry.pack_forget()
        hint_btn.pack_forget()
        submit_btn.configure(
            text="Return to Village (Submit Receipt)" if state["is_live"] else "Close Practice",
            command=lambda: submit_and_close(status, accuracy, duration_seconds),
        )
        feedback_lbl.configure(fg=SAGE if status == "success" else EMBER)
        feedback_var.set(
            f"Accuracy: {accuracy * 100:.0f}% (Target {target_pct}%)  •  "
            f"Max Streak: {state['max_streak']}  •  {duration_seconds}s"
        )

    def submit_and_close(status: str, accuracy: float, duration_seconds: int) -> None:
        if state["is_live"]:
            write_receipt(
                inbox_dir=cfg["inbox_dir"],
                request_id=cfg["request_id"],
                spoke_id=SPOKE_ID,
                status=status,
                accuracy=accuracy,
                max_streak=state["max_streak"],
                duration_seconds=duration_seconds,
            )
            telemetry.send_event("receipt_ready", {"status": status, "accuracy": accuracy})
        telemetry.close()
        root.destroy()

    def advance_problem() -> None:
        state["awaiting_next"] = False
        state["index"] += 1
        if state["index"] >= total:
            finish_session()
            return
        progress_var.set(f"Problem {state['index'] + 1} / {total}")
        prompt_var.set(problems[state["index"]].prompt)
        entry_var.set("")
        feedback_var.set("")
        entry.focus_set()

    def submit_answer(_event: Any = None) -> None:
        if state["finished"] or state["awaiting_next"]:
            return
        raw = entry_var.get().strip()
        try:
            guess = int(raw)
        except ValueError:
            feedback_lbl.configure(fg=CORAL)
            feedback_var.set("Enter a whole number.")
            return

        prob = problems[state["index"]]
        answered = state["index"] + 1
        if guess == prob.answer:
            state["correct"] += 1
            state["streak"] += 1
            state["max_streak"] = max(state["max_streak"], state["streak"])
            feedback_lbl.configure(fg=SAGE)
            feedback_var.set("Correct! +1 Streak")
        else:
            state["streak"] = 0
            feedback_lbl.configure(fg=CORAL)
            feedback_var.set(f"Answer: {prob.answer} — {prob.hint}")

        acc = state["correct"] / answered
        accuracy_var.set(f"Accuracy: {acc * 100:.0f}%")
        streak_var.set(f"Streak: {state['streak']}")
        telemetry.send_event(
            "progress",
            {"completed": answered, "total": total, "accuracy": round(acc, 3), "streak": state["streak"]},
        )

        state["awaiting_next"] = True
        root.after(650 if guess == prob.answer else 1200, advance_problem)

    submit_btn = tk.Button(
        btn_row,
        text="Forge Answer",
        command=submit_answer,
        font=("Segoe UI", 10, "bold"),
        bg=EMBER,
        fg="#1b1410",
        relief="flat",
        padx=14,
        pady=6,
    )
    submit_btn.pack(side="left", padx=6)

    hint_btn = tk.Button(
        btn_row,
        text="Hint",
        command=show_hint,
        font=("Segoe UI", 10),
        bg="#4d4037",
        fg=INK,
        relief="flat",
        padx=12,
        pady=6,
    )
    hint_btn.pack(side="left", padx=6)

    entry.bind("<Return>", submit_answer)

    def tick_timer() -> None:
        if not state["finished"]:
            elapsed = int(time.monotonic() - state["start_ts"])
            timer_var.set(f"{elapsed // 60:02d}:{elapsed % 60:02d}")
            root.after(500, tick_timer)

    root.after(500, tick_timer)
    root.mainloop()
    telemetry.close()
    return 0


def main(argv: list[str] | None = None) -> int:
    args = parse_spoke_args(argv)
    cfg = build_session_config(args)

    if args.auto_pass:
        return run_auto_pass(cfg, args.simulate_accuracy)
    if args.cli:
        return run_cli(cfg)
    try:
        return run_gui(cfg)
    except Exception as exc:
        print(f"[math_forge] GUI unavailable ({exc}); falling back to CLI.")
        return run_cli(cfg)


if __name__ == "__main__":
    raise SystemExit(main())
