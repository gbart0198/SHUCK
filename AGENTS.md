# AGENTS.md: SHUCK Simulator

Read this first. It's meant to save you from re-exploring the project. Everything here was true as
of 2026-12-11. If a claim and the code disagree, the code wins: fix this file.

## What the game is

A **first-person, low-poly oyster "simulator"**: the Roblox-simulator incremental loop played in
SHUCK's original foggy, dusk-lit pier art style.

- **Loop:** Boathouse → rake oysters on the mudflat → shuck at a bench (timing meter, gold band = PERFECT) →
  walk onto a sell dock → pay the shark → expand at dawn → repeat until loss, retirement or payoff.
- **Roguelike day cycle (branch `roguelike-debt`):** you owe a loan shark $1T. Each day is a 4-minute
  work clock; at nightfall he takes that day's payment from your bank (it grows every day). Short =
  knees broken, the run ends. Clear the whole loan to win. One slot holds many attempts.
  Once tonight is covered you can **hold N to call it a day** (the crew fast-forward the rest).
  **Boathouse** (prep day 1) is the only time to spend permanent scrip (tools, training, lab,
  factory, shells) and pearls (pets) and select a free charter (Oyster bar, Union card or Dry dock).
  Later dawns: cash hires, gates, fixes and loan payments only. Retire run with confirmation to
  return early. Crew, cash, gates and charter reset; permanent purchases, currencies and records stay.
  During work the counters are look-only. At dawn you also place crew on any beach and deal with the
  day's **shenanigans** (King Tide, Red Tide, Union Meeting, Salt Rust, Gull Heist, Crew Hangover,
  Cousin's Wedding).
- **Old Gus's table** (HQ, by the booths): during the day, sit down (E) and gamble up to 100% of
  today's haul against a grumpy old fisherman. Games: **Shoot Dice** (pass-line craps) and **War**
  (casino war), both played out visually on the table. Built to take more games.
- **Progression:** start as "Lowly Fisherman" on the Muddy Shallows and end with an automated empire
  across 8 beaches (Deckhands, Shuckers, Coordinators, RakeBots, ShuckBot 3000s, Sell Drones,
  Mega-Factory).
- **No bosses, no levels, no shifts, no tickets.** The daily loan-shark payment is the one quota,
  added at the user's request (2026-11-12). Beaches are one continuous walkable coast behind purchasable gates,
  not levels.

## User preferences and decisions (honour these)

Look and feel:
- Graphics stay **"like PEAK"**: first person, low-poly primitives, fog, muted dusk palettes, warm
  hanging lamps, wooden boardwalk/shacks, first-person hands. No bright/bubbly Roblox look, no
  third-person camera, no chunky outlined UI fonts.
- The UI is a muted **beach theme**: deep dusk-sea panels, sand-rope borders, cream text, sign-painted
  headings, sea-glass green and sunset-coral accents (`UiKit`). Keep it muted, not bubbly.
- Must have: title screen (main menu), pause menu (Esc), controls tutorial, key rebinding. All exist;
  keep them working.

Gameplay decisions (each was an explicit request; the numbers are in "Economy" below):
- **Slow, grindy start that snowballs.** The first hire should take real effort (~20 min for a
  person); upgrades should feel strong because the early game is hard.
- **Tools must not outrun the beaches.** The user found tools "way too easy to become super
  powerful"; they were rebalanced and smoke checks now guard it.
- **Shopping is physical:** walk the HQ stalls, step up to a counter (use) and buy what's on it. The Hiring Hall figurines train future hires before launch and hire during later dawns. Old Gus's games are picked off his table. No shop overlays.
- **Crew go where you place them at dawn** (crew placement on the dawn clipboard, `Empire.alloc`). Types you haven't placed
  fill the **BEST** unlocked beach first, then the next one down (this replaced "lowest first"). No
  free slot anywhere = you can't hire. Placed workers can be left idle.
- **Two upgrade paths per worker type:** HIRE (more of them) and TRAIN / FIRMWARE (each one faster).
- **A Shucker works exactly as fast as a Deckhand** (and a ShuckBot as fast as a RakeBot).
- **One Coordinator per beach.** Expensive, a powerful upgrade: sells the whole beach's crate and
  speeds up all crew.
- **The player can dump their bucket into a Dock Bin** for the shuckers on that beach.
- **PERFECT streaks shuck several oysters at once** (x5 → 2 per crack ... x1000 → 128), never more
  than you carry. Shucking has satisfying feedback (sparks, glint, banner, streak track).
- **Tabbing out does NOT pause.** The day clock and the crew keep running; the mouse is released.
- **No offline earnings any more**: the clock only runs while you play. A saved mid-day resumes.
- **Save slots:** Continue / Load Save / New Game from the title screen. New Game never overwrites.

Working style:
- Don't spin on something broken for long: move on and report it at the end.
- Commit only when the user asks. **Never add a Co-Authored-By line or any AI attribution** to
  commits or PRs (the user's Claude settings also turn attribution off).
- Git has no identity configured on this machine. Commits use
  `git -c user.name="SHUCK builder" -c user.email="shuck@example.invalid" commit ...`, matching the
  existing history. Remote: `origin` on GitHub, default branch `main`.

## Environment

- **Godot 4.7.2**, Windows. Use the console exe (prints output; required for headless):
  `C:/Users/gbart/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`
  (`Godot_v4.7.2-stable_win64.exe` is a **folder** containing both exes.)
- No Python on this machine. Use bash/sed/perl for scripted edits. For multi-line perl edits, put
  the script in a file (`perl -0pi script.pl file`); long one-liners with quotes break in Git Bash.
- Shell: Git Bash (POSIX) and PowerShell both available.

```sh
G="/c/Users/gbart/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --import --path .                 # must be silent (no errors/warnings)
"$G" --headless --path . --script tests/smoke.gd > tests/out/smoke.log 2>&1   # expect PASS
"$G" --headless --path . -- --integration > tests/out/integ.log 2>&1          # expect PASS (count varies with dice)
"$G" --path .                                     # play (opens on the title screen)
```

- After adding or renaming a `class_name`, delete `.godot/global_script_class_cache.cfg` and
  re-import. Otherwise you get "Could not resolve class".
- Warnings are errors in this project (e.g. a `:=` that infers Variant fails to parse). A parse error
  in one script makes `main.gd` fail to load, and the integration log fills with unrelated
  "Nil" errors: look for the first `Parse Error` line.
- Headless shutdown prints harmless noise ("BUG: Unreferenced static string", RID leaks). Grep for
  `FAIL|PASS|SCRIPT ERROR` instead.
- Don't pipe a long Godot run into `tail`/`grep` directly under a timeout: the pipe hides a hang.
  Redirect to `tests/out/*.log` (gitignored) and grep afterwards.
- The pacing bot runs six seeded campaigns. See `docs/RELEASE.md` for packaging and verification.
- **Screenshots** (real rendering, opens a window briefly):
  `"$G" --path . --resolution 1600x900 -- --fresh --demo --shot=C:/Users/gbart/shuck/tests/out/x.png`,
  then view the PNG. A normal launch shows the title screen; **any dev flag below starts an unsaved
  session straight in the game.** Flags (after `--`):
  - `--fresh`: no save load/write; settings not persisted. Dev sessions skip dawn and start working.
  - `--dawn`: stay at dawn (first Boathouse, or use `--demo --dawn` for crew placement). `--boathouse`: returning save with scrip. `--report` (+ `--knees`): sample nightfall.
  - `--gamble=dice|war`: sit at Old Gus's table and play one round (use `--shot-delay=4.5`).
  - `--demo`: mid-game state (4 beaches, crew, cash), skips the tutorial. Add `--late` for 7 beaches, six crew types, four hazards and a trillion-dollar balance. Use `--demo --late --report` (optionally `--knees` or `--payoff`) for a full late-game receipt.
  - `--at-bench`: stand at the zone-0 shuck bench.
  - `--look=x,z,yawDeg,pitchDeg`: place the camera. Yaw 0 faces −Z (the sea), 180 faces the yard.
    Booths no longer open menus; use `--stall=` to step up to one.
  - `--shot=path.png`, `--shot-delay=N`: capture after N s (default 3; ~10 lets crew walk).
  - `--pad`: show controller prompts. `--walk` (with `--dawn`): leave the clipboard and walk the stalls; `--stall=shop|crew|pets|reshell`: step up to one. `--nohud`. `--ledger`: hold Tab just before the capture. `--notice`: post a sample banner first.
  - `--perfect`: land six PERFECT stabs just before the capture (reaches the x5 tier; use with `--at-bench`).
  - `--menu=map`, `--pause --pause-page=main|howto|controls|settings`.
  - `--title` (+ `--title-page=load|settings`): screenshot the title screen.
  - `--integration`: run `tests/integration_runner.gd` (implies a fresh, non-persisting run).

## Architecture (all code; the only scene is `scenes/Main.tscn` → `scripts/game/main.gd`)

Autoloads (order matters; defined in `project.godot`): **Settings → PadCursor → Sfx → Game**.
`project.godot` has **no `[input]` section**: `Settings` creates every action at runtime.

| File | Role |
| --- | --- |
| `scripts/sim/catalog.gd` (`Catalog`) | **All balance numbers**: `ZONES` (8: value, hp, gate + art palette), `UPGRADES`, `CREW` (incl. robots; an entry may set `slots`), slot, training and Coordinator constants, `STREAK_TIERS`, `RANKS`, `PETS`, `RARITIES`, `CLAMS`, `EVENTS`, cost/effect formulas. `ZONE_WIDTH = 44`. |
| `scripts/sim/empire.gd` (`Empire`) | Economy as a plain RefCounted: bag, `shuck_hit(perfect)`, `sell()`, `hire/train`, `unit_rate`, per-beach outposts, `assignment()` / `slots()` / `free_slots()`, `deposit_bin(zone)`, crew pipeline in `tick(dt)`, events, pets, `next_goal()`. Run: `day, phase` ("prep" dawn / "work" / "over" / "won"), `at_boathouse()` vs `between_days()`, `start_day()`, `end_day()` → report dict, `debt_due()/debt_short()`, `pay_loan()`, `new_run()`, `retire_run()`. `_bank_scrip` settles once (not on viewing a report); `run_scrip` is a tally only. Shenanigans: `hazards`, `roll_hazards()`, `hazard_mult()`, `zone_value()`, `flooded()`, `pay_hazard()`. Placement: `alloc`, `alloc_move/alloc_reset/idle`. `to_dict/from_dict` (`SAVE_VERSION = 4`; v2/v3 keep existing equipment permanently). |
| `scripts/sim/num.gd` (`Num`) | `short/cash/rate/duration` big-number formatting (K, M, B, T, Qa…). |
| `scripts/game/game_state.gd` (autoload **Game**) | Owns `Game.empire` and the session: `in_session` (false = title screen), `active_slot`, `continue_latest() / load_slot(n) / new_game() / delete_slot(n) / end_session()`, autosave 20 s, play time. Ticks only during unpaused work; calls `end_day` and emits `day_ended(report)`. `choose_charter / start_day / new_run / retire_run / pay_loan / pay_hazard / alloc_move / alloc_reset / force_end_day`. Dev flags make an unsaved session. Signals `changed, toast, banner, sold, pet_hatched, zone_unlocked, day_started, day_ended, run_reset`. **UI/world call the `Game.*` wrappers** (`buy_upgrade, hire, train, deposit_bin, buy_lab, buy_factory, unlock_zone, reshell, hatch, toggle_pet, equip_best, fuse, do_sell`) for feedback and immediate permanent saves. |
| `scripts/game/save_store.gd` (`SaveStore`) | Save-slot files: `user://saves/slot_N.json` = `{meta, empire}`. List (most recent first), latest, next_free, read/write/delete. `migrate_legacy()` moves the pre-slot `user://shuck_sim.json` into slot 1 once (kept as `.bak`). Pure file logic; the smoke test drives it in `user://smoke_saves`. |
| `scripts/game/pad_cursor.gd` (autoload **PadCursor**) | Gamepad drives every mouse-built screen: while the mouse is free a stick (or D-pad) moves the pointer, A clicks, B = Esc, right stick scrolls; Start = Esc everywhere. Synthesized events use `device = PadCursor.SYNTH`. `suspended` while the Controls page captures a binding. |
| `scripts/game/settings.gd` (autoload **Settings**) | Key and pad bindings (`ACTIONS`, `DEFAULTS`, encoded `"k:<physical keycode>"` / `"m:<mouse button>"` / `"j:<joy button>"` / `"a:<axis>:<±1>"`; fixed `FIXED` look/cursor actions; pad defaults LS move, RS look, RT rake/stab/buy/train, A jump, X use (step up / step back), L3 sprint, D-pad ↑ map, View ledger, Y end day (or start it at dawn), Start pause). `pad_active` follows the last device touched and `key()` names that device's button; `pad_family` ("xbox"/"ps", from the pad's name) picks names and art; `glyph(action)`, `glyph_of(code)`, `glyph_for_name(name)`, `pause_key()`, `back_key()`. Old saves get pad defaults appended, `rebind()` (steals the key from its previous owner), `reset_bindings()`, `key/keys(action)` labels, options (sensitivity, fov, invert_y, head_bob, volume, fullscreen, vsync), tutorial progress. File `user://settings.json` (shared by all save slots). Esc is fixed. |
| `scripts/game/sfx.gd` (autoload **Sfx**) | Procedural sounds: `Sfx.play(id, db, pitch)`. ids: tick tock click crack plink thud stamp gull beep coin money fail splash drill door pop stab perfect fanfare swing, plus Old Gus's grunts `gus_*`. |
| `scripts/game/main.gd` | Builds the world, avatar, CrewYard, HUD. No session → `_enter_title()`: `TitleMenu` over a slow camera pan, HUD and hands hidden; picking a save reloads the scene into play. Menus (`open_menu/close_menu`), pause (`open_pause` builds the menu deferred, then pauses; `close_pause`), Esc handling, focus loss (`avatar.release_focus_state()`, no pause), gate removal, `_rebuild()` on run reset, `WorldBuilder.blend_atmosphere`, dev flags, `_demo_state`. |
| `scripts/game/avatar.gd` (`Avatar`) | First-person CharacterBody3D: mouse look, movement, sprint, jump. `seated` (counter or Gus's table: look and point, no walking), `counter` + `step_up/step_back`, signal `leave_table`; raking and shucking wait for the work phase at dawn. Crosshair ray (layer 2) → `hovered`. `act()`: gate buy / shuck at a bench / dump the bucket at a Dock Bin / rake. `use()` (E). Nearest `Station` → `station` (auto-sells on sell docks; at a stall, use steps up to the counter). Tide Magnet, pets. Shucking feedback the HUD reads: `perfect_streak`, `perfect_flash`, `miss_flash`, `shake`, `fov_kick`. `focus_lost` after alt-tab. Tutorial reads `look_total`, `walked`, signal `jumped`. |
| `scripts/game/hands_view.gd` (`HandsView`) | First-person hands in their own SubViewport: rake or knife, held oyster, the oyster bucket in the off hand (`set_bucket(fill, on)`, fills and bumps as you rake), `do_swing`, `do_stab(perfect)` (jab / twist-pry / wiggle), `aim(meter, hot, on)` (knife drifts with the meter), `set_shuck_progress` (lid creeps open), gold glint light, sway + bob. |
| `scripts/world/world_builder.gd` (`WorldBuilder`) | Static builder: sky + fog, 8 zones along +X (ground, mudflat, tideline posts, `OysterBed`, shuck shack + `Station "bench"`, sell dock + `Station "sell"`, name board, decor, lamps, rope gate + `Station "gate"`), boardwalk with a rail gap per beach, HQ booths in zone 0 (`shop` TACKLE & TOOLS, `crew` HIRING HALL, `pets` CLAM HATCHERY, `reshell` PEARL MERCHANT), and a crew outpost on every beach (`_crew_yard`: Dock Bin + `Station "bin"`, Meat Crate, crew bench, market cart → `refs.yards[i]`). Helpers: `zone_x/zone_spawn/zone_at`, `sign_text`, `board`, `lamp`, `blend_atmosphere`. |
| `scripts/world/crew_yard.gd` (`CrewYard`) | Visual-only crew (`CrewNpc`) per beach, following `Empire.assignment()` (capped by `MAX_SHOWN` per beach), plus each outpost's bin/crate labels. Job loops: deckhand rakes the flats → carries → dumps in the bin; shucker fetches → shucks at the bench → drops meat in the crate (idles when the bin is empty); coordinator hauls crates to the market cart; drones fly arcs to sea; bots stand at the bench. Smooth steering (turn rate, accel, arrive), separation, soft `OBSTACLES`, routes through the rail gap (`GAP_X`) and along the boardwalk (`WALK_Z`) between beaches, `move_to_zone` for reassignments, `shown_at(id, zone)` for tests. Production lives in `Empire.tick`. |
| `scripts/world/oyster_bed.gd` / `oyster_pickup.gd` | Beds respawn oysters (3.5 s; Frenzy ×8). `OysterPickup` is an Area3D on layer 2, group `"oysters"`, with hp and `hit(dmg)`. |
| `scripts/world/station.gd` (`Station`) | Group `"stations"`. `kind` (bench/sell/bin/shop/crew/pets/reshell/gate/gamble), `zone_i`, `radius`, `near(pos)` (gates check only \|dx\|), `tooltip()`. |
| `scripts/world/figures.gd` | Blocky person/robot/drone/pet models. Limbs are named pivots (`ArmL/ArmR/LegL/LegR/Head`, rake child `Rake`). **Positive arm `rotation.x` swings forward.** |
| `scripts/world/mesh_factory.gd` | Primitives: box/sphere/cylinder/shell/oyster (lid pivot `Lid`)/knife/hand/gull/crab/crate/pearl. Keep the `shell_mesh` outward-normal logic (the old dome was degenerate and back-lit). |
| `scripts/world/fx.gd` | `float_text`, `burst`, `chips`, `sparks`, `fly_to`, `ring` (tween-based, self-freeing). |
| `scripts/ui/ui_kit.gd` (`UiKit`) | "Dock paperwork" kit. Surfaces are objects from the pier, nine-patched from `art/ui/*.svg`: `panel()` = chalkboard in a wood frame (chalk-coloured text), `paper()` / `kraft()` (INK text), `tin_box()` (HUD money sign), `box(name, margins, padding)`. Buttons are tags (`paint`: GREEN → navy, RED → rust, else kraft); `tab_style` = paper index tabs. Fonts: Lilita One (`sign_font`, `title`) for headings, primary values and world signs; DM Sans for body and prompts, bold for actions and captions. Use `XS` (15) captions, `S` (20) body/actions, `M` (30) headings/values, `L` (52) titles/hero figures. `WORLD` is a shared Label3D raster resolution; fit signs via `pixel_size`. `stamp()` + `thump()` rubber stamps, `glyph_icon/input_icon/name_icon` and `Hint` (text with `[button]` tokens rendered as real controller art from `art/pad/xbox|ps/*.svg`, or key tiles on keyboard), `drop_in()` for sheets landing. **Reserved colour:** gold = money (`GOLD` on slate, `MONEY_INK` on paper), red = the shark (`RED`/`RUST`). Copy is sentence case. **Use `UiKit.anchor` for anchored controls.** |
| `scripts/ui/hud.gd` (`Hud`) | Bottom-left "off-hand" cluster: a brass `PocketWatch` (time left, rust dusk band, trembles when you're short) and a kraft IOU stub (cash in money ink, tonight's due + bar, `end_hint`), beside the 3D bucket; `belt` = small turning 3D oyster/meat models (`_model_icon`, own SubViewport; they spin when the count rises) with counts and a bucket-fullness bar (`bag_bar`) in the bottom-right corner while carrying. Chalk prompt is a `UiKit.Hint` (bracketed button names become controller art or key tiles) with a bearing arrow; announcements on a paper slip at the top (`push_toast`, two-part `show_banner`); Tab = pocket notebook ledger (`ledger_text()` for tests); `tip` = paper card pinned (with a thread) above the `ShopItem` under the crosshair; at dawn (`_dawn_view`) the clock waits, hold end_day to start the day, Tab reopens the IOU; the shuck gauge is a framed slate with a painted gold band. Owns `tutorial`. |
| `scripts/ui/dawn_screen.gd` (`DawnScreen`) | First morning = Boathouse, charter choice and bank. Later dawns = IOU, hazards, kitchen order, loan pay, crew placement, gate and retirement. **Walk the stalls** (signal `walk` → main `walk_dock`) and launch/start day. Shopping happens at the counters. |
| `scripts/sim/gamble.gd` (`Gamble`) + `gamble_game.gd` (`GambleGame`), `craps_game.gd` (`CrapsGame`), `war_game.gd` (`WarGame`) | Old Gus's games (Shoot Dice, War, Blackjack: `blackjack_game.gd` `BlackjackGame`, Gus stands on 17, naturals pay 3:2, double down; `start/hit` take fixed cards for tests), rules only. A game returns `{ok, msg, delta, done, ...}` from `act(action, rng)`; money settles through `Empire.gamble_settle`. `busy` = round in progress (leaving forfeits: craps loses the bet, a War tie surrenders half). **Add a game:** extend `GambleGame`, add it to `Gamble.GAMES` + `Gamble.make`, and teach `GambleUI._show` and `GambleTable` how to show it. Quips in `Gamble.QUIPS`. |
| `scripts/world/gamble_table.gd` (`GambleTable`) | The table at HQ (zone 0, x 21.5 z 13, `refs.gamble`, `Station "gamble"`): seated grumpy Gus (beard, brows, pipe, sou'wester; `react(player_won)`), felt, lamp, sign. `roll_dice(values)` throws two pip dice that land showing those faces (`_face_up`, `face_showing` for tests); `deal_card(card, "player"/"dealer"/"burn", slot, face_up, delay)` flies a card off the deck and flips it. Suits are little primitive shapes (the font has no suit glyphs). |
| `scripts/ui/gamble_ui.gd` (`GambleUI`) | Rules/bet controller for Old Gus's table, kept **invisible**: you play by picking things off the felt (`Counter.stock_table`: dice cup, War deck, blackjack card shoe, four chip stacks, and two action plaques `act_1/act_2` for the hand's other choices: Stand, Double down, Surrender, Go to war). `pick_game/set_share/play(action)/leave()`; `play` settles before animating; `last` = last result. main `open_gamble` seats you (`avatar.seated`, mouse captured, hands hidden, `Hud.minimal`), sets `Counter.table`; the stake and the hand state (`main._table_note`: totals, point, War tie) are chalked on a little slate standing on the felt (`GambleTable.set_stake`). Gus doesn't talk: `GambleUI._gus(kind)` plays a synthesized grunt (`Sfx` ids `gus_hmph/hmm/laugh/bah/tsk/grumble`, built by `Sfx._voice`, each normalised to the same peak) and `GambleTable.mutter()` nods his head. Use / Esc leaves. Nightfall forfeits an open round (`Game.day_ending`). |
| `scripts/ui/day_report.gd` (`DayReport`) | Nightfall IOU slip: outcome and stamp first. Show breakdown reveals cash and scrip details without settling again. Click or Space skips; signal `continued`. Shown by main `show_report`. |
| `scripts/ui/menu_ui.gd` (`MenuUI`) | Only the Map now (travel between open beaches, `menu_map`). `main.open_menu` ignores any tab but `map`/`gamble`. The old shop/crew/pets/re-shell tabs still exist in code but are unreachable. |
| `scripts/world/shop_item.gd` (`ShopItem`) + `scripts/world/counter.gd` (`Counter`) | Diegetic shopping. `Counter.stock(hut, kind, refs)` puts real goods on each HQ counter (tools, crew figurines + contracts, Robotics Lab blueprint, clams + pet cushion, Golden Shell) with kraft price placards; `refs.shop_items` / `refs.table_items`. A `ShopItem` is a layer-2 Area3D with `info()` (title, sub, lines, price, can, act, alt, note) and `press(alt)`; it's pickable only while you've **stepped up** to its stall (`Avatar.step_up/step_back`, `avatar.counter`) or are seated at Gus's table. Interact buys once at the Boathouse, repeats every 0.3 s for hires. Booth Stations have `collision_layer = 0` so the goods are what you point at. |
| `scripts/ui/title_menu.gd` (`TitleMenu`) | Main menu: Continue · Load Save (slot list, two-click delete) · New Game (next free slot, restarts the tutorial) · Settings · Quit. Signals `started, quit_requested`. |
| `scripts/ui/pause_menu.gd` (`PauseMenu`) | `PROCESS_MODE_ALWAYS`. Pages main / howto / controls (a "Showing" dropdown of keyboard & mouse plus each connected pad, `device_view` "kb"/"pad"; only that device's bindings are listed and captured; Esc/Start cancels) / settings. Signals `resumed, quit_requested, main_menu_requested, tutorial_replay, tutorial_skip`. |
| `scripts/ui/settings_page.gd` (`SettingsPage`) | Settings rows shared by the title and pause menus: Audio (master volume), Video (fullscreen, VSync, FOV, head bob), Mouse (sensitivity, invert Y). On/Off pills, because stock CheckBoxes are invisible on dark panels. Independent music/surf/effects, resolution scale, MSAA and frame limit. |
| `scripts/ui/tutorial.gd` (`Tutorial`) | Six contextual hints that advance on player actions; text uses the current bindings. Progress lives in Settings. `restart()/skip()`. |
| `tests/smoke.gd` | Headless economy tests, permanent progression, saves and slots, plus the multi-run **pacing bot**. |
| `tests/integration_runner.gd` | Run via `-- --integration`. Drives the real game: walking, raking, shucking, selling, menus, gates, crew + Dock Bin + training + slots, pets, alt-tab, pause, rebinding, tutorial, run transitions, title menu. `tests/focus_probe.gd` is its helper for the focus-loss regression test. |
| `docs/legacy/` | The old shift/boss SPEC and DECISIONS, kept for reference only. Not current. |

**Physics layers:** 1 = world, 2 = clickable (oysters, stations), 3 (bit value 4) = player.
**Process modes:** main = ALWAYS; WorldRoot and the HUD CanvasLayer = PAUSABLE; pause and title layers = ALWAYS.
**Coordinates:** zone *i* spans x ∈ [44i, 44i+44]. Local layout (x relative to the zone's left edge):
mudflat z ≈ −11..−2 (sea is −Z), boardwalk z ≈ 0.4..3.6 (rail at z 0.35, gap at x 30.6–33.8), shuck
shack (14, 6), sell dock (24, 6), outpost: Dock Bin (33, 8), Meat Crate (39, 8), crew bench (36, 12.6),
market cart (41, 14). HQ booths at z ≈ 19–20 in zone 0. Spawn (x0+9.5, 2.5) facing −Z. Signs face −Z.

## Economy

| Thing | Rule (all in `catalog.gd` unless noted) |
| --- | --- |
| Beaches | value $2 / 8 / 30 / 110 / 420 / 1.6K / 6.5K / 28K per meat; oyster hp 4 / 8 / 14 / 24 / 40 / 65 / 105 / 170; gates $200 / 3K / 75K / 2M / 60M / 2B / 80B. Shucking takes hp × 1.5 (`Empire.shuck_hp_max`). |
| Rake / knife | damage `1 + 0.5·L·(1 + L/20)` (Lv 10: 8.5, Lv 40: 61). Cost 3 + 2L scrip. |
| Bucket | `6 + 3L + 0.5·L^1.5` (Lv 30: 178). Cost 3 + 2L scrip. |
| Other tools | Quality +15%/level, Sneakers +0.8 speed, Pearl Luck +1%, Tide Magnet radius 3 + 0.6L, Warehouse storage 60·1.55^L per beach. Prices = base + step × level in scrip. |
| Crew rates | Deckhand 0.35/s raked, Shucker 0.35/s shucked (equal on purpose), Coordinator 6/s sold, RakeBot = ShuckBot 8/s, Sell Drone 15/s. Hire costs ×1.27 (robots ×1.36). |
| Beach slots | People 4 + 2·zone per type, robots 2 + zone; Coordinators exactly 1 (`"slots": 1`). `assignment()` uses your dawn placement, otherwise fills the best beach first, then down the coast. |
| Loan shark | Day = 240 s. Day 1 $107, then ×1.32 through day 7, ×1.76 through 25, ×1.46 through 40, ×1.25 after. Floor: 50% of best sales day. Deliver 40 hand-shucked meat for half the payment as a tip. Each five PERFECT hits rallies crew +50% for 30s. Hold-to-skip (`Empire.fast_forward`) runs the crew in 1 s ticks. Trouble from day 2: 50% + 5%/day (max 98%), up to 1 / 2 / 3 / 4 at once (days <6 / <14 / <22 / later). Strike / rust fix = 25% of base payment (free with Dry dock). Gulls take 2% of each crate per second; hangover = crew 40% for first third; wedding = payment ×1.35. |
| Coordinators | Base $6,000, ×3.5 each. Each gives ALL crew +50% speed (`COORDINATOR_BOOST`). |
| Training | +25% speed per level, 5 (10 robots) + 3L scrip, max 40. Lab 90 scrip; factory doubles robots per level, max 6. |
| Crew pipeline | Per beach (`Empire.tick`): catch → its Dock Bin → shuck → its Meat Crate → sell, at that beach's value. The bin tracks value, so a bucket dumped from a better beach keeps its worth. Your sell dock empties every crate. Only runs during the "work" phase (no offline progress). |
| PERFECT streak | `Empire.perfect_streak` (saved). x5 → 2 per crack, x10 → 4, x50 → 8, x100 → 16, x200 → 32, x500 → 64, x1000 → 128 (`STREAK_TIERS`), capped by what you carry. Pearl rolls capped at 8 per crack. A miss resets it. |
| `cash_mult` | quality × (1 + 0.5·shells) × pet_mult × (2 during Golden Tide). |
| Scrip | Sales +3, kitchen +2 even on a loss. Paid +3 and +2 per additional beach. Win +100. `Game.reshell` buys a Golden Shell for 60 × (shells + 1) scrip without resetting. |

**Pacing**: six deterministic saves with 1.35 timed stabs/s, 78% or 84% accuracy, walking, permanent upgrades and saving for payoff. First run should lose with spendable scrip; each campaign must reach Golden Atoll and win over multiple runs. See `tests/smoke.gd` and `docs/RELEASE.md`.

## Gotchas learned the hard way

- **Never add nodes from `_notification`.** Focus notifications are propagated down the whole tree and
  `add_child()` fails during that ("Parent node is busy setting up children"). The old pause-on-alt-tab
  paused the world, then failed to add the menu: the game froze with no menu and no input. Test with
  `get_tree().root.propagate_notification(...)`, not `node.notification(...)`. Real-window repro:
  launch the non-console exe with `--log-file` and minimize/restore it via user32 `ShowWindow` (the
  console exe is a wrapper, so its window handle is not the game's).
- Several workers sent to the *same* final waypoint never arrive (separation pushes them apart). Keep
  shared points pass-through, and keep the stuck-arrival fallback in `CrewNpc._walk`.
- `queue_free()` inside a `while child_count > n` loop never terminates. Call `remove_child` first.
- Sed chains on numbers can corrupt other numbers (`"gate": 100.0000.0`). Grep the results after
  bulk edits. Sed replacements containing `\U` (e.g. a Windows path) uppercase the rest of the line.
- `:=` on Dictionary/Array element access fails type inference. Use `var x: float = ...` or `str()/float()`.
- Label3D defaults to double-sided; `billboard` is not used for world signs (painted boards).
- Headless walking covers less distance per frame. Keep movement-test thresholds loose.
- `--script` runs (the smoke test) still load the autoloads, so `Game._ready` runs there too.

## Status / open items

- Not hand-playtested with a real mouse yet (verified by tests, screenshots and a real-window
  alt-tab repro). Alt-tab is verified windowed only, not fullscreen.
- Loan shark balance is tuned against the bot only.
- Gambling is not part of the pacing bot. Bets are capped at today's haul, so it can swing a day
  but can't be farmed past what you earned.
- Check crew hazard animations and dusk lighting on the target hardware.
- Each beach shows at most `MAX_SHOWN` workers per type; real counts are in the CREW menu and HUD.
- Settings (keys, volume, video) are global, not per save slot.
- Possible follow-ups: more pet models/animations, Steam Input glyphs, Steam partner testing.
- Controller support is verified by tests and screenshots only, not with a physical pad yet.
- Removed for good: co-op/netcode, badges, cosmetics, relics, chaos, tickets, bosses, shifts. (The old
  "tides" system is gone; King Tide is a new, unrelated shenanigan.)
