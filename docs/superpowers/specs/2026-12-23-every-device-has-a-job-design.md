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

## State on 2026-12-23, 04:35, and next steps (newer than any other note)

Done:
- **One bullet** for every gun of the player (`own_bullets` in `zm_f05_zeroing`). Checked in the game with an
  AUG and an SV-98, hip and aimed: two bullets are made per shot, only ours hits anything.
- `zm_f05_impacts.script` picks effects by material from 60 m on (`far_impacts`); events and counts are right.

Not good yet:
- **Impacts cannot be seen.** Played from a script (`particles_object(name):play_at_pos`), the `hit_fx\hit_*_01`
  groups showed nothing, not even 6 m away at eye level, between 0.13 and 0.4 s. `explosions\explosion_dym` did
  show (large smoke). Find effects that show from a script and suit each material (names are in the game's
  `particles.xr`; look for smaller dust and smoke ones), check each by screenshot at 6 m, then at 100 to 350 m
  through the scope. A name that does not exist ends the game. A real bullet does show the engine's own effect.
- **Tracers**: the engine draws them when the ammo section has `tracer = on`; bullets made by script always count
  as "every fifth". Decide by ammo type, check by screenshot.
- Bullet holes: every bullet gets the engine's marks. Check by screenshot on wall, wood and metal.
- Not run since this change: the dry run (all stages), shotgun pellets, suppressed guns, damage compared with
  before, bracing by stance, contact dot, broken leg, story companion.

Testing: start the game with the extra argument `-always_active`, then it goes on running in the background and the
link stays up. Without it every test stops as soon as another window is in front. Pressing the fire key through
`level.press_action` lets go of the aim key; press it again.
