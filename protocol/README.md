# Cozy OS: Hub & Spoke Protocol (v1.0)

Cozy OS separates a persistent cozy life-sim overworld (**The Hub**) from modular external mini-games and real-world skill trackers (**The Spokes**).

## 1. Data Directory Layout

Both the Hub (Godot 4.7) and Spokes (Python / CLI / external engines) resolve the Cozy OS data directory identically:

1. `COZY_OS_HOME` environment variable (if set and non-empty).
2. On **Windows**: `%LOCALAPPDATA%\cozy_os` (fallback `%USERPROFILE%\.local\share\cozy_os`).
3. On **POSIX (Linux / macOS)**: `$XDG_DATA_HOME/cozy_os` (fallback `$HOME/.local/share/cozy_os`).

Directory structure:
```text
<cozy_os_home>/
├── hub_state.json       # Master save: day, story_tier, town_aether, skills (0-16), districts, inventory, farm_plots, flags
├── manifest.json        # Registry of installed spokes, launch commands, and hook types
├── outbox/              # Hub writes quest dispatch payloads (req_<id>.json)
├── inbox/               # Spokes write completion receipts (res_<id>.json)
└── archive/             # Processed request/response pairs moved here after ingestion
```

All JSON writes MUST be atomic: write to `<target>.tmp` and rename/replace `<target>`.

## 2. CLI Invocation Contract

When the Hub launches an external Spoke via `OS.create_process()`, it passes:
```text
<launch_cmd...> --quest-file <path/to/outbox/req_<id>.json> --inbox-dir <path/to/inbox> --ws-url ws://127.0.0.1:9420
```

- `--quest-file`: Path to the `QuestRequirement` JSON payload.
- `--inbox-dir`: Optional explicit inbox directory override (otherwise inferred from `quest_file.parent.parent / "inbox"` or `<cozy_os_home>/inbox`).
- `--ws-url`: Optional local WebSocket telemetry endpoint. Spokes MUST function normally if the WebSocket is offline.

## 3. WebSocket Telemetry (`ws://127.0.0.1:9420`)

Optional live telemetry messages sent as UTF-8 JSON text frames from Spoke to Hub:
```json
{
  "protocol_version": "1.0",
  "spoke_id": "math_forge",
  "request_id": "req_001",
  "event": "progress",
  "payload": {
    "completed": 4,
    "total": 8,
    "accuracy": 0.90,
    "streak": 4
  }
}
```
Standard `event` values: `spoke_connected`, `progress`, `receipt_ready`.

## 4. Hub Progression Normalization

All Spoke receipts map into three shared Hub currencies:
1. **Accuracy / Mastery -> Diegetic Skill Rank (0–16)**:
   - XP gained = `round(base_skill_xp * clamp(accuracy, 0.25, 1.25))`
   - Rank 0 (`Uninitiated`) through Rank 16 (`Legendary`) alters NPC dialogue titles and unlocks higher-tier contracts.
2. **Session Effort / Duration -> Town Aether**:
   - Aether gained = `base_town_aether + clamp(int(duration_seconds / 15), 0, 30)`
   - Used to restore districts, upgrade shops/plazas, and advance Story Tiers.
3. **Streaks / Bonus Thresholds -> Rare Drops**:
   - `max_streak >= 5` or `accuracy >= 0.90` grants rare seeds (`starbloom_seed`, `sunberry_seed`, `moonmoss_seed`) or cosmetic blueprints (`brass_windchime_blueprint`, `prism_lantern_blueprint`).

## 5. District Gating Rules

- There are 4 village districts, each upgradable from Tier `0` (Overgrown) to Tier `3` (Radiant).
- **Story Tier 1**: Starting tier.
- **Story Tier 2**: Any **2** districts at Tier `>= 1`.
- **Story Tier 3**: Any **2** districts at Tier `>= 2`.
- **Story Tier 4**: Any **2** districts at Tier `>= 3`.
