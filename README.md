# Mining

A 2D mobile mining game made with Godot 4.7, targeting iOS and Android (other platforms later). Dig down with a mining car in a roguelike run that gets harder until you lose.

## Run loop

- **Lose conditions:** hull reaches 0 (fall damage, later hazards), fuel runs out, or the **Collapse** catches you. The Collapse follows close behind (never more than 7 m, visible at the top of the screen) but starts very slow and speeds up over the run.
- **Fuel:** drains while idle/driving/digging/thrusting; refill from red fuel caches in the ground.
- **XP:** from dug blocks (harder = more) and new depth. Levelling is slow (30 XP for level 2, ~200 for level 6).
- **Level-up skills are economic only** (`pool = LEVEL_UP`): more money from ores/crystals overall, per material, or per specific ore/crystal. No fuel, hull or other bonuses.
- **Machine upgrades are bought at shops** (`pool = SHOP`, `base_price`): hull, fuel tank, engine efficiency, dig speed (all / soil / rock / crystal / ore), fuel siphons. Each shop stocks 4; the price rises 50% per level owned.
- **Interactive skills come from events** (`pool = EVENT`): Chain Drill, Seismic Slam, Thrusters, Wide Drill, Demolition Charge (BOMB button), Crystal Resonance, Magnet Core, Geode Cracker, Volatile Drill, Last Stand.
- Skills only change the drilling machine and how it handles materials — never the Collapse.
- **Money:** mining an ore or crystal pays its value immediately (dirt, clay, stone and granite pay nothing). Spend it at **Mineral Shops** (common, guaranteed at least every 30 m) on repairs, fuel, machine upgrades and machine modules. Money left at the end of a run is **banked** for the Workshop.
- **Events** are brick rooms placed every 16–26 m: Mineral Shop, Fuel Station, Trapped Miner, Shrine (interactive skill + curse), Vault (needs a key hidden in the rock above), Abandoned Driller (pay to bore a shaft), Relic Chamber (free interactive skill). Stand next to one and press the interact button.
- **Workshop** (start screen): spend banked money on passive machine upgrades before a dive. Saved in `user://profile.json`.
- **Depth layers** (`data/biomes/`): Topsoil → Caverns (60 m) → Deep Rock (150 m) → Magma Belt (300 m) → Crystal Depths (450 m) → Abyss (600 m). Deeper = harder blocks, fewer fuel caches, more caves, better crystals.
- **Crystals** (min depth → price): quartz 0 m $8, topaz 15 m $14, amethyst 40 m $25, emerald 80 m $45, ruby 130 m $70, sapphire 190 m $110, diamond 260 m $180, black opal 350 m $300.
- **Ores** (min depth → price): coal 0 m $3 (+4 fuel when mined), copper 10 m $6, iron 30 m $10, silver 80 m $22, gold 150 m $40, platinum 250 m $75.
- Generation never places a crystal or ore above its min depth (`Items.DATA`).
- Terrain is endless: rows are generated ahead of the player and pruned above the Collapse.

## Adding content

- **Economic (level-up) skill:** add `data/skills/<id>.tres` with `effect = stat_bonus.gd`, `pool = 0` and `stat_modifiers` on `sell_value`, `value_<material>` or `value_bonus_<item>` (e.g. `{"stat": &"value_bonus_gold", "add": 0.4, "mult": 0.0}`).
- **Shop upgrade:** same, with `pool = 2`, a `base_price` and any machine stat (`max_hull`, `dig_rock`, `fuel_per_ore`, ...).
- **Interactive skill:** add `scripts/skills/effects/<id>.gd` (extends `Skill`, override `_on_level` and/or subscribe to `Events`) and `data/skills/<id>.tres` with `pool = 1`.
- **Ore/crystal:** add an entry to `Items.DATA` (`scripts/items/items.gd`, with value and `min_depth`) and a block in `Terrain.BLOCK_DATA` with `"item"`.
- **Biome:** add a `BiomeData` `.tres` to `data/biomes/` with a `start_depth`, block weights and cave threshold.
- **Event:** add `scripts/events/types/<id>.gd` (extends `GameEvent`: `prompt()`, `interact()`, `_draw_icon()`, call `finish()` when used) and `data/events/<id>.tres` (an `EventData` with weight, depth range and room size).
- **Workshop upgrade:** add an entry to `Profile.UPGRADES` in `scripts/meta/profile.gd`.
- Useful events: `block_dug {cell, block, source, direction}`, `player_landed {impact_speed, fall_blocks, cell}`, `player_damaged {amount, hull, max_hull}`, `skill_acquired`, `ability_unlocked`, `event_spawned`.

## Screen & scaling

- Base viewport **720×1558** (iPhone 12 portrait aspect) with `canvas_items` stretch + `expand` aspect:
  - every screen shows at least that area, scaled to fit, so 1024×1024 and 2048×2048 show the same content;
  - wider/squarer screens (landscape, foldables unfolded) show **more** world, never less;
  - resizes live on rotation and fold/unfold.
- One block = 80 units, so a portrait phone shows 9 blocks across.
- HUD uses `ScreenAnchor`: margins and sizes are a fixed proportion of the screen's short side, and respect notches.
- Desktop debug window: 900×1948 (iPhone 12 aspect, 2× for Retina screens). Mouse emulates touch. Try other shapes with `godot --resolution 1024x1024`.
- Renderer: Compatibility (widest device support; also exports to web/desktop).

## Controls

| Action | Touch | Keyboard |
|---|---|---|
| Move / dig left | ◀ button | A / ← |
| Move / dig right | ▶ button | D / → |
| Dig down | ▼ button | S / ↓ |
| Thrust (Thrusters skill) | ▲ button | W / ↑ / Space |
| Interact with event | green button | E / Enter |
| Ability (e.g. Demolition Charge) | red button | Q |

Driving into a block digs it; harder blocks (clay, stone) take longer, bedrock can't be dug.

## Setup

```sh
git clone --recurse-submodules https://github.com/Dar-vy-das/Mining.git
# or, in an existing clone:
git submodule update --init --recursive
```

Open `project.godot` in Godot 4.7+.

## Structure

| Path | Contents |
|---|---|
| `addons/framework/` | Shared framework ([Dar-vy-das/Framework](https://github.com/Dar-vy-das/Framework)), git submodule |
| `scenes/menu/workshop.tscn` | Start screen: Workshop upgrades + start dive |
| `scenes/game/game.tscn` | Gameplay scene (terrain, collapse, player, events, HUD) |
| `scenes/player/player.tscn` | Mining car |
| `scenes/ui/hud.tscn` | HUD: depth, hull, fuel, XP, collapse distance, touch controls |
| `data/` | Biomes, skills and events (`.tres`), loaded automatically |
| `scripts/` | Game-specific GDScript (`world/terrain.gd`, `player/player.gd`, …) |
| `tests/` | Smoke test (movement, digging, fuel, money from mining, shop upgrades, skill pools, all skills, all events, collapse, banking, workshop): `godot --headless res://tests/smoke_test.tscn` |
| `assets/` | Sprites, audio, fonts |

## Working on the framework

Edit files in `addons/framework/`, then commit and push **inside that folder**, and finally commit the updated submodule pointer in this repo.
