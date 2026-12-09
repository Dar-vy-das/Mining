# Mining

A 2D mobile mining game made with Godot 4.7, targeting iOS and Android (other platforms later). Dig down with a mining car in a roguelike run that gets harder until you lose.

## Run loop

Core loop: **pick a machine → dig down → earn money from ores and crystals → spend it on machine parts in shop caves → hunt for unique artifacts that raise prices → die → dive again from scratch.** There is no XP, no levelling and no permanent progression.

- **Machines** (`data/machines/`, `MachineData`): picked on the start screen (remembered in the profile). Each has its own stats, fuel use and item prices. Machines that don't use fuel never drain, have no fuel bar and get nothing from fuel caches.
  - **Basic:** 250 fuel tank, runs on fuel, refuels from fuel caches, **every gold ore has a 50% chance to drop a second one** (`double_gold` 0.5 in its `stats`; any `double_<item>` works, and above 100% one more drops for sure and the rest is rolled; shown on the machine card).
- **Start:** the car spawns in a small cave underground (no surface; 16 rows of rock above row 0).
- **Lose conditions:** hull reaches 0 (fall damage), fuel runs out, or the **Worm** eats you. The worm (`scripts/world/worm.gd`, head 5 blocks wide) starts 18 columns to the left of the spawn, off-screen, at the end of the 5-tall tunnel it came through, which runs flat into the spawn cave (its floor is the cave floor) — drive left to see it. It runs on **ticks** (`scripts/game/ticks.gd`, `Game.spend_ticks`, total in `Run.ticks`): every cell the car moves (left, right or down; a fall counts each row) costs **8 ticks** (`Ticks.MOVE`) and every drill hit costs **1 tick** (`Ticks.DRILL_HIT`); standing still costs nothing. Every **10 ticks** (`Worm.TICKS_PER_TURN`, leftovers carry over) the worm takes one turn toward the car, moving **either horizontally or vertically, never both**: every 2nd turn **1 row along y** (nothing along x), every other turn **2 cells along x** (just 1 if the x gap is 1, none in the same column) (`Worm.X_STEP`, `Worm.Y_EVERY`), eating every block in its path (no payout) and destroying any shop cave it bites into (the stall is gone and the shop can't be used). The drawn worm slides along its path one cell at a time (`Worm.path`). Sideways it keeps pace with you (2 cells every other turn); digging straight down is how you pull away vertically. It catches you when your cell is inside its 5×5 head. Column changes count only once the car is near the new column's centre, so wobbling on a cell edge doesn't feed it. Balance: driving a cell is 0.8 of a turn, digging a dirt row ≈1.1 turns, stone ≈1.7, granite ≈2.4 — so hard rock and a weak drill now cost you ground against the worm, and a stronger drill buys time. The HUD shows a **tick meter** under the worm distance: 10 pips filling sand → red toward the worm's next turn, flashing red when it moves (`Hud._draw_ticks`). The game-over screen shows the run's total ticks.
- **Fuel:** drains over time while idle/driving; **drilling costs fuel per hit** instead: the drill hits every 0.1 s, each hit costs 1 fuel (`fuel_per_hit`), so a 5-health block at 1 damage per hit = 5 fuel. Refill from red fuel caches in the ground.
- **Fuel guarantee:** fuel only appears in **fuel columns** — every 8th column, starting with the spawn column (`Terrain.FUEL_*`). They have no caves or bedrock and a cache at least every 9 rows, and each cache holds enough to dig through the hardest rock of that depth to the next one, +25% (`Terrain.fuel_amount`: ~105 near the top, ~180 in granite layers). A fuel can gives **half** of that (`fuel_gain` 0.5) — the **Twin Tanks** relic doubles it to the full amount, and with it digging down a fuel column always survives.
- **Money:** a mined ore or crystal **drops as a pickup** (`scripts/world/drops.gd`, `Drops`): it pops out of the block, falls, bounces and rests on the ground, bobbing (gems turn, ores are lumpy nuggets). Driving into it (within `Drops.PICKUP_RADIUS` of the car) picks it up into the **inventory** (`Run.inventory`, "+1 Gold Ore"), up to the car's **cargo** hold (20, `cargo` stat; the HUD shows `CARGO n/20`, red `CARGO FULL` — a full hold leaves drops lying). **Ore is only turned into money at a shop:** entering one sells the whole inventory at the prices with the bonuses you own then (`ShopScreen.sell_all`) and first shows a **receipt** — each ore / crystal, how many, what they paid, and the total — with **BROWSE PARTS** on to the parts. The inventory is lost if the run ends. The **Junk Magnet** part pulls drops in from further away (through rock); the worm's head **eats** any drop it passes over, and drops in pruned rows are gone. Dirt, clay, stone and granite pay nothing. Money only lasts for the run; it is not kept afterwards.
- **Shops** (`Terrain.SHOP_*`, drawn by `scripts/world/shops.gd`): a **crazy seller** — a mohawked, goggled mole waving a wrench behind a hazard-striped scrap counter, under a flickering neon CRAZY SHOP sign hung from the roof — **standing in one tile** of a **small random cave** (`Terrain.shop_cave`, 4–7 columns wide, 3 tall over the seller and lower to the sides; `Terrain._cave_shape`). The rest of the cave is his junkyard: a burning oil barrel, crates of parts, a spiked tyre, a skull on a pole, a gear swinging from the roof, a scrap heap (each shop picks its own). None before 30 m (`SHOP_FIRST_ROW`); below that, one in every 20 m band (`SHOP_SPACING`) of every 24-column stretch (`SHOP_SEGMENT`, 3 fuel columns), the seller on one of its fuel columns picked at random (a fuel cache that would fall inside the cave moves into the floor under him). He stands on **bedrock that never breaks** (`Terrain.is_npc_floor`; not even with the Bedrock Breaker, so a hard Pile Driver landing or Chainsaw Wheels can't drop you through); the fuel cache of his column, if it would fall in the cave or under him, sits in the floor just right of him, and digging on down means stepping right and going around the bedrock. **Landing in his tile** opens the shop (`ShopScreen`, game paused); **stepping out of it, he packs up and vanishes** in a puff of smoke (`Terrain.close_shop`, `shop_closed`) — every shop is visited once. The worm can eat him. Shops sell **car parts** for the machine you drive: each machine has its own list in `data/parts/<machine id>/` (`UpgradeData`, `UpgradeData.load_for`); for now only the basic machine has parts. Parts last for the run only (`Run.upgrades`). The car is about drilling: no part affects the worm or driving speed (the game is tick-based). Artifacts are passive bonuses found in the ground; parts are bolted onto the car and bought.
  - **Stock:** each shop sells **3 common parts**, **1 rare part** and **1 wild part** of any rarity (common 5 : rare 3 : legendary 2; legendary parts only turn up there). **One of the commons is rainbow foil**: bought there, that level gives **+25%** (`ShopScreen.FOIL_BOOST`, `foiled_part`; a purple card with a shimmering rainbow border and name and a "RAINBOW FOIL" tag). Legendary parts get a thick gold border. Only parts not maxed / fitted yet are picked. The stock is rolled from the shop's seed on your first visit and kept; **a part you buy leaves the shop** (coming back shows what's left). The list fits on screen without scrolling (`ShopScreen.COMMONS_PER_SHOP`, `RARES_PER_SHOP`, `WILD_RARITY_WEIGHT`).
  - **Prices** (`ShopScreen.price()`): a common part costs $70 in the first shop you visit, ×1.25 for every new shop after it ($70, 90, 110, 135, 170, …; `BASE_PRICE`, `PRICE_GROWTH`; the multiplier isn't shown) — faster than ore income grows (~12% per 20 m), so the car falls behind deeper down. **Rare parts cost ×1.5, legendary ×2** (`RARITY_PRICE`). Revisiting a shop keeps its prices.
  - **Foil:** legendary parts are always shown **foiled** — their row's border shimmers through every colour. Foil is looks only.
  - **Common parts** upgrade over several levels (one level per purchase):
    - **Drill Bit:** +3 drill power per level (fewer hits, less fuel);
    - **Armor Plating:** +40 max hull per level, repaired by the amount added;
    - **Fuel Tank:** +75 tank per level, filled by the amount added;
    - **Fuel Pump:** every fuel can gives +20 fuel per level on top of its depth-based amount (`fuel_pickup`);
    - **Shock Absorbers:** −15% fall damage per level;
    - **Junk Magnet:** dropped ore and gems within 1 more block per level fly to the car (`magnet_range`, 5 levels);
    - **Cargo Rack:** +8 cargo per level (5 levels, up to 60);
    - **Gold Sniffer:** a gold arrow by the car points to the nearest gold ore below (`gold_finder`, 1 level; `Terrain.nearest_block_below`, `scripts/world/compass.gd`).
  - **Arrow parts** (Trader's Compass, Relic Dowser, Gold Sniffer) have **no range**, and only point at things **at or below the car's row** — you dig down, so they never point back up.
  - **Rare parts** are drastic one-offs (one level, cyan border), and each changes how the car looks:
    - **Pogo Springs**: no fall damage at all (springs on the wheels), and a fall of 2+ blocks **bounces the car up a little** (`Player.POGO_*`: 40% of the impact speed, at most 600 — well under a block);
    - **Pile Driver** (5 levels): a ram plate under the belly; **landing hits the block(s) under the wheels for +1 damage per block fallen, per level** (`stomp`, from a 1-block fall; Pile Driver 5 after a 5-block fall: 25 damage, enough for stone or granite);
    - **Trader's Compass**: a pink arrow by the car points to the nearest seller below, generated yet or not (`shop_compass`, `Terrain.nearest_shop`; sellers you visited are gone);
    - **Gold Sieve**: +15% `double_gold` per level, **no level limit** (`levels = 0`, `UpgradeData.is_unlimited`; the shop shows "RARE PART · LV n  50% → 65%", `percent`), so it stays in the rare pool and keeps coming back;
    - **Chainsaw Wheels**: `wheel_saw` 1 — while driving along the floor, every drill tick the blocks under the wheels take drill damage (no fuel), so the car cuts into the floor as it goes (`Player.wheel_cells`); saw teeth ring the tyres and spin fast.
  - **Legendary parts** (gold, wild slot only), also drawn on the car:
    - **Relic Dowser**: an arrow in the relic's rarity colour points to the nearest relic block below (`relic_compass`);
    - **Long Drill**: `drill_reach` +1 — every hit also drills the block behind the one in front (longer drill tip);
    - **Wide Drill**: `drill_width` +1 — every hit also drills one block to each side (`Player.drill_cells`; side cutters); with Long Drill a hit drills a 3×2 area;
    - **Ejector Seat**: `extra_life` 1 — the first time the car would crash (fall) or run dry it survives with half its hull and fuel ("EJECTED!"); red rocket seat on the back. **Nothing saves you from the worm**, and the Die cheat ignores it too;
    - **Flamethrower Drill**: `dig_rock` +25 — stone, granite, basalt and obsidian go down in far fewer hits (flame nozzle under the drill);
    - **Twin-Turbo Drill**: `drill_power` ×2 (two spinning turbos on the drill housing);
    - **Helicopter Wings**: `fly_speed` 420 — hold `fly_up` to climb up shafts and over gaps (+2 fuel/s while flying, `Player.FLY_FUEL_USE`; a flight never counts as a fall, the drop after letting go does). Rotor on a roof mast (spinning fast with a blur while flying) and a stub wing;
    - **Roof Drill**: `roof_drill` 1 — holding `fly_up` right under a ceiling (within `Player.ROOF_REACH`) drills the block above, standing or flying; Long / Wide Drill apply to it too. With Helicopter Wings you can dig your way up. Drill cone on the bonnet pointing up.
    - **Bedrock Breaker**: `bedrock_drill` 1 — **bedrock can be dug**, at 30 hits a block (`Terrain.BEDROCK_DRILL_HEALTH`, the Player sets `Terrain.bedrock_health`; granite is 16), so each one costs 30 fuel and 30 ticks. A glowing violet carbide tip on the drill, throwing sparks while drilling.
- **Artifacts:** golden relic blocks scattered through the ground: the first is 4 m right below the spawn; after that each 16×16 chunk holds one at a random cell with a 50% chance (`Terrain.ARTIFACT_*`), never in a fuel column or a shop cave — roughly one every 10 m in a 48-column stretch. Each block holds a specific artifact from the moment it exists and is **drawn in the world as a block of earth with that artifact showing through** (same art as the reveal and HUD), **framed by a pulsing border of its rarity colour with glowing corner studs** and a glint running over it every second or so, so relics stand out from ore and rock (`RelicBlocks`, `ArtifactIcon.buried`). Digging it grants exactly that one and reveals it (game paused, `ArtifactScreen`); several at once are revealed in turn.
- **Unique artifacts** (`scripts/artifacts/`: `Artifacts.all()` is the set, `ArtifactManager` holds a run's, `ArtifactIcon` draws them): each is found **at most once per run**, has **its own drawn look** and a rarity, and its bonus lasts for the run. A block rolls its artifact weighted by rarity (common 10 : rare 3 : legendary 1) among all artifacts not owned yet (any depth), preferring ones no other block shows. Collecting one re-rolls any other block showing it; a block eaten by the worm or pruned gives its artifact back. Only once every artifact is owned do blocks become plain relics that sell for $100 scrap.
  - **Base value** (`Artifacts._base_relic`): **Miner's Lamp** (rare) every ore +20% of its base value, **Cutter's Loupe** (rare) every crystal +20%, **Mother Lode Map** (legendary) everything +12% (`base_ore` / `base_crystal` / `base_all`; added to the base before the multipliers).
  - **No ground artifact boosts a single ore or crystal** — those are only the Old Miner's gifts (below). The ground set is 12: 3 common (Golden Nozzle, Gravedigger Shovel, Lucky Dice), 7 rare, 2 legendary.
  - **Rare** (2): Junk Totem **all ores +50%**, Crystal Fuel Can **all crystals +50%**.
  - **Legendary** (1): Molten Blower **ores and crystals +50%**.
  - **Fuel:** Twin Tanks (rare) **fuel cans give double fuel**; Golden Nozzle (common) **+$30 for every fuel can**.
  - **Digging:** Gravedigger Shovel (common) **+$1 for every dirt or clay block**; Rock Crusher (rare) **+$2 for every stone or granite block** (`money_per_soil` / `money_per_rock`; basalt and obsidian are rock too, and **ores and gems count as the soil / rock they sit in** — `host` in `Terrain.BLOCK_DATA` — so coal in stone pays the Rock Crusher; fuel cans and relic blocks don't count). The same goes for per-material drill bonuses: the Flamethrower Drill also burns through ore in rock. Lucky Dice (common): every block you dig has a **5% chance to pay $10** (`lucky_chance`, `Artifacts.LUCKY_CHANCE` / `LUCKY_MONEY`, "LUCKY!"). Idol Scale (rare): every mined crystal has a **20% chance to drop a second gem** (`gem_double`, "x2!").
  - The set is **the same for every machine** (a machine without fuel just gets nothing from the fuel relics' fuel; Golden Nozzle still pays).
  - Shown in the HUD on a shelf under the bars (in the order found, framed in their rarity colour) and on the game over screen. Bonuses add up per stat and multiply across stats.
- **Payout** = base × (1 + Miner's gift shares: `base_<item>` + `base_ore` / `base_crystal` + `base_all`) × item multiplier (`value_<item>`: machines can set one with `item_value`) × ore/crystal % × everything % × `machine_value`.
- **Old Miner** (`scripts/world/miners.gd`, `Miners`; `scripts/ui/miner_screen.gd`, `MinerScreen`): about one chunk in 8 without an eye, from 20 m down, has a **miner camp** — a bearded old digger in a hard hat **sitting on a crate in one tile** of a small random cave (`Terrain.MINER_CHANCE`, `MINER_MIN_ROW`, `Terrain.miner_cell` / `miner_cave` / `miner_at`), never in a fuel column or near a shop, holding up a sack under a bobbing "!". The rest of the cave is his dig camp: a campfire with a pot (always next to him), a mine cart of ore, a pick and shovel stuck in a rock, a lantern over a water barrel, a bedroll, a tool sack. He sits on unbreakable bedrock like the seller. **Landing in his tile** pauses the game and he offers **3 gifts, take one for free** (`Artifacts.miner_offer`); he waves goodbye, and **when you step out of his tile he and his camp vanish** in a puff of dust (`Miners.leave`). The worm biting into the camp sends him off too.
  - The gifts are the **item relics**, one per ore and crystal — wasteland junk-relics: Quartz Spark Plug, Topaz Hood Ornament, Amethyst Gas Mask, Emerald Goggles, Ruby Steering Wheel, Sapphire Piston, Diamond Saw Blade, Black Opal Hubcap, Coal Burning Skull, Copper Wire Crown, Iron Flail, Silver Lighter, Gold Spiked Helmet, Platinum Turbo (`Artifacts.ITEM_FORMS`) — each **that item +40% of its base value** ( only items found down to 40 m below the camp, `MINER_LOOKAHEAD`) — **artifacts only the miner has** (never in the ground, not in `Artifacts.all()`), and the **same one can be owned any number of times** (`ArtifactData.gift`, each copy its own `serial` / modifier source; `ArtifactManager.grant_gift`). Shares of the base value add up, so they stack linearly (`Artifacts.BASE_SHARE`).
  - **One of the three is always rainbow foiled:** +25% to its bonus, a hue sheen sweeping across the icon and a shimmering card (`ArtifactData.Foil`, `FOIL_BONUS`; `shaders/foil.gdshader` on the `ArtifactIcon`).
  - Taken gifts join the HUD shelf and the game over screen (the "ARTIFACTS n / 12" count is ground relics only). Cheat: **Miner's gift** opens an offer for the current depth.
- **Blocks keep their damage:** drilling part-way and turning away leaves the cracks; coming back continues from there.
- **Start screen:** machine choice, best depth and runs played (`user://profile.json`). Nothing else carries over between runs.
- **Block looks:** every block type has `Terrain.TILE_VARIANTS` (4) subtle looks — the ones that fill most of the ground (dirt, clay, stone, granite, basalt; `COMMON_TILES`) have 8, adding a small bone, a darker clump or a worm hole in soil and a corner crack, a chipped patch, a stain or a crossed vein in rock — a slight tint shift, its own speckles, mirrored / rearranged ores and gems, and now and then pebbles or a root in soil, a hairline crack or a pale vein in rock (`Terrain._draw_tile`). Each cell's look comes from a hash of its position (`Terrain.tile_of`, mixed so neighbours don't line up), so the ground doesn't visibly tile and looks the same every time it generates.
- **All-Seeing Eye totems** (`scripts/world/totems.gd`, `Totems`): a two-tile pole of stacked carved masks with a great winged eye on top, standing on an unbreakable rune-carved plinth (`Terrain.Block.EYE`) in one tile of a small random cave, in about 10% of 16×16 chunks from 12 m down (`Terrain.EYE_CHANCE`, `EYE_MIN_ROW`, `Terrain.eye_cell` / `eye_cave`; up to `FEATURE_TRIES` spots tried per chunk), never in a fuel column or near a shop. The rest of the cave is a shrine: candles, a pile of skulls, a glowing rune stone, a smoking offering bowl, a bone fence. The eye's pupil follows the car. **Standing at the totem** (on its plinth) eases the camera out to **×0.5** ("THE EYE SEES ALL"; the eye opens wide and throws rays; `Game.EYE_ZOOM`, `EYE_ZOOM_SPEED`) so you can plan a route, and back once you step off. **Totems stay** (only the worm can take one, by eating its plinth). If the dev zoom cheat is already further out, it stays.
- **Block health** (`Terrain.BLOCK_DATA`): dirt 3, clay 5, stone 9, granite 16, **basalt 24** (from Deep Rock, 150 m), **obsidian 36** (from the Magma Belt, 300 m), ores/crystals 4–16. Shop prices grow exponentially (×1.25 per shop) while every part upgrade is linear (the same gain per level). **Drill power** starts at 10; damage per hit = (drill power + material bonus) / 10, so more power means fewer hits — faster digging *and* less fuel.
- **Depth layers** (`data/biomes/`): Topsoil → Caverns (60 m) → Deep Rock (150 m) → Magma Belt (300 m) → Crystal Depths (450 m) → Abyss (600 m). Deeper = harder blocks, fewer fuel caches, more caves, better ores and crystals.
- **Ores** (min depth → money), priced 10 × tier: coal 0 m $10, copper 10 m $20, iron 30 m $30, silver 80 m $40, gold 150 m $50, platinum 250 m $60.
- **Crystals** (min depth → money), about half as common as ores, priced 20 × tier: quartz 0 m $20, topaz 15 m $40, amethyst 40 m $60, emerald 80 m $80, ruby 130 m $100, sapphire 190 m $120, diamond 260 m $140, black opal 350 m $160.
- Generation never places an ore or crystal above its min depth (`Items.DATA`).
- Terrain is **endless downward and sideways** (no walls; the spawn is column 0) and generated in **16×16 chunks** (`Terrain.CHUNK_SIZE`; the portrait view spans at most 2×3) on demand: what the camera shows at once, plus one chunk per frame ahead (40 rows below, 16 columns beyond each side; `Terrain.ensure_area`). Rows are pruned band by band far above the player and worm and never come back. Everything in a chunk — blocks, artifacts, shop caves — comes from the seed and its coordinates alone, so features crossing chunk edges line up whatever order chunks generate in. Chunk types can hook into `Terrain._generate_chunk` later (none yet).
- **Look — wasteland** (`scripts/ui/wasteland.gd`, `Wasteland`): a scorched, scrap-built post-apocalyptic style. One palette (rust, sand, fire, hazard yellow on oily black), a heavy slanted title font, slanted riveted scrap panels and buttons, hazard stripes, rivets and flames; every screen styles itself through it (`const W := preload(...)`). The car is an armoured war rig (exhaust stacks spitting fire, roll cage, skull on the bonnet, spiked wheels and ram, serrated drill), the worm has spikes and riveted rust plates, the start screen has a burning sunset over dunes and wrecks, the HUD sits over a dusty vignette, and the shop screen shouts a random trader slogan under a wobbling "CRAZY SHOP" title.
- **Break effect** (`scripts/fx/break_fx.gd`): every destroyed tile (drilled, or eaten by the worm) bursts into chunks of its colours (plus its ore / gem colour) that fall with gravity, and a puff of dust. Drilled debris flies away from the drill; worm-eaten blocks throw fewer chunks. Driven by `Terrain.block_broken`; all particles are drawn by one node.
- **Dig edges** (`scripts/world/dig_edges.gd`): a separate layer between the terrain and the car draws faint, mostly transparent stepped dirt lips along every exposed block face — just a hint of carved earth, never the focus (tunnels, caves, the worm's tunnel). Terrain tiles are untouched. Shapes are hashed from world coordinates (seamless, non-repeating), one draw node per chunk, and a changed cell only redraws its own and neighbouring chunks (`Terrain.cell_changed`).

## Adding content

- **Machine:** add a `MachineData` `.tres` to `data/machines/` (`id`, name, description, `order`, `color`, `uses_fuel`, `stats` overrides like `{&"max_fuel": 150.0}`, `item_value` like `{&"gold": 2.0}`, `double_<item>` chances in `stats`).
- **Shop part:** add an `UpgradeData` `.tres` to `data/parts/<machine id>/` (`id`, name, description, `order`, `color`, `rarity` — `COMMON`, `RARE` or `LEGENDARY` —, `stat`, per-level `add` / `mult`, `levels` — how many times it can be fitted; a rare or legendary has 1). It shows up in that machine's shops automatically.
- **Artifact:** add an entry to `Artifacts.all()` (`scripts/artifacts/artifacts.gd`) with an `ArtifactData.Form` of its own and draw that form in `ArtifactIcon`; the bonus is a percentage (`mult`) on one price stat.
- **Ore/crystal:** add an entry to `Items.DATA` (`scripts/items/items.gd`, with value and `min_depth`) and a block in `Terrain.BLOCK_DATA` with `"item"`.
- **Biome:** add a `BiomeData` `.tres` to `data/biomes/` with a `start_depth`, block weights and cave threshold.
- Terrain signals: `block_broken(cell, block, source, direction)` (any tile destroyed in play, source `&"worm"` for the worm), `shop_destroyed(rect)`.
- Useful events on the `Events` bus: `block_dug {cell, block, source, direction}`, `player_landed {impact_speed, fall_blocks, cell}`, `player_damaged {amount, hull, max_hull}`, `artifact_found {id}`.

## Dev console & cheats

Cheat builds only: debug builds, or exports with the custom `cheats` feature tag (`Dev.enabled`). Release builds show nothing.

- A barely visible `>_` button in the **bottom-left corner** opens one **full-screen window** with two tabs, **Cheats** (opens by default) and **Console** (backtick also toggles it on desktop). The game keeps running behind it.
- Console: `Dev.print_line("text")` from anywhere (no-op in release builds); every line is stamped with the clock time (`HH:MM:SS.mmm`). Currently logs the build, run start (machine, seed) and end, and every cheat used.
- Cheats are registered by the scene that owns them and vanish with it: `Dev.add_cheat(self, "Label", action, state)` (`state` returning a bool shows ON/OFF, anything else as text). The game scene (`scripts/game/game.gd`) adds: zoom out / in / reset (fixed levels ×0.25, 0.5, 0.75, 1, 1.5, 2, 3, one per press; terrain generation and pruning widen when zoomed out), game speed (×1 → 2 → 4 → 0.25 → 0.5, reset when the run scene closes), god mode (no damage, worm can't eat you), infinite fuel, stop worm (first in the list), super drill, refill hull & fuel, +$1000, relic showcase (restarts the run with every artifact in `Artifacts.all()` — new ones included — stacked in a column straight down from the cave floor under the car, so digging down collects them all even with the worm chasing), +1 artifact, all artifacts, open shop, teleport down 10 / 50 m (worm doesn't take turns), die.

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
| Move / dig left | — | A / ← |
| Move / dig right | — | D / → |
| Dig down | — | S / ↓ |
| Fly up (Helicopter Wings) / drill up (Roof Drill) | — | W / ↑ / Space |

Driving into a block digs it; harder blocks (clay, stone) take longer, bedrock can't be dug (except with the Bedrock Breaker part).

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
| `scenes/menu/start_screen.tscn` | Start screen: machine pick, records, start dive |
| `scenes/game/game.tscn` | Gameplay scene (terrain, shops, worm, player, artifacts, HUD, artifact reveal, shop screen) |
| `scenes/player/player.tscn` | Mining car |
| `scenes/ui/hud.tscn` | HUD: depth, money, artifacts, hull, fuel, worm distance |
| `data/` | Biomes, machines and shop parts (`.tres`), loaded automatically |
| `scripts/` | Game-specific GDScript (`world/terrain.gd`, `player/player.gd`, …) |
| `tests/` | Smoke test (movement, digging, fuel, ore/crystal generation, money from mining, machines, artifact placement, unique artifacts and their bonuses, shop caves and upgrades, block damage, spawn cave, chunks, dig edges, worm, cheats, records): `godot --headless res://tests/smoke_test.tscn` |
| `assets/` | Sprites, audio, fonts |

## Working on the framework

Edit files in `addons/framework/`, then commit and push **inside that folder**, and finally commit the updated submodule pointer in this repo.
