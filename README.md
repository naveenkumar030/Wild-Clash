# Wild Clash

Wild Clash is a portrait (`440×736`) five-lane animal tug-of-war game built with **Godot 4.3** (`GL Compatibility`) and **GDScript**.

## Features

- **Five-lane tactical clash**: Deploy animals into 5 lanes to overwhelm the rival base (20 HP in quick matches, scaling in campaign) before Stampede ramps up at 90s.
- **8 animals with 3-stage evolutions**:
  - Predators: Lion, Tiger, Crocodile
  - Prey: Sheep, Deer
  - Heavy: Elephant, Rhino
  - Air: Eagle
- **Dynamic Situations**: Flash Flood, Dust Storm, Tall Grass, Grazing Patch, Muddy Bog, Wild Prey Migration, and Drought Heatwave.
- **Mutations & Food-Chain Absorption**: Ultra-rare wild spawns (`Thorny`, `Frenzied`), situation-forged breakthroughs (`Amphibious`, `Thick Hide`, `Camo Coat`), and prey absorption buffs (`+SWIFT`, `+WOOL`).
- **Modes**:
  - **100-Level Campaign** across 5 biomes (Sunlit Meadow, Monsoon Valley, Golden Savanna, Obsidian Canyon, Celestial Summit) with chapter bosses every 10 levels, mini-bosses every 5 levels, 7 armor tiers, Credit Boxes (Normal, Epic, Legendary), and 12 collectible gear items.
  - **Quick Match vs AI** in `Standard`, `Classic`, or `Chaos` mode with `Chill`, `Smart`, or `Apex` AI difficulty.
  - **Local 2-Player (`2P`)** shared-screen duel.
- **Field Guide & Discovery Log**: Built-in reference for animals, situations, evolutions, and mutations, tracking every discovered evo and mutation.
- **Hybrid Audio**: Mixkit MP3 clips combined with real-time procedural combat SFX via `AudioStreamGenerator`.

## Controls

### Touch & Mouse
- **Deploy**: Click a lane (mouse) or press, drag across lanes to aim, and release (touch; dragging off the arena cancels).
- **Swap cards**: Click or tap the bottom card-swap area (Player 2 uses the top area in `2P` mode).
- **Campaign map**: Drag or scroll vertically to pan, tap an unlocked node to select it, or use the right-edge chapter pills (`1`, `21`, `41`, `61`, `81`).
- **Main menu**: Tap the Lion vs Rhino diorama to trigger a clash animation.

### Keyboard
| Key | Action |
| --- | --- |
| `1`–`5` | Deploy Player 1 unit in lanes 1–5 |
| `6`–`0` | Deploy Player 2 unit in lanes 1–5 (`2P` mode) |
| `Space` or `E` | Swap Player 1 cards |
| `Shift` or `Q` | Swap Player 2 cards (`2P` mode) |
| `M` | Toggle mute |
| `P` | Toggle Field Guide (pauses active match) |
| `Esc` | Close Field Guide |

## How to Run

1. Install **Godot 4.3+** (project targets `4.3`, `GL Compatibility` renderer).
2. Open the project folder (`project.godot`) in the Godot editor and press **F5** (or run from a terminal):
   ```sh
   godot --path .
   ```
3. To run a headless startup check:
   ```sh
   godot --headless --path . --quit
   ```

### Saved Data (`user://`)
- `wild_clash_campaign_v1.json` (and `.bak` backup) — campaign progress, coins, stars, armor tiers, boxes, and gear.
- `wild_clash_discovery_v1.json` (and `.bak` backup) — discovered evolutions and mutations.
- `wild_clash_settings.cfg` — mute toggle, quick-match mode, and AI difficulty (`ConfigFile`).

Campaign and discovery saves are written atomically via a `.tmp` file and keep a `.bak` backup that loads automatically if the main file is corrupt or unreadable.

## Folder Layout

```text
.
├── project.godot            # Godot project configuration (440x736, GL Compatibility, Sfx autoload)
├── arena_bg.png             # Battlefield background art
├── campaign_map_bg.png      # Campaign map background art
├── menu_bg.png              # Main menu background art
├── logo_menu.png            # Menu logo artwork
├── logo_menu_nobg.png       # Transparent menu logo artwork
├── icon.png                 # Project icon
├── scenes/
│   └── main.tscn            # Entry scene hosting main.gd
├── scripts/
│   ├── main.gd              # Root controller: screens, top bar, settings, keyboard shortcuts
│   ├── battlefield.gd       # Core match simulation, AI, physics, input, and arena rendering
│   ├── game_data.gd         # Constants, animals, modes, situations, guide data, safe JSON helpers
│   ├── campaign_data.gd     # 100-level generator, armor tiers, items, crates, campaign save data
│   ├── discovery.gd         # Evolution & mutation discovery log persistence
│   ├── sfx.gd               # Autoload audio manager (MP3 pool + procedural synthesis)
│   ├── menu_view.gd         # Main menu UI and live Lion vs Rhino diorama
│   ├── campaign_map.gd      # Scrollable biome-themed campaign level map
│   ├── armory_view.gd       # Armor upgrade and gear equip screen
│   ├── crate_view.gd        # Credit Box shop, opening animations, and inventory screen
│   ├── end_view.gd          # Post-match summary and rewards screen
│   ├── animal_renderer.gd   # In-arena sprite/animation and armor drawing
│   ├── animal_portrait.gd   # Portrait & situation icon widget for UI cards
│   ├── glossy_button.gd     # Styled arcade button control
│   ├── icon_button.gd       # Top-bar/menu icon button (sound/mute/guide/menu)
│   └── draw_util.gd         # Shared 2D drawing and StyleBox helpers
├── audio/                   # MP3 clips for deploys, animal calls, crates, and jingles
├── sprites/                 # Animal sprites and 4-frame walk cycle frames
└── legacy/
    ├── .gdignore            # Keeps Godot from importing/exporting legacy files
    └── wild_clash.html      # Original single-file HTML prototype
```
