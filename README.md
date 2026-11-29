# Mining

A 2D mobile mining game made with Godot 4.7, targeting iOS and Android (other platforms later). Dig down with a mining car in a roguelike run that gets harder until you lose.

## Run loop

- **Lose conditions:** hull reaches 0 (fall damage, later hazards), fuel runs out, or the **Collapse** (cave-in from above, accelerating, never more than 14 m behind) catches you.
- **Fuel:** drains while idle/driving/digging/thrusting; refill from red fuel caches in the ground.
- **XP:** from dug blocks (harder = more) and new depth. Each level-up pauses the game and offers **3 skills**.
- **Skills** only change the drilling machine and how it handles materials (soil, rock, crystals) — never the Collapse.
- **Crystals** (quartz, amethyst, ruby, diamond) are embedded in dirt and rock; deeper = rarer and more valuable. Spend them at events during the run; whatever is left is **banked** when the run ends.
- **Events** are brick rooms placed every 20–32 m: Trader, Fuel Station, Trapped Miner, Shrine (rare skill + curse), Vault (needs a key hidden in the rock above), Abandoned Driller (pay to bore a shaft), Relic Chamber (free rare skill). Stand next to one and press the interact button.
- **Workshop** (start screen): spend banked crystals on passive machine upgrades before a dive. Saved in `user://profile.json`.
- **Depth layers** (`data/biomes/`): Topsoil → Caverns (caves, granite) → Deep Rock → Magma Belt. Deeper = harder blocks, fewer fuel caches, more caves.
- Terrain is endless: rows are generated ahead of the player and pruned above the Collapse.

## Adding content

- **Skill:** add `scripts/skills/effects/<id>.gd` (extends `Skill`, override `_on_level` and/or subscribe to `Events`) and `data/skills/<id>.tres` (a `SkillData`). It joins the pool automatically.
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
| `tests/` | Smoke test (movement, digging, fuel, crystals, level-up, all skills, all events, collapse, game over, workshop): `godot --headless res://tests/smoke_test.tscn` |
| `assets/` | Sprites, audio, fonts |

## Working on the framework

Edit files in `addons/framework/`, then commit and push **inside that folder**, and finally commit the updated submodule pointer in this repo.
