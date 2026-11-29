# Mining

A 2D mobile mining game made with Godot 4.7, targeting iOS and Android (other platforms later). Dig down with a mining car in a roguelike run that gets harder until you lose.

## Run loop

Core loop: **dig down → earn money from ores and crystals → level up for more income → die → spend banked money in the Workshop → dive again.**

- **Lose conditions:** hull reaches 0 (fall damage), fuel runs out, or the **Collapse** catches you. The Collapse follows close behind (never more than 7 m, visible at the top of the screen) but starts very slow and speeds up over the run.
- **Fuel:** drains while idle/driving/digging; refill from red fuel caches in the ground.
- **Money:** mining an ore or crystal pays its value immediately (dirt, clay, stone and granite pay nothing). Money is banked for the Workshop when the run ends.
- **XP:** from dug blocks (harder = more) and new depth. Levelling is slow (30 XP for level 2, ~200 for level 6).
- **Level-up skills only change prices** and have no level limit:
  - one per ore/crystal: **+50% of its base price per level** (coal 10 → 15 → 20 → 25…), unlocking at a level matching the item's depth (`min_level`);
  - Ore Appraiser **+20%** all ores, Gem Appraiser **+20%** all crystals, Haggler **+10%** everything (per level, additive).
- **Payout** = (base + per-item bonuses) × ore/crystal % × everything % × machine multiplier (`machine_value`, for future machines).
- **Workshop** (start screen): spend banked money on passive machine upgrades (hull, fuel, drill power, fuel saving, +10% crystal price) before a dive. Saved in `user://profile.json`.
- **Drill power** starts at 10; dig speed = (drill power + material bonus) / 10.
- **Depth layers** (`data/biomes/`): Topsoil → Caverns (60 m) → Deep Rock (150 m) → Magma Belt (300 m) → Crystal Depths (450 m) → Abyss (600 m). Deeper = harder blocks, fewer fuel caches, more caves, better ores and crystals.
- **Ores** (min depth → money), priced 10 × tier: coal 0 m $10, copper 10 m $20, iron 30 m $30, silver 80 m $40, gold 150 m $50, platinum 250 m $60.
- **Crystals** (min depth → money), about half as common as ores, priced 20 × tier: quartz 0 m $20, topaz 15 m $40, amethyst 40 m $60, emerald 80 m $80, ruby 130 m $100, sapphire 190 m $120, diamond 260 m $140, black opal 350 m $160.
- Generation never places an ore or crystal above its min depth (`Items.DATA`).
- Terrain is endless: rows are generated ahead of the player and pruned above the Collapse.

## Adding content

- **Level-up skill:** add `data/skills/<id>.tres` with `effect = stat_bonus.gd`, `max_level = 0` (no limit), an optional `min_level`, and `stat_modifiers`: flat `income_<item>` (e.g. `{"stat": &"income_gold", "add": 25.0, "mult": 0.0}`) or a percentage on `value_ore` / `value_crystal` / `value_all` (e.g. `"add": 0.0, "mult": 0.2`).
- **Ore/crystal:** add an entry to `Items.DATA` (`scripts/items/items.gd`, with value and `min_depth`) and a block in `Terrain.BLOCK_DATA` with `"item"`.
- **Biome:** add a `BiomeData` `.tres` to `data/biomes/` with a `start_depth`, block weights and cave threshold.
- **Workshop upgrade:** add an entry to `Profile.UPGRADES` in `scripts/meta/profile.gd`.
- Useful events on the `Events` bus: `block_dug {cell, block, source, direction}`, `player_landed {impact_speed, fall_blocks, cell}`, `player_damaged {amount, hull, max_hull}`, `skill_acquired`.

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
| `scenes/game/game.tscn` | Gameplay scene (terrain, collapse, player, skills, HUD) |
| `scenes/player/player.tscn` | Mining car |
| `scenes/ui/hud.tscn` | HUD: depth, money, hull, fuel, XP, collapse distance, touch controls |
| `data/` | Biomes and skills (`.tres`), loaded automatically |
| `scripts/` | Game-specific GDScript (`world/terrain.gd`, `player/player.gd`, …) |
| `tests/` | Smoke test (movement, digging, fuel, ore/crystal generation, money from mining, level-up skills and locks, collapse, banking, workshop): `godot --headless res://tests/smoke_test.tscn` |
| `assets/` | Sprites, audio, fonts |

## Working on the framework

Edit files in `addons/framework/`, then commit and push **inside that folder**, and finally commit the updated submodule pointer in this repo.
