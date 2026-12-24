# Milsim Boot Camp (design; place decided, nothing built)

**Decided by the user, 2026-12-23:** "We build our own map it needs to be a high quality AAA feel like a real military boot camp training area".
So approach B. The recommendation for A below is history. The proof comes first: a bare level of ours that loads in GAMMA.


The user, 2026-12-23: "One thing I think we should add for later is a feature that Squad has that I really like, is their training
grounds. It's almost like a boot camp. Ours should just be called Zone, or actually Milsim Boot Camp. And I think that we should take
a deep look at the layout of Squad's training area. We need a firing range and tutorials for each system, something that plays through
like an actual tutorial, stuff that's hands-on, and drills so you can learn everything. You should also be able to access it from the
menu, the main menu and the pause menu, in case you need to test systems or learn new things. I think we do need a testing map. The
firing range should go out to 1 kilometer away."

## Proof, 2026-12-23: a level of ours runs in GAMMA

`tools/camp/camp.py` builds the geometry in Blender (85,000 faces, 1100 pines, about 20 s) and `tools/camp/pack.py` writes walk map, game graph
and spawn file. Started with `-start server(zm_bootcamp/single/alife/new) client(localhost)`: loads without a script error seen in the log's
last lines, player alive, walls and blocks at their places by ray, 79 to 91 FPS on the user's machine. All nine stations stand as a block-out.

Learned: the level needs one light marked as sun (type 3); textures take their name from the Blender node; vertex light with the share of open sky
in "Hemi" gives soft shade without light maps; a new game writes "player - autosave", which overwrote the user's file of that name once (put back
from a backup taken just before). The camp must never do that: own player name and no saving. 

Third and fourth pass: own signs (`signs.py`), gate, lane and distance boards, window frames, barriers, tyres, wire. The range has three sectors
(25-100, 100-300, 400-1000 m) because one row of berms hid everything behind it; now every one of the 67 targets is in sight from the line, checked by
ray, 1000 m included. Four soldiers put there by script stand, live and walk on our walk map.
Not tried yet: the menus, the way back, how the mod's own systems run there, enemies and companions with orders, night. Known faults: the fence is
a lattice, not chain link; the ground shows its tiling from above and has hard edges.

## Quality plan (the user: "high quality AAA feel like a real military boot camp training area")

1. Ground: soft edges between gravel, asphalt and grass, tyre tracks, ditches, puddles; real grass blades.
2. Buildings: real thickness, frames, gutters, doors, cables, lamps, bullet scars; rooms with things in them.
3. Range: falling steel and paper figures, number boards, sandbag rests, ammo tables, flags that move.
4. Life: vehicles, crates, signs with our own text, instructors, sounds, dusk and night light.
5. Every station compared with photos of real training areas before it counts as done.

## Goals

- A new player learns every system by doing it, in about 40 minutes, one short lesson at a time.
- Anybody can come back to one station to practise or to test a setting, from the main menu and from the pause menu.
- A firing range with targets out to 1000 m.
- Not goals: a story, multiplayer, new keys, changes to other mods. It must never harm the running save.

## What Squad does

Jensen's Range (1320 x 1320 m) is free practice: ranges for small arms, vehicles and explosives, boards that explain each item, a kill house that
can be reset, a city block for urban combat, a motor pool. Any side can be picked before loading. The guided infantry tutorial is separate: it
starts in a barracks tent, goes over an obstacle course to the radio and communications tent, then to vehicles and weapons.
Sources: squad.fandom.com/wiki/Jensen's_Range; previews of the tutorial, read as search summaries only. Not seen: Squad's own map picture
(the wiki refused it), and whether its tutorial teaches zeroing or medicine.

What we take: two ways to use one place (guided course and free practice), a board at each station, drills that reset. Nothing is copied.

## Layout

```
                                  N
   100     200      300        400        600            800           1000 m
 [LANE 1 pistol/zero]  [LANE 2 rifle] [------------ LANE 3 long range ------------]
    |                                         wind flags at 200, 500, 800
 +--+----------+-----------+------------+------------+
 | 3 RANGE     | 4 DEVICES | 5 SPOTTER  | 6 MOVERS   |     firing line, roofed
 +-------------+-----------+------------+------------+
        |                                     |
   [2 SCOPES bench]                      [7 SQUAD LANE] ---> [8 KILL HOUSE] (resets)
        |                                     |
   [1 BARRACKS: start, board, gear] ---- [9 AID POST: casualties, medic]
        |
   [EXIT board: next lesson, free practice, leave]
```

## Lessons

Each: one line of what it is for, the player does it, a check by the script, then a timed drill with a best time. Prompts use the dots on the
use key that the mod already has. The checks reuse the stages of `zm_dryrun`, which plays every system today.

| Station | Systems | The player does | Drill, passed when | Stage we have |
|---|---|---|---|---|
| 1 Barracks | F12, F13 | takes the gear, feels a magazine, puts on the ComTac | tells the heavier of two magazines | feel, hearing |
| 2 Scopes | F05 | turns a dial by hand, reads the reticle: 1 mark = 10 clicks | dials 1.4 up, 0.6 left without help | keys |
| 3 Range | F05 | shoots at 100 m, reads the hole, corrects | group on the zero in 6 shots | shots |
| 4 Devices | F06, F11 | lases, takes the wind, reads the Nomad, dials | hits at 400, 600, 800 m; then 1000 m | target, lase, kestrel, nomad, chain |
| 5 Spotter | F06, F11 | trues the Nomad on an impact, brings the wind to a call | hit after one correction | chain, kill |
| 6 Movers | F06, F11, F12 | measures a walker's speed, leads him; sees a barrel heat up | 2 of 5 walking targets at 300 m | chain, feel |
| 7 Squad lane | F07, F08, F09 | gets a contact report, orders suppression, moves under fire, tells friends by strobe | reaches the wall while the enemy stays down; no friend hit | contact, squad, suppression |
| 8 Kill house | F08, F12, F13 | clears rooms with targets, friends among them | time and hits, resets | new |
| 9 Aid post | F01, F02, F03, F04, F10 | is hit and treats the leg; drags a casualty, treats, revives; splints a limp | casualty in cover and up in 90 s | wound, downed, casualty |

## Approaches

**A. A stretch of an existing level, in a training game of its own (recommended).** Zaton (1134 x 1234 m), Darkscape (1176 x 1227), Escape (667 x
1182) and Marsh (1001 x 928) are long enough by their game graph. "Boot Camp" starts a new game with a mark on it; our script then puts the player,
gear, targets, boards and helpers at the site and keeps the Zone's own people away. For it: walking, medics and squads work, because the level has
its walk map; no tools or big download; safe with GAMMA. Against it: the place must be found; it looks like the Zone, not like a built camp.

**B. A map of our own with its own spawn file.** `start server(NAME/single/alife/new)` takes the spawn file's name, and the addon "Build 1844 tir 3
test map" ships a level this way. For it: exactly the layout above, a true camp. Against it: needs the level compilers, a game graph and a walk map
made for it; GAMMA's scripts expect the people and places of the real Zone, and that addon's author reports crashes with GAMMA from the first way
he tried. The Blender add-on here can export level geometry, which covers only a part. The largest and riskiest piece of work so far.

**C. Our geometry in the game's empty level `fake_start`.** The addon "Alternative fake_start level" does it. For it: small. Against it: that level has
a walk map for two spots only, so no walking companions, medics or enemies; every new game passes through it; it clashes with other mods.

Recommended: A now, with every position in one data file, so the same lessons can move to an own map (B) later if a prototype of B holds up in GAMMA.

## Art pass (done 2026-12-23)

Rule of the user: vanilla Anomaly textures only, by name, own ones only where absolutely necessary; the game's own grass. 50 of the camp's 52
textures were found in the vanilla archives. Own: the signs (our text) and the ground picture with its mask (this map's roads and paths).

- Models that are not part of the level are vanilla too and are placed by `zm_bootcamp.script`: BTR, GAZ-66, ZIL-131, two UAZ, KAMAZ, and the parked
  Mi-24 `veh_mi24_u_02` (the other Mi-24 models need their animation, without it their parts lie in the ground).
- Lights: the game's DX11 and DX12 renderers ignore lamps stored in a level, so the script lights them, only near the camera; masts from 20:00 to 6:00.
- `land.py` halves each colour channel by itself: Pillow multiplies colours with alpha, which is data in the mask, and the ground turned black.
- A mesh may have 65,535 vertices at most, hence parts of 8,000 faces.
- Seen in game, day and night, 60 to 80 frames per second: gate, square, firing line, barracks, motor pool, helipad, street, kill house, tents.
- Grass: the plant models are made by `land.py` and use three vanilla pictures by name (two reeds, one sedge), so a seasonal grass mod of the player recolours them too.
  The build no longer reads any other mod's file.

## Lessons, targets and menus (built and played 2026-12-23)

- **Targets:** 46 pop-ups from 100 to 1000 m (`tools/camp/make_target.py`: E-type silhouette, 49.5 x 101.6 cm, hinge driven like the game's doors), paper at
  25, 50 and 100 m. A hit drops one in about 0.3 s, it rises after 4 s; head and chest are told apart. Far plates move on screen only while they are
  drawn (through a scope); that is the engine saving work, the hinge itself always moves.
- **Lessons** (`zm_bootcamp_course.script`): 1 Scopes, 2 Firing range, 3 Devices; use key at the board, last step is a timed drill, best times in the
  option file. Played in game: 1 whole; 2 with real shots at the paper and bullets set on the pop-ups; 3 up to the wind, dialling and the hits only in the tests.
- **Menus** (`modxml_zm_bootcamp.script`, `zm_bootcamp_menu.script`): the button is added while the menu is read. Tried with real clicks: running game,
  camp, back in the same game with the same health, money and items; "player - autosave" and the settings unchanged. From the bare main menu: only the tests.
- Learned the hard way:
  - A spawn file in `spawns\\` is merged into every normal game by these Modded Exes, and then **no existing save loads**. It lies in `spawns\\zm_camp\\`.
  - The other way round the whole Zone is merged into the camp (34 levels). It costs loading time; nothing was seen to go wrong by it.
  - "load" from inside the camp ends the program; disconnect and start in one go too; so does switching the menu off from its own Update.
  - The option file drops spaces from values.
- `pack.py` writes everything itself now, the player's entry included; nothing is taken from the game's files.

The level, its spawn file and `mod_game_zm_bootcamp.ltx` are part of the repository.

**Open:** nothing.

## Lessons 4 to 9 (built and played 2026-12-23)

The numbers follow the boards in the camp: 4 Spotter, 5 Moving targets, 6 Squad lane, 7 Kill house, 8 Aid post, 9 Eyes and ears. Every step was
played in the game, by script and partly with real shots; not played: the drill of lesson 4, the last hit of the drill of lesson 5.

- **People** (`zm_bootcamp_people.script`): one soldier joins as companion (spotter, squad mate, casualty, medic) and leaves with the lesson. The player
  belongs to the army in the camp. In the squad lane weapons only mark: hits are taken back, a foe who was hit raises his hands and leaves.
- **Targets on a rail** at 150 and 250 m, 1.4 m/s (`zm_camp_mover.ogf`); the Vector 21's wide beam now finds the steel targets of the camp too.
- **Kill house:** nine places for foes (white), four for friends (green); each drill picks five and two.
- Learned the hard way:
  - A companion follows only when his squad is in `axr_companions.companion_squads`.
  - The game's slider joint always runs along the model's Z, and a sliding body falls asleep unless its motor is set again and again.
  - `alife_release` does not remove a stalker without a squad.
  - GAMMA's `grok_bo` takes health in `npc_on_before_hit` by itself; the order of callbacks is random, so its function is wrapped.
  - A waiting companion turns away by habit; only `set_sight` in every step keeps his eyes on the street.
  - `zm_core.set_actor_downed(true)` alone kills: the time left is 0. Lessons use `zm_f01_downed.player_down()`.

**Bullet drag (decided 2026-12-23):** realistic for the whole game, `air_resistance_k = 0.3` in `mod_system_zm_ballistics.ltx`, NPCs included. With the base game's 1
a rifle bullet died at 510 to 710 m. The long drill picks 800, 900 and 1000 m by itself.
Checked in the camp: crouched and braced, an M24 hit the 1000 m plate.

**The range is mown:** in front of the line only plants under 0.65 m stand (`land.py`); taller grass hid the plates from 300 m on.

## Getting in and out

- Main menu: a "Boot Camp" entry starts the training game.
- Pause menu: the same entry first saves the running game under a name of its own ("zone milsim - before boot camp"), then starts the training
  game. "Leave" loads that save. No save of the player is overwritten; saving is off in the camp.
- The menu is shared with GAMMA's UI and MCM, which replace whole menu files, so the entry has to be added at run time, not as a file.

## Order of building

1. Proof (first, small): start and leave a training game from both menus with the running save unharmed; find 1000 m of clear sight on one of
   the four levels.
2. Stations 1 to 3 as a course. 3. Stations 4 to 6. 4. Stations 7 to 9. 5. Drill times, free practice, boards.

## Not checked yet

A clear 1000 m line of sight on any level (only the size of the levels was measured); a second new game started from a running one in GAMMA;
switching saving off; how far away targets and people are still drawn.

## For the user to decide

1. A first, or straight to an own map (B)?
2. Can lessons be skipped freely, or does each open the next? (Suggested: guided once, everything open in free practice.)

## Lesson 10 and the hot barrel (built and played 2026-12-23)

- **10 Night patrol** (board at the street): 23:00, floodlights off, goggles with their battery and a spare. Find the comrade by his infrared strobe, then mark three
  enemies while he stands between them; hitting him costs 10 s. Played whole with real shots in 31.5 s. The clock goes back afterwards.
- **9 Eyes and ears** has two more steps: heat the barrel to 80, let it cool to 45. Heated with real shots.
- Learned the hard way:
  - Foes without a squad take each other for enemies and fought among themselves, in lesson 6 too: `band_together`. Marks count only from the player and his partner.
  - Goodwill does not keep a companion out of a fight; `set_companion_to_ignore_combat_state` does.
  - With GAMMA's goggles a short press of the night vision key changes the brightness; holding it switches them.

## Lessons 11 and 12, the staff (built and played 2026-12-23)

- **11 Fire and smoke** (firing line): lase, call, correct, six rounds, smoke against an enemy who has seen you; drill on a row between 300 and 500 m. Played but for the drill.
- **12 Final exercise** (by the road): night street, casualty, a hit at 500 m, a fire mission, back to the gate. One clock, penalties add up, a report of the parts. Played whole;
  in it treating and dragging the casualty and the hit at 500 m were set by script. Weapons only mark all the time: with live fire the casualty step once began anew.
- **Staff:** five soldiers at their posts. They are blind (`enable_vision(false)`) and take no harm, so no exercise alarms them.
- Mortar rounds knock down every plate within 11 m.

## Lesson 13, best times, loading picture (built 2026-12-23)

- **13 Obstacle course:** six gates in order, then three plates 50 m east of the board; the panel shows the pulse. Played by script: placed at each gate, the plates hit with real shots, 25.6 s. Not run by hand.
- The flag shows the best times of all lessons, by number.
- The loading picture `intro_zm_bootcamp_1` is a shot of the gate. Not seen on screen yet.
