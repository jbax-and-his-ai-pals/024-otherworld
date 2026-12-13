# Cozy OS: Otherworld

A cozy village & farm life-sim overworld (**The Hub**, Godot 4.7) that acts as a persistent world wrapper for modular external learning mini-games and skill trackers (**The Spokes**).

## Quick Start

### 1. Launch the Village Hub
Run:
```powershell
.\launch_hub.ps1
```
Or open `hub/` in Godot 4.7.2 and press **F5**.

### 2. Controls in the Hub
- **Move**: `WASD` / Arrow Keys (`Shift` to sprint)
- **Interact**: `E` or `Space` (talk to NPCs, tend the 12 farm plots, use Notice Board, Restoration Shrine, Arithmancy Anvil, or Cottage Rest Bell)
- **Notice Board (Quests)**: `Q`
- **Optional Learning Modules**: `M` (enable/pause any Spoke at any time; built-in cozy chores always remain playable)
- **District Restoration**: `R` (spend Town Aether; restoring any **2** districts unlocks the next Story Tier)
- **Debug Mock Receipt**: `Alt+F9` (simulates a valid Spoke completion receipt and ingests it immediately)

### 3. Run Spokes Standalone
- **Arithmancy / Math Forge (GUI)**:
  ```powershell
  python spokes/math_forge/main.py
  ```
- **Arithmancy / Math Forge (Terminal CLI)**:
  ```powershell
  python spokes/math_forge/main.py --cli
  ```
- **Reference CLI Spoke**:
  ```powershell
  python spokes/reference_cli/main.py
  ```

## Running Tests
- **Python Spokes & IPC Tests**:
  ```powershell
  python -m unittest discover -s tests -v
  ```
- **Godot Hub Unit Tests**:
  ```powershell
  & "C:\Users\baxte\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --path hub res://scenes/test_runner.tscn
  ```
