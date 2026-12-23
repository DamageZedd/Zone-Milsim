# Every device has a job (full pass)

Date: 2026-12-23. The user gave full control over the design ("You don't have to stick to our design doc").
This replaces the parts of the core design that say the devices read live values.

## Why

The Nomad was never needed: every screen read the live weather, the range card filled itself in without any
device, and Enter turned the turrets. Several other systems only printed text (suppressive fire order, contact
reports, barrel heat, ringing ears, bracing).

Rule for the whole mod: a system must create a decision, the player must notice it, and ignoring it must cost
something. Under 200 m with normal ammo no device is needed. No new keybinds.

## Miss without each device (7.62x54, cm; a chest is about 45 wide)

| | 200 m | 300 m | 400 m | 9x39 at 200 m |
|---|---|---|---|---|
| wind 6 m/s | 6 | 13 | 25 | 51 |
| range 10 % off | 3 | 8 | 16 | 37 |
| rifle 8 % slower than the book | 3 | 10 | 21 | 35 |
| target walks 1.5 m/s | about 38 | 58 | 80 | 115 |

## Shooting (F05, F06, F11)

- **Vector 21** only source of exact range, angle, bearing. Used like binoculars: fire key lases, holding it
  while following somebody gives their speed, use key changes the mode, bearing always shown.
- **Kestrel** only source of wind and air. A reading is a snapshot with an age; screens show the snapshot, never
  the live weather. Its own solution uses book data.
- **Nomad** only device that knows the rifle: true muzzle velocity, lead, targets A-D, range card. Without a
  Kestrel reading it uses standard air and no wind and says so.
- **Range card** only on the Nomad (the 2D card is gone, by the user's decision).
- **Rifle**: true speed = book speed x (own offset within 4 %, less up to 12 % with wear). The 100 m zero stays
  exact. The metre marks beyond 100 m are cut for the book speed.
- **Truing**: the spotter's last called splash fills the Nomad's truing page; one press accepts it.
- **Hands turn the dials.** Devices no longer dial. The text at a dial shows "now -> needed".
  MCM option `auto_dial` (off) brings the old behaviour back.
- **Bracing** lowers recoil and tightens the group to about a third: GAMMA spreads an SV-98 over 30-60 cm at 330 m, which hid what the devices do. **Barrel heat** opens the group.

## Squad (F07, F08), hearing (F13)

- **Suppressive fire** order: companions are told about the enemies near the mark and engage them; enemies there
  keep their heads down.
- **Contact report by radio** puts a dot on the reported place for some seconds; by voice only words.
- **Ringing ears**: shouted reports are not heard; radio reports are only heard with the ComTac on.

## Kept as they are

F01 downed, F02 triage, F03 medics, F04 drag, F09 friendly fire and F10 injuries already cost something.

## Acceptance

Dry run at the longest range where stalkers are online, with real keys and mouse: lase, Kestrel, Nomad, dial by
hand, fire, correct. Then without each device, showing the miss.

## State on 2026-12-23, morning (newer than any other note)

Checked in the game, all dry-run stages pass:
- One bullet per shot (`impacts` stage): suppressed bolt rifle and automatic, aimed and from the hip; the engine's
  bullet ends at 0 mm. Same damage with `own_bullets` on and off (0.567 chest, 0.44 arm). A gun put away has its range back.
- Impacts: soil and concrete seen through the scope at 145 to 170 m after the recoil; soil, tile, brick and water at 20 m.
  44 effects of a burst cost 0.8 ms together, no change in frame rate.
- Tracers show. Contact dot shows for 8 s. A broken leg slows walking from 1.84 to 1.28 m/s. Low crouch braces.

Later the same morning, looked at with the scope wheeled up to 10x (it starts at 3x): real shots show on soil at 306 m
and on concrete at 122 m, embers on metal at 155 m (at 3x). A bolt-action's view is back two seconds after the shot, so
effects must last longer than that. The large effects (`expl_wall_dust`, `explosion_concrete_box`) hide the target at 10x.
The companion's contact report works (stage `contact`): 16 s for an unarmed enemy 40 m away in his view.

Bullet holes (`tools/make_holes.py`, `zm_f05_impacts`): the engine lays marks over the wall as wall * texture * 2, wants
half the width as size, and does not draw marks that are small on the screen, so farther away the hole sits in an empty
sheet 4 or 16 times as wide. Seen at 10x on concrete at 122 m, within 0.2 mil of the logged impact. On soil they are
placed but were not seen through the grass. New textures need a game restart.

Open: the reticle of the SV-98's scope does not match the dials. Measured at 10x: one mark of the reticle is about
2.2 mil, a click of the dial 0.1 mil. At 3x the reticle shrinks with the picture, so the ratio stays. Other scopes not
measured.

Testing: start the game with the extra argument `-always_active`, then it goes on running in the background. Run the
dry-run stage `target` before stages that need a shooter. A test bullet with the player's gun as `senderweapon` is
taken for the engine's and fired twice; press the fire key instead.
