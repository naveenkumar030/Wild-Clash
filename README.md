# Wild Clash

Wild Clash is a Godot **4.3+** (`GL Compatibility`) **2D animal battle royale & tug-of-war game** built in GDScript for **PC and Android**, powered by an authoritative `ENetMultiplayerPeer` server (Solo vs bots, Listen Host, Online Client, and Headless Dedicated Server).

## Modes

1. **50-Player Top-Down Animal Battle Royale** (flagship mode) — **Solo (1)**, **Duo (2)**, and **Squad (4)** across **5 biomes** (`4000×4000` maps).
2. **Classic 5-Lane Grassland Tug-of-War** (preserved) — 100-level Campaign, Quick Match, Local `2P`, Armory, Credit Vault, and Field Guide.

## Battle Royale Features

- **50-Player Online Multiplayer (`ENetMultiplayerPeer`)**: Authoritative simulation running in Solo, Listen Host, Client, or Headless Dedicated Server (`--server`). Uses spatial interest culling, bit-packed actor metadata (`armor | skin | team`), flat stride-21 `PackedInt32Array` actor streams, one-time delta name sync, and version/movement-gated pickup & interactable sync (`15 Hz`).
- **Solo, Duo & Squad Queues**: Grouped team spawns, friendly-fire immunity (attacks, AoE, charges, explosions), bot teammate regrouping, team-shared placement & victory checks (`alive_teams <= 1`), teammate HP bars & minimap dots, and **Squad Rally Pings (`F` / `PING` button)**.
- **8 Playable Animals with Unique Abilities, Stamina & 3-Stage Evolution** (`resources/animals/*.tres`):
  - **Lion** — *King's Roar* | *Pride Might*
  - **Tiger** — *Shadow Pounce* | *Ambush Fang*
  - **Croc** — *Death Roll* | *River King*
  - **Sheep** — *Wool Guard* | *Lucky Graze*
  - **Deer** — *Fleet Gale* | *Wild Stride*
  - **Elephant** — *Quake Stomp* | *Titan Hide*
  - **Rhino** — *Horn Stampede* | *Iron Plating*
  - **Eagle** — *Sky Dive* | *Hawk Sight*
- **5 Large Procedural Biomes (`4000×4000`, `resources/maps/*.tres`)**: **Forest**, **Desert**, **Snow Mountains**, **Tropical Jungle**, and **Volcanic Island** — featuring curved rivers & safe bridges, lakes/lava basins, terrain effects (`mud`, `quicksand`, `ice`, `ash`), named loot POIs, hidden secret caves, breakable supply crates, launch geysers, campfires, explosive barrels, berry bushes, dynamic weather, and shrinking safe zones.
- **Loot & Inventory**: 6 pickup types (`Heal`, `Shield`, `XP`, `Fury`, `Haste`, `Energy`), breakable crate loot bursts, and 12 equippable gear items (`InventoryView`) with Rank 2–5 scaling and live in-match kit readout.
- **Player Progression (`PlayerProfile`)**: Persistent XP & Levels, competitive Rating (`RP`) & Rank Tiers (`Bronze` → `Apex`), lifetime stats, and last-10 match history saved atomically (`.tmp`/`.bak`).
- **Skins, Trails & Titles (`SkinRegistry` / `CustomizationView`)**: 6 distinct visual skins (`Classic Wild`, `Emerald Spirit`, `Frost Fang`, `Obsidian Ember`, `Golden Sovereign`, `Cosmic Apex`) with live sprite tinting, aura halos, and sparkles synced online; 5 movement trail colors; and 6 unlockable player titles.
- **Daily Missions & Achievements (`MissionsView`)**: 3 date-seeded daily quests per day and 12 lifetime achievements with progress bars and claimable Coins, XP, and Credit Boxes.
- **Leaderboards (`LeaderboardView` / `ServerLeaderboard`)**: Persistent online server leaderboard synced over ENet RPCs (`LIVE SERVER`), plus local seasonal rankings and Match History (`RP`, `Wins`, `KOs`, `History`).
- **Performance Optimized for Low-End Android & PC**: Pooled `SpatialGrid`, five `128×128` O(1) terrain/bush/hidden/obstacle masks (`80 KB` total), lazy-loaded backgrounds, delta-gated HUD pad redraws, cached `DrawUtil` `StyleBoxFlat`s, and a live `GFX: HI / LOW` toggle.

## Controls

### Battle Royale
| Platform | Action |
| --- | --- |
| **PC** | `WASD` / Arrows move • Mouse aim • `LMB` Attack • `Q` / `E` Ability • `Space` Dash • `I` / `Tab` Inventory • `F` Squad Rally Ping • `Esc` Settings |
| **Android / Touch** | Left-half drag = floating joystick • Right pads = Attack / Ability / Dash • `PING` button (Duo/Squad) • Android Back navigates cleanly |

### 5-Lane Tug-of-War
- **Mouse / Touch**: Click lane (mouse) or press, drag across lanes, and release (touch). Tap bottom swap zone to swap cards (top zone for P2 in `2P`).
- **Keyboard**: `1`–`5` deploy P1 (`6`–`0` P2 in `2P`), `Space`/`E` swap P1 (`Shift`/`Q` P2), `M` mute, `P` Field Guide, `Esc` close Field Guide.

## Running & Exporting

### Run Locally
1. Install **Godot 4.3+** (`GL Compatibility` renderer).
2. Open `project.godot` in Godot and press **F5**, or run from terminal:
   ```sh
   godot --path .
   ```

### Run a Dedicated 2-Player Private Room Duel Server
```sh
godot --headless --path . res://scenes/dedicated_server.tscn -- --port=7780
```
Supports up to **32 concurrent private 1v1 rooms** (64 players) using 6-character room codes, authoritative duel simulations (zero bots, tight `560 px` biome arena), live RTT ping, rematch voting, and a **12-second disconnect reconnect grace window** before forfeit.
From the main menu, tap **`1v1 DUEL`**, enter the server IP & port (`7780`), then **`CREATE PRIVATE ROOM`** or enter your friend's 6-character room code and tap **`JOIN ROOM`**.

### Run a Dedicated Headless 50-Player Battle Royale Server
```sh
godot --headless --path . -- --server --port=7777 --map=forest --queue=solo
```
Optional flags after `--`:
- `--port=<1024-65535>` — UDP listen port (default `7777`)
- `--map=<forest|desert|snow|jungle|volcanic>` — biome map
- `--queue=<solo|duo|squad>` — team size (`1`, `2`, or `4`)
- `--no-bots` — wait strictly for human players without bot backfill

### PC & Android Export (`export_presets.cfg`)
- **Windows Desktop**: `build/windows/WildClash.exe` (`x86_64`, embedded PCK, excludes `legacy/*` & `*.md`).
- **Android**: `build/android/WildClash.apk` (`arm64-v8a` & `armeabi-v7a`, `INTERNET`, `ACCESS_NETWORK_STATE`, `VIBRATE`, immersive mode, `ETC2/ASTC`).
  *Requires Godot export templates installed in the editor (and an Android SDK/JDK/keystore for signed APKs).*

## Testing Instructions

1. **Headless boot check** (must exit `0` with zero script errors):
   ```sh
   godot --headless --path . --quit
   ```
2. **Dedicated server boot check**:
   ```sh
   godot --headless --path . --quit-after 3 -- --server --port=17788 --map=snow --queue=squad
   ```
3. **Gameplay manual checklist (PC & Android)**:
   - Launch `BATTLE ROYALE`, switch between `SOLO (1)`, `DUO (2)`, and `SQUAD (4)`, pick each of the 5 biomes, and verify spawn/minimap/weather/POIs.
   - Verify no friendly fire against Duo/Squad teammates, teammate emerald ring & minimap dots, and Rally Ping (`F` / `PING`).
   - Test `SKINS` (buy/equip/apply all), `QUESTS` (Daily Missions & Achievements), `RANKS` (`RP`, `WINS`, `KOs`, `HISTORY`), `GEAR` (in-lobby & in-match `I`), and `Settings` (`GFX: LOW`, audio, touch mode).
   - Host online on one device (`HOST ONLINE`) and join by IP (`JOIN IP`) on a second device on the same LAN/port-forwarded network; confirm leaderboard syncs from server after match end.
   - On a real Android phone: verify multitouch (move joystick + tap Attack/Ability/Dash simultaneously), portrait/landscape scaling, Android Back button, and smooth FPS on `GFX: LOW`.

## Saved Data (`user://`)
- `wild_clash_profile_v1.json` (`.bak`) — BR XP/level, RP, stats, match history, daily missions, achievements, skins, trails, and titles.
- `wild_clash_server_lb_v1.json` (`.bak`) — authoritative online/dedicated server leaderboard.
- `wild_clash_campaign_v1.json` (`.bak`) — 5-lane campaign progress, coins, stars, armor tiers, boxes, and 12 gear items.
- `wild_clash_discovery_v1.json` (`.bak`) — 5-lane discovered evolutions & mutations.
- `wild_clash_settings.cfg` — mute, volume, graphics quality, screen shake, damage pops, weather FX, touch mode, player name, selected animal/map, quick-match mode & AI difficulty.

## Folder Layout

```text
.
├── project.godot                       # Project config, autoloads, viewport & BR input mappings
├── export_presets.cfg                  # Windows Desktop & Android export presets
├── scenes/
│   ├── main.tscn                       # Root scene (centered 5-lane stage + full-screen BR views)
│   ├── battle_royale.tscn              # 50-player top-down Battle Royale scene
│   ├── br_map.tscn                     # Reusable biome map renderer & minimap baker
│   └── animal_fighter.tscn             # Reusable standalone animal combatant
├── resources/
│   ├── animals/*.tres                  # 8 AnimalAbilityDef resources
│   └── maps/*.tres                     # 5 BRMapDef biome resources
├── scripts/
│   ├── core/spatial_grid.gd            # Pooled O(k) 2D spatial hash grid
│   ├── data/
│   │   ├── animal_ability_def.gd       # Species stats, stamina, 3-stage evo, matchups
│   │   ├── animal_registry.gd          # Cached loader for resources/animals/*.tres
│   │   ├── br_map_def.gd               # Biome configuration resource
│   │   ├── br_map_registry.gd          # Cached loader for resources/maps/*.tres
│   │   ├── skin_registry.gd            # 6 skins, 5 movement trails, 6 titles
│   │   ├── player_profile.gd           # Progression, RP, missions, achievements, history
│   │   └── server_leaderboard.gd       # Persistent online server rankings
│   ├── combat/
│   │   ├── combat_math.gd              # Stamina, matchup multipliers & damage math
│   │   ├── ability_executor.gd         # Modular animal ability dispatcher
│   │   └── animal_fighter.gd           # Reusable combat node
│   ├── net/network_manager.gd          # ENetMultiplayerPeer autoload (Solo/Host/Client/Dedicated)
│   ├── br/
│   │   ├── br_types.gd                 # Constants, queues, weather, bit-packing helpers
│   │   ├── br_world_config.gd          # Procedural 4000x4000 biome map + 128x128 lookup masks
│   │   ├── br_interactive_objects.gd   # Crates, geysers, campfires, barrels, berry bushes
│   │   ├── br_simulation.gd            # Authoritative 50-player sim (Solo/Duo/Squad & bots)
│   │   ├── br_map_renderer.gd          # Ground/canopy/interactable renderer & minimap baker
│   │   ├── br_world_renderer.gd        # Culled renderer, delta decoding, skins, pings & VFX
│   │   ├── br_hud.gd                   # Responsive HUD, teammates, minimap, weather & touch pads
│   │   ├── br_lobby_view.gd            # Solo/Duo/Squad lobby, online controls, animal/map picker
│   │   └── battle_royale_scene.gd      # Match controller wiring sim, net, camera & rewards
│   ├── ui/
│   │   ├── ui_theme.gd                 # Shared color & StyleBox tokens
│   │   ├── screen_transition.gd        # Smooth fade transitions
│   │   ├── animal_select_view.gd       # Animal spotlight & stats selector
│   │   ├── matchmaking_view.gd         # Animated matchmaking radar
│   │   ├── inventory_view.gd           # Gear loadout & live in-match kit strip
│   │   ├── customization_view.gd       # Skins, trails & titles with live preview
│   │   ├── missions_view.gd            # Daily missions & 12 achievements
│   │   ├── leaderboard_view.gd         # Online/local rankings & match history
│   │   └── settings_view.gd            # Audio, graphics, controls & reset options
│   └── main.gd, battlefield.gd, ...    # Root controller, preserved 5-lane game & shared helpers
├── audio/                              # MP3 clips (paired with procedural synth in sfx.gd)
├── sprites/                            # Animal sprites & walk cycles
└── legacy/                             # .gdignore'd original prototype & unused assets
```
