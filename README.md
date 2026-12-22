# Sudoku

A 1930s monochrome cartoon-style Sudoku game built with Godot 4.7.2, featuring an AI-first architecture, built-in CI/CD pipelines, strict documentation standards, and automated agent orchestration.

## Getting Started
1. Clone the repository.
2. Ensure you have Godot 4.7.2 installed and add the directory containing the executable to your system's `PATH` environment variable. Make sure the executable is named `godot` (or `godot.exe` / `godot.bat` on Windows) so the command line can find it.
3. Run the project locally (`godot --path game`) or execute the automated test suites.

## AI Agent Architecture (`AGENTS.md` & `.agents/`)
This repository is structured for autonomous and pair-programming AI agents:
- **[`AGENTS.md`](AGENTS.md) & [`game/AGENTS.md`](game/AGENTS.md):** Hierarchical instruction manuals automatically loaded by AI coding agents (such as Google Antigravity, Claude Code, Cursor, and Codex), defining environment constraints, GDScript static typing rules, testing requirements, and workflow guardrails.
- **Agent Rules ([`.agents/rules/`](.agents/rules/)):** Always-on security and secret management policies ([`security_secrets.md`](.agents/rules/security_secrets.md)).
- **Agent Skills ([`.agents/skills/`](.agents/skills/)):**
  - **[`issue-orchestration`](.agents/skills/issue-orchestration/SKILL.md):** Multi-agent pipeline orchestrating `issue_creator`, `issue_resolver`, and `pr_reviewer` subagents across isolated Git worktrees.
  - **[`release-management`](.agents/skills/release-management/SKILL.md):** Automated version bumping, draft release creation, CI monitoring, and release publication.
  - **[`mcp-visual-qa`](.agents/skills/mcp-visual-qa/SKILL.md):** Runbook for interactive visual inspection and UI verification via the MCP TCP bridge.

## OpenGameStack Integration
This project is configured as an **OpenGameStack (OGS)** project. It includes `ogs_stack.json` and `ogs_config.json` files which define the exact environment (like Godot 4.7.2) required to run and build this game.

To get started with OGS:
1. Download the [OGS Launcher](https://github.com/OpenGameStack-Launcher/ogs-launcher).
2. Open the OGS Launcher and click **Add Project** to register this repository.
3. The launcher will read `ogs_stack.json` and automatically download the correct Godot version and any other required tools for your team.

## AI Agent Integration (MCP)
This project integrates the Model Context Protocol (MCP) to allow AI assistants (like Antigravity, Claude Desktop, or Cursor) to directly interact with the running game.

The `McpInteractionServer` is pre-registered as an AutoLoad (`res://autoloads/mcp_interaction_server.gd`). When you run your game in debug mode (`godot --path game`), it exposes a local TCP bridge on `127.0.0.1:9090` (automatically disabled in non-debug release exports and Web builds).

### Option A: Zero-Dependency Python Client (Recommended for Agents)
A lightweight CLI script [`mcp_client.py`](mcp_client.py) is included in the project root. While the game is running, execute:
```powershell
python mcp_client.py ping                        # Verifies McpInteractionServer is reachable
python mcp_client.py screenshot                  # Saves high-res visual snapshot to screenshot.png
python mcp_client.py click 360 640               # Sends click input at coordinates (x, y)
python mcp_client.py key_press ENTER             # Sends key or action press
python mcp_client.py get_scene_tree              # Returns full SceneTree hierarchy as JSON
python mcp_client.py get_ui_elements             # Lists visible UI controls with rects and text
python mcp_client.py get_node_info /root/Node    # Inspects properties, signals, and methods of a node
python mcp_client.py get_property /root/Node name
python mcp_client.py set_property /root/Node visible true
python mcp_client.py get_performance             # Returns FPS, frame times, and orphan node counts
python mcp_client.py eval "return 2 + 2"         # Evaluates runtime GDScript expression
python mcp_client.py raw --file payload.json     # Sends custom MCP JSON payload
```

### Option B: Full Node.js MCP Server Bridge
For assistant integration in Claude Desktop or IDEs:
1. Clone or download the [godot-mcp](https://github.com/tugcantopaloglu/godot-mcp) repository locally.
2. In the `godot-mcp` directory, run `npm install` and `npm run build`.
3. Configure your AI agent configuration (e.g. `claude_desktop_config.json`):
   ```json
   "mcpServers": {
     "godot": {
       "command": "node",
       "args": ["/path/to/godot-mcp/build/index.js", "/path/to/your/game"]
     }
   }
   ```
4. Run your game! Your AI agent can now use the `screenshot` tool to visually inspect the game (which automatically saves a high-res snapshot to `res://agent_screenshot.png`), interact with UI elements, and execute runtime GDScript.

## Git LFS Requirement
This template is configured to use [Git Large File Storage (LFS)](https://git-lfs.com/) for all binary assets (images, audio, video, 3D models, fonts, etc.). It is assumed that repositories instantiated from this template will have Git LFS installed and enabled locally.

To ensure your assets are tracked correctly:
1. Ensure Git LFS is installed on your machine (`git lfs install`).
2. The provided `.gitattributes` file will automatically handle LFS tracking for standard game asset extensions.

## Automated Builds & CI/CD Pipeline
This project is configured with GitHub Actions to automatically test, export, and deploy the game:
- **Continuous Integration (`ci.yml`):** Automatically runs on every Pull Request and push to `main`. Executes Python unit tests, runs a headless Godot asset import pass, and runs the GDScript unit test suite (`res://tests/test_runner.gd`).
- **Android Builds & Google Play Store Deployment (`android_release.yml`):** Pushing a new version tag (e.g., `v1.0.0`) automatically exports, cryptographically signs, and attaches the release Android App Bundle (`Sudoku.aab`), native debug symbols (`*-native-debug-symbols.zip`), and ProGuard mapping file (`mapping.txt`) to GitHub Releases. The signed bundle and symbol artifacts are then automatically deployed directly to the Google Play Store's **Production** track (`games.audrain.sudoku`) via the Google Play Developer API.
- **Web Builds (`web_release.yml`):** Pushing a new version tag automatically exports the HTML5 build and deploys it directly to our itch.io page via butler.
You can find exported Android artifacts under GitHub Releases/Actions, install the game on Android via the Google Play Store, and play the Web build on our itch.io page.

## Core Architecture
- **StatsManager (`game/autoloads/stats_manager.gd`):** Global autoload managing player statistics (games started, games won, best times, and average times) across Very Easy, Easy, Medium, Hard, and Very Hard difficulties, persisted locally in `user://stats.json`.
- **TimeManager (`game/autoloads/time_manager.gd`):** Global autoload managing the gameplay timer, application focus lifecycle, and screen wake lock (`DisplayServer.screen_set_keep_on`). Respects device battery life by automatically pausing elapsed time and releasing the screen wake lock whenever the game is paused, backgrounded, or out of focus.
- **Sudoku Engine (`game/scripts/sudoku_board.gd` & `game/scripts/sudoku_cell.gd`):** Core validation engine managing grid state, clue initialization, candidate notes, and conflict detection (no-strike policy). Supports an Auto Candidate mode that dynamically calculates valid candidates while strictly preserving manual user deletions.
- **Theme & Palette System (`game/scripts/theme_constants.gd` & `game/resources/theme_1930s.tres`):** Centralized 1930s monochrome cartoon aesthetic featuring Dark Gray (`#121212`) Material Design background to prevent OLED smearing, crisp white outlines and rounded borders, and flat highlighting colors for selection, peer highlights, number matches, conflict errors, and exhausted numpad digits. Configures dedicated typography variations for clues, player inputs, and candidate notes.
- **Undo System (`game/scripts/undo_manager.gd`):** Global autoload (`ActionManager`) and board-injectable command stack managing an unlimited undo history for both final answer values and candidate notes. Accurately restores peer candidates auto-cleared upon answer placement, and triggers real-time board recalculation (conflicts, exhaustion, and win state) upon undo.
- **SaveManager (`game/autoloads/save_manager.gd`):** Global autoload managing multi-difficulty save state persistence across Very Easy, Easy, Medium, Hard, and Very Hard slots (`user://saves/save_<difficulty>.json`). Automatically flushes complete game state (puzzle string, cell values, candidate notes, user deleted candidates, undo history stack, and elapsed seconds) upon state transitions (board updates, undo actions, window/app focus loss), with robust fallback and recovery from corrupted save files.
- **Board & Cell UI Components (`game/scenes/board.tscn`, `game/scenes/cell.tscn`, `game/scripts/board_ui.gd`, `game/scripts/cell_ui.gd`):** Interactive visual components implementing the 9x9 Sudoku grid and fixed 3x3 positional candidate micro-grids (numpad layout 1-9 using empty text rather than visibility toggles to prevent reflow) within an `AspectRatioContainer` for dynamic portrait scaling. Sized to an enlarged ~707px board footprint with 75x75px cells (~6.5px screen edge margins) to maximize playable real estate and accessibility on mobile displays. Features crisp 1930s monochrome grid separation (4px white outer border, 6px white 3x3 block dividers, and 2px white inner cell dividers over dark cells) with clear visual differentiation between starting clues (bold, 75pt, pure white) and player inputs (67pt, dim gray `#a0a0a0`). Seamlessly binds to the core `SudokuBoard` model, handling cell selection toggling, peer highlighting, number matching, matching candidate note font enlargement (scaling from 19pt to 27pt bold in 24x24px slots), dynamic high-contrast text color inversion for highlighted cells, and real-time conflict error states.
- **Puzzle Selector (`game/scripts/puzzle_selector.gd`):** Centralized puzzle selection utility that caches `game/data/puzzles.json` in memory on first access, prevents consecutive base puzzle index repeats per difficulty (including across Victory "Play Again"), and applies runtime dihedral symmetries (optional mirror flip plus `0`, `90`, `180`, or `270`-degree clockwise rotation) and bijective `1-9` digit permutations, expanding 50 base boards per tier into 145,152,000 unique valid board configurations per difficulty tier.
- **Main Menu Screen (`game/scenes/main.tscn`, `game/scenes/main_menu.tscn`, `game/scripts/main_menu.gd`):** Application entry point embodying the 1930s rubber-hose aesthetic with a custom monochrome mascot character (`game/assets/icons/mascot_icon.jpg`). Features difficulty selection (Very Easy, Easy, Medium, Hard, Very Hard) that dynamically detects saved games via `SaveManager` to present "Resume" options with seamless timer continuation, a crisp 1930s monochrome horizontal separator line distinguishing gameplay actions from meta navigation, manages statistics navigation, opens a full-screen Credits and Studio Attributions modal (featuring a themed 'Got It!' dismissal button with a crisp 2px white outline for clear mobile affordance), and starts new runtime-transformed puzzles via `PuzzleSelector` seeded from `game/data/puzzles.json` with cleanly reset timer states.
- **Statistics Screen (`game/scenes/statistics_screen.tscn`, `game/scripts/statistics_screen.gd`):** Dedicated UI screen styled in 1930s monochrome presentation displaying player performance metrics (games started, games won, best times, and average times) across all five difficulty tiers (Very Easy, Easy, Medium, Hard, and Very Hard) on a single responsive page without scrollbars, featuring left-aligned metric values for clear column separation, dynamic layout scaling, and smooth back navigation to the main menu.
- **Input Controls & Numpad (`game/scenes/input_controls.tscn` & `game/scripts/input_controls.gd`):** Standalone 1930s-styled control panel wrapped in a `MarginContainer` (16px margins), featuring a cohesive segmented toggle control for Normal/Candidate modes (dynamic color inversion and merged borders), dedicated vertical separation, dynamically synchronized Undo button (disabled on empty history, enabled upon moves), 1-9 & Erase (X) numpad with balanced portrait button heights matching utility controls (80px), scaled 45px digit font size, and cheat-proof digit exhaustion dimming (`ThemeConstants.COLOR_NUMPAD_EXHAUSTED`), flat borderless Auto Candidate checkbox styling (`StyleBoxEmpty`) featuring prominent 2x scaled monochrome toggle switch icons (56x28), and full bi-directional (Cell-First and Number-First) input routing with enhanced visual matching and bolded candidate highlighting.
- **Gameplay Screen & Pause Overlay (`game/scenes/gameplay_screen.tscn`, `game/scripts/gameplay_screen.gd`, `game/scenes/pause_overlay.tscn`, `game/scripts/pause_overlay.gd`):** Top-level gameplay view organizing the responsive navigation header (< button with auto-saving, Difficulty label, active Timer, themed Pause button with 2px white outline, and Triple-dot Menu for Reset Puzzle & New Game), 9x9 Board, and Input Controls. Features a full-screen 1930s themed opaque pause overlay with mascot artwork to obscure the board, pause the timer, release the screen wake lock, and present a themed Resume button.
- **Victory Screen Overlay (`game/scenes/victory_overlay.tscn` & `game/scripts/victory_overlay.gd`):** Post-game celebration overlay featuring a full-screen responsive scaled layout styled with 1930s monochrome aesthetics (`res://resources/theme_1930s.tres`). Displays the scaled mascot artwork (`game/assets/icons/mascot_icon.jpg`), celebratory banner, and formatted completion time (`MM:SS`). Automatically stops the timer, records victory metrics in `StatsManager`, purges completed save files via `SaveManager`, and provides actions for "Play Again", "Main Menu", "Statistics", and "Admire Puzzle" (with an enlarged, horizontally centered "Victory Window" button below the game board covering the inactive input controls).
- **Platform & Rendering Configuration (`game/project.godot`):** Configured to use Godot's OpenGL Compatibility renderer (`gl_compatibility`) across desktop and mobile, along with forced V-Sync (`window/vsync/vsync_mode=1`). This resolves known Adreno 750 GPU driver conflicts and horizontal screen tearing on devices like the Samsung Galaxy S24 Ultra, while ensuring broad rendering stability across Android, Web (HTML5), and Desktop.

## Controls & Accessibility
The game supports intuitive touch/mouse controls as well as full keyboard navigation for desktop testing and accessibility:
- **Bi-directional Workflows:**
  - **Cell-First Mode:** Tap an empty cell on the grid, then tap a numpad digit `1`-`9` or 'X' (Erase).
  - **Number-First Mode:** Tap a numpad digit to activate it (`Color(0.8, 1.0, 0.8)`), then tap multiple grid cells to rapidly place that digit. Tap the digit again to exit number-first mode.
- **Session & Post-Game Controls:**
  - `<`: Flushes the active game state to disk and returns to the Main Menu.
  - `Pause`: Halts the timer, conceals the grid behind a 1930s themed mascot overlay, and releases the screen wake lock.
  - `Undo` (represented strictly by a '↺' counter-clockwise arrow icon instead of the text "Undo"): Reverts the last move made on the board.
  - `Redo` (represented strictly by a '↻' clockwise arrow icon instead of the text "Redo"): Re-applies the last undone move on the board.
  - `Reset Puzzle`: Restores initial clues, clears player answers and notes, and resets the timer to 00:00.
  - `New Game` / `Play Again`: Fetches a fresh distinct puzzle from `puzzles.json` of the current difficulty tier and restarts the session.
  - `Admire Puzzle`: Temporarily conceals the victory dialog card so the player can view their finished board, with an enlarged "Victory Window" button horizontally centered below the board covering inactive input controls to bring it back.
  - **Background Tap:** Tapping outside the 9x9 board or controls deselects the current cell.
- **Keyboard Shortcuts:**
  - `1` - `9` / Keypad `1` - `9`: Input digit.
  - `X`, `0`, `Keypad 0`, `Backspace`, `Delete`: Erase digit or candidate notes in selected cell.
  - `C`: Switch to Candidate note mode.
  - `N`: Switch to Normal answer mode.
  - `U` / `Ctrl + Z`: Trigger Undo.
  - `R` / `Ctrl + Y` / `Ctrl + Shift + Z`: Trigger Redo.
### Puzzle Generator (`tools/generate_puzzles.py`)
An offline Python utility to generate 9x9 Sudoku puzzles with guaranteed unique solutions, per-tier deduplication, and 180-degree rotational symmetry for `very_easy`, `easy`, and `medium` (`target_clues >= 30`):
```powershell
python tools/generate_puzzles.py --count 50 --out game/data/puzzles.json
```
- `--count <N>`: Count of unique puzzles to generate per difficulty level (default: 50).
- `--out <path>`: Destination path for the exported JSON dataset (default: `game/data/puzzles.json`).

### Board Scene Generator (`tools/generate_board.py`)
An offline Python utility to procedurally generate the complete 81-cell Godot scene file (`game/scenes/board.tscn`) with consistent `MarginContainer` and `GridContainer` separation properties:
```powershell
python tools/generate_board.py
```

## License
This project uses a split license:
- **Source Code:** Licensed under the [GNU General Public License v3.0 (GPLv3)](LICENSE).
- **Game Assets:** Unless otherwise specified, art, audio, and models in `game/assets/` are licensed under [Creative Commons Attribution-ShareAlike 4.0 (CC BY-SA 4.0)](LICENSE-ASSETS).

### Third-Party Credits & Font Attribution
- **Noto Sans Symbols (`game/assets/fonts/NotoSansSymbols-Regular.ttf`):** Developed by the Google Noto Fonts Project and licensed under the [SIL Open Font License, Version 1.1](http://scripts.sil.org/OFL). Bundled to provide base cross-platform symbol support.
- **DejaVu Sans (`game/assets/fonts/DejaVuSans.ttf`):** Developed by the DejaVu Fonts Project and released under the [DejaVu Fonts License / Bitstream Vera License](https://dejavu-fonts.github.io/License.html). Bundled to provide verified Unicode symbol coverage for circular arrow glyphs (Undo `↺` U+21BA, Redo `↻` U+21BB) and playback symbols (Resume `▶` U+25B6) across web (HTML5/Wasm) and desktop exports.


## Documentation Note
Note that any user-facing screenshots of the board should be updated to reflect the enlarged board footprint (~707px width with 75x75px cells) and scaled clue/input numbers (75pt and 67pt).

## Brand Identity
The brand identity of the game heavily relies on the 1930s rubber-hose monochrome mascot (`mascot_icon.png`). This character serves as the primary application icon on the Android launcher, the boot splash screen, the paused state overlay, and the main menu. All future UI and promotional materials should align with this aesthetic.
