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

## State on 2026-12-23, 05:15, and next steps (newer than any other note)

Done and checked in the game:
- One bullet for every gun (rifles, shotgun: 9 pellets made, 9 of ours land, aimed and from the hip).
- Impacts at any distance (`zm_f05_impacts`): the engine drops holes beyond 100 m, ours are placed by script and show
  at 121 m through the scope on concrete, with a puff that clears away.
- Bracing: crouched low, or with cover up to 0.4 m under the fore-end. Dry-run stages target, kestrel, shots, kill,
  casualty, iff pass; dialed shots pass 1 cm from the crosshair at 194 m.

To do:
- Look at impacts on earth, wood, metal, brick and water, at 25, 200 and 400 m, from a spot without leaves in front
  of the scope; adjust size and colour.
- Tracers: rifle ammo has them on; check by screenshot, also with a silencer.
- Suppressed guns, damage compared with the option `own_bullets` off, contact dot and broken leg on screen, dry-run
  stages chain, story, wound, downed, hearing once more, cost per shot with automatic fire.

Testing: start the game with the extra argument `-always_active`, then it goes on running in the background.
Pressing the fire key through `level.press_action` lets go of the aim key; press it again.
