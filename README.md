# SHUCK Simulator

*Rake oysters. Shuck oysters. Sell oysters. Hire robots to do it for you.*

A number-go-up oyster simulator (the Roblox "simulator" loop) played in first person, in SHUCK's original
low-poly, foggy, dusk-lit pier style.
You start as a **Lowly Fisherman** with a rake and a red bucket on a muddy beach, and you work your
way up to an automated coastal empire run by deckhands, coordinators, ShuckBots and Sell Drones, with
a Golden Lobster floating behind your head.

Godot 4.7.2. Everything is primitives + code: no downloaded assets, procedural sound.

## One save, many runs

You owe the shark **$1 trillion**. Each workday lasts four minutes. At night he collects the higher of a rising minimum or 50% of your best sales day. A missed payment ends the attempt. Clear the balance to win.

- **Boathouse, before a run:** Choose one free charter. Oyster bar gives +35% on hand sales, Union card discounts hires by 20%, and Dry dock covers strikes and rust repairs. Walk the stalls to spend **scrip** on permanent tools, training, robotics or Golden Shells, and **pearls** on pets. Starting day one locks those choices.
- **Between days:** Spend **cash** on hires, gates, problem-solving or the loan. Place your crew on the clipboard. If you want to try a different build, confirm **Retire run** at dawn. Cash, workers and gates reset, but your equipment, training, automation research, pets, shells, scrip, pearls and records stay in this slot.
- **At nightfall:** Earn 3 scrip for making a sale and 2 for filling the kitchen order, even if you lose. Pay the shark for another 3 plus 2 per extra beach. Clearing the loan earns 100 more. One sale on a losing first day buys a first tool upgrade.

## The loop

1. **Catch.** Click oysters in the tidal beds to rake them loose (or hold the mouse button to keep raking). They fly into your bucket.
2. **Shuck.** Stand at a **SHUCK** bench and click to stab. A needle sweeps a meter. Click in the **gold** band for a **PERFECT** (triple damage, double meat, double pearl chance). String PERFECTs together for a streak: at x5 two oysters crack at once, at x10 four, all the way to 128 at x1000.
3. **Sell.** Walk onto a **SELL** dock. Your meat *and* everything in the crew's Meat Crate turns into cash.
4. **Cover tonight.** Deliver 40 hand-shucked meat for a tip worth half the payment. A streak of five PERFECT hits rallies your crew for 30 seconds.
5. **Expand.** Buy open the gates along the coast. Each zone has a fancier oyster worth a lot more:
   Muddy Shallows → Rocky Point → Kelp Forest → Coral Reef → Neon Lagoon → Volcano Vent → Abyssal Trench → Golden Atoll.
6. **Automate.** At the Hiring Hall, hire **Deckhands** (rake into their beach's Dock Bin), **Shuckers**
   (Dock Bin → Meat Crate, exactly as fast as a Deckhand rakes) and one **Coordinator** per beach (sells
   that beach's whole crate and speeds up every worker by 50%). Every beach has its own crew outpost with
   a few slots per worker type; hires fill the best beach first unless placed manually. You can dump
   your own bucket into a Dock Bin too. Crew work only while the day clock runs.
7. **Prepare the next run.** At the Boathouse, use the Hiring Hall figurines to train future workers
   or install firmware. The Robotics Lab unlocks robot hires; each Mega-Factory level doubles robot output.
   Visit Tackle & Tools for gear and storage, the Pearl Merchant for Golden Shells (+50% sales each),
   and the Clam Hatchery for companions. Equip up to three pets and fuse duplicates into a higher rarity.

Random events roll every few minutes: **Golden Tide** (x2 cash), **Pearl Storm** (x5 pearls),
**Oyster Frenzy** (instant regrowth) and **Crew Coffee Break** (crew x3).

Rank titles follow all-time earnings: Lowly Fisherman, Mudlark, Deckhand, Head Shucker, Foreman, Harbourmaster,
Oyster Baron, Shellionaire, Oyster Emperor, Poseidon's Accountant.

## Controls

First person. Every binding below is the default; rebind any of them in **Esc → Controls**
(saved to `user://settings.json`).

| Action | Default |
| --- | --- |
| Look | Mouse |
| Walk | WASD / arrow keys |
| Sprint | Shift |
| Jump | Space |
| Rake / stab / buy at a counter | Left mouse |
| Step up to a booth / step back / open gate | E |
| Map / ledger or dawn clipboard | M / Tab |
| Launch or start day / finish early when covered | Hold N |
| Pause (How to play, Controls, Settings, tutorial, quit) | Esc (fixed) |

The game opens on a title screen: **Continue**, **Load Save**, **New Game** (a new save slot, never
overwriting one), **Settings** and **Quit**. A tutorial runs when you start a new game and names
whatever keys you have bound; skip or replay it from the pause menu. Settings: volume, fullscreen,
VSync, FOV, head bob, mouse sensitivity, invert Y.
Tabbing out does not pause: the day clock and your crew keep running, and a click takes control again.
Once tonight's payment is covered, hold N to call it a day. During the day, Old Gus at HQ will
shoot dice or play War or Blackjack for up to all of today's haul.

## Look

Each zone uses one of the original pier palettes (dusk, overcast, kelp, violet, teal, ember, night,
gold dawn); sky, fog and sunlight cross-fade as you walk the boardwalk between zones. Hands render in
their own viewport (rake on the flats, knife at the bench, the oyster you're working on in the off hand).

## Run

```sh
GODOT="C:/Users/gbart/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --path .
```

Saves live in `user://saves/slot_N.json` and autosave every 20 s and whenever a menu closes. The older
single save (`user://shuck_sim.json`) moves into slot 1 automatically. Shift-era saves (`user://save.json`)
are ignored.

Developer flags (after `--`) skip the title screen and start an unsaved session: `--fresh`, `--demo`
(mid-game state), `--boathouse`, `--dawn`, `--pause` + `--pause-page=controls`, `--at-bench`, `--look=x,z,yaw,pitch`,
`--shot=path.png` (+ `--shot-delay=N`, `--perfect`), and `--title` (+ `--title-page=load`) to capture the
title screen. AGENTS.md has the full list.

## Tests

```sh
"$GODOT" --headless --import --path .
"$GODOT" --headless --path . --script tests/smoke.gd     # economy rules + a simulated player for pacing
"$GODOT" --headless --path . -- --integration             # drives the real game, stalls and run transitions
```

`tests/smoke.gd` simulates six seeded saves from first loss through payoff, spending only earned rewards.

## Layout

```text
scripts/sim/catalog.gd       every number: zones, upgrades, crew, robots, pets, ranks, events
scripts/sim/empire.gd        the whole economy as one plain object (no nodes): testable headless
scripts/sim/num.gd           1.23K / 4.56M / 7.89B formatting
scripts/game/game_state.gd   autoload "Game": owns the Empire, save slots/autosave, the day cycle, signals
scripts/game/save_store.gd   save-slot files (list, load, write, delete, migrate the old save)
scripts/game/main.gd         builds the world, avatar, HUD, menus
scripts/game/avatar.gd       first-person fisherman: look, move, rake, shuck, sell, pets
scripts/game/hands_view.gd   first-person hands (own viewport): rake, knife, held oyster
scripts/game/settings.gd     autoload "Settings": key bindings, mouse/video/volume, tutorial progress
scripts/world/               coast builder, oyster beds, stations, crew yard, figures, FX
scripts/ui/                  HUD, tabbed menu, title screen, pause menu (rebinding, settings), tutorial
docs/legacy/                 the original shift/boss-based SPEC and DECISIONS, kept for reference
```

Balance lives entirely in `scripts/sim/catalog.gd`.
