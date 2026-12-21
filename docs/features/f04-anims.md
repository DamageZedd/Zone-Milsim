# F04 drag animations (`zm_f04_drag.omf`)

File: `00_Core/gamedata/meshes/actors/modded_stalker_animations/zm_f04_drag.omf`.
Source: `assets/blend/zm_f04_drag_v2.blend` (skeleton only plus the four actions; no meshes).

Modded Exes loads every `*.omf` in `modded_stalker_animations/` for any model whose motion refs
include `stalker_animation.omf`, actors included (xray-monolith PR #457). No existing `.omf` is touched,
so the GAMMA NPC animation overhauls (xAGNA, RemadeAnimations, GFY, Dorns Prone Fix) are unaffected.

## Motions

All are 30 fps, play on all bone parts (`bonepart` 65535), with no root motion and no `movexform`.
Accrue and falloff are both 2.0. In each loop, the last key repeats the first.

| Motion | Frames | Length | Loop | Flags | Played on |
|---|---|---|---|---|---|
| `zm_dragged_start` | 0-18 | 0.6 s | no (`stopatend`) | 2 | NPC proxy |
| `zm_dragged_loop` | 0-36 | 1.2 s | yes | 0 | NPC proxy |
| `zm_dragged_end` | 0-24 | 0.8 s | no (`stopatend`) | 2 | NPC proxy |
| `zm_drag_pull_loop` | 0-36 | 1.2 s | yes | 64 (idle, like FPV Drone's `play_cycle` motions) | actor, full body |

- `zm_dragged_start`: from the vanilla lying wounded pose (`wounded_idle_0_new` frame 0, used by
  `wounded_heavy_1`) to the loop's frame 0, with smoothstep easing.
- `zm_dragged_loop`: the body lies on its back with the upper torso raised steeply toward the grip.
  - Head lolls back and side to side.
  - Both hands clutch the dragger's forearms. In the paired placement, the NPC wrists stay within 1-4 cm of the actor's forearm axis and at least 0.38 m from the actor's spine.
  - Legs are extended with the heels on the ground and alternate small knee flexes.
  - The spine chain is static, so the grab point does not move.
- `zm_dragged_end`: from the loop's frame 0, slumping back to the same lying wounded pose. It eases in, so the fall speeds up at the end.
- `zm_drag_pull_loop`: the actor is deeply bent forward with the knees bent and walks backwards.
  - Two steps per cycle, 62% stance per foot.
  - Both hands grip at 0.55 m height, holding a constant position and rotation.
  - The head is raised and looking forward.

## Grip contract and offsets

Blender axes are X right, Y forward, Z up. Game axes are X right, Y up, Z forward. io_scene_xray
converts between them with `game = (bx, bz, by)`, which was checked in the addon's import code.

| Quantity | Blender | Game |
|---|---|---|
| NPC root -> grab point (midpoint of `bip01_neck` and `bip01_spine2`), `zm_dragged_loop`, every frame | (-0.075, -0.5835, 0.5494) | (-0.075, 0.5494, -0.5835) |
| Actor root -> `bip01_l_hand` origin, `zm_drag_pull_loop`, every frame | (-0.080, 0.500, 0.5494) | (-0.080, 0.5494, 0.500) |
| Actor root -> NPC root when paired (grab point on the hand origin) | (-0.005, 1.0835, 0.0) | (-0.005, 0.0, 1.0835) |
| Grab point at `zm_dragged_start` frame 0 (lying), NPC root space | (-0.075, -0.8997, 0.1421) | (-0.075, 0.1421, -0.8997) |

Measured on the re-imported `.omf`, which is what the engine plays:

- The grab point does not drift measurably over the loop's 37 frames.
- The start's last frame and the end's first frame are 0.0 mm from loop frame 0.
- In the pull loop, the `bip01_l_hand` origin drifts 0.07 mm and its rotation changes by 0°. A body
  attached to that bone therefore does not swing with the steps.
- The NPC root's orientation is the same as the actor root's. The NPC's head points toward the actor (NPC
  model -Z, game axes) and its feet point away, so the body lies in front of the player.
- The right hand grips 0.20 m to the right of the left hand, at the same height.

### NPC root in `bip01_l_hand` space (inference; tune with MCM `grip_x/y/z`)

This assumes the engine bone frame is the Blender bone frame times io_scene_xray's `MATRIX_BONE`
inverse, with the axes swapped to game order. It has not been tested in-game.

- Position: (0.6123, -0.3468, -0.3908).
- Rotation matrix, rows, game axes:
  (-0.2771, -0.9398, 0.2001), (-0.9384, 0.2199, -0.2667), (0.2067, -0.2617, -0.9428).
- Euler YXZ in degrees (x, y, z): (-15.17, -167.64, 76.83).

If the attachment rotation comes out wrong in-game, use this independent check: the paired placement is
"NPC root = actor root + (-0.005, 0, 1.0835) in game axes, same orientation". The hand does not rotate
during the loop, so the hand-local offset is constant.

## Locomotion match

- `zm_drag_pull_loop` covers a 0.80 m stride per 1.2 s cycle, 0.40 m per step, so it is authored for
  **0.667 m/s** backwards. Stance feet slide forward at exactly that speed in model space.
- To avoid foot skating, scale the playback speed to match: speed factor = actual backwards speed / 0.667.
- The motion is in place. The script or movement code moves the actor.

## Notes for the script side

- During `zm_dragged_start` the grab point travels 0.32 m along the body axis and rises 0.41 m, from
  the lying chest to the loop grab point.
  - If the proxy is pinned to the hand from frame 0, the lying body appears 0.32 m closer to the
    player than the real NPC did.
  - To avoid that, play the start motion with the actor stationary, or blend the hand offset in over 0.6 s.
- `zm_dragged_end` finishes in the lying wounded pose of `wounded_heavy_1` (`wounded_idle_0_new`), so
  the real NPC can be unhidden and take over seamlessly in that wounded state.
- The grab point is the `bip01_l_hand` **origin (wrist joint)**, and it sits on the NPC's spine axis.
  - With the default pairing, the actor's hand mesh is therefore inside the NPC's upper back/collar.
  - Suggested starting MCM grip offset (untested): move the NPC about +0.08 m forward (game +Z), so the
    wrist sits at the top of the collar and the fingers, which point down and forward, hook the vest.
  - The NPC torso axis runs from the grab point toward its pelvis along game (y, z) = (-0.83, +0.55) per
    unit, measured in actor space as down and away.
- Bone parts in the `.omf` are legs (13), torso (30) and head (4), the same as `stalker_animation.omf`.
  All 47 stalker bones are keyed.

## Sources (read-only; not shipped)

- Skeleton: 47-bone Anomaly stalker rig, from `stalker_neutral\1.ogf` (Dux's Characters Kit in the
  user's GAMMA). Its motion refs are `actors\stalker_animation` plus the scripts, smart-cover and scenario sets.
- Bone parts: `stalker_animation.omf` (xAGNA v1.05). The partition is the same as RemadeAnimations.
- Reference pose: `wounded_idle_0_new` from `stalker_scripts_animation.omf` (xAGNA v1.05).
- Flags reference: FPV Drone `leer_third_person_dialog.omf` (`third_person_idle_1`).
- Exporter: io_scene_xray 2.47.0 in Blender 5.4, OMF format `cscop` (v7), high quality.
  - Round-trip re-import matched the source within 0.11 mm on every bone and frame.
  - Pose bones must use `ZXY` Euler mode, which the importer assumes.
