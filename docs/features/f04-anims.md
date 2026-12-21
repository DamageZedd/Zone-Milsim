# F04 drag animations (`zm_f04_drag.omf`)

File: `00_Core/gamedata/meshes/actors/modded_stalker_animations/zm_f04_drag.omf`.
Source: `assets/blend/zm_f04_drag_v4.blend` (two skeletons, `stalker_skeleton` and `hud_hands_skeleton`, plus
the nine actions; no meshes). First-person hands: see "HUD hands" below.

Modded Exes loads every `*.omf` in `modded_stalker_animations/` for any model whose motion refs
include `stalker_animation.omf`, actors included (xray-monolith PR #457). No existing `.omf` is touched,
so the GAMMA NPC animation overhauls (xAGNA, RemadeAnimations, GFY, Dorns Prone Fix) are unaffected.

## Motions

All are 30 fps, play on all bone parts (`bonepart` 65535), with no root motion and no `movexform`.
Accrue and falloff are both 2.0. In each loop, the last key repeats the first.

| Motion | Frames | Length | Loop | Flags | Played on |
|---|---|---|---|---|---|
| `zm_dragged_start` | 0-42 | 1.4 s | no (`stopatend`) | 2 | NPC proxy, together with `zm_drag_grab` |
| `zm_dragged_loop` | 0-36 | 1.2 s | yes | 0 | NPC proxy, together with `zm_drag_pull_loop` |
| `zm_dragged_end` | 0-42 | 1.4 s | no (`stopatend`) | 2 | NPC proxy, together with `zm_drag_release` |
| `zm_drag_grab` | 0-42 | 1.4 s | no (`stopatend`) | 2 | actor, full body (pick-up) |
| `zm_drag_pull_loop` | 0-36 | 1.2 s | yes | 64 (idle, like FPV Drone's `play_cycle` motions) | actor, full body |
| `zm_drag_release` | 0-42 | 1.4 s | no (`stopatend`) | 2 | actor, full body (drop) |

Each NPC motion and its actor motion have the same length and are made to start on the same frame:
start with grab, loop with pull loop, end with release. While they play, the NPC root stays at a fixed
offset from the actor root (see "Grip contract").

- `zm_dragged_start`: frames 0-24 hold the vanilla lying wounded pose (`wounded_idle_0_new` frame 0,
  used by `wounded_heavy_1`). Frames 24-42 lift the body into the loop's frame 0, with smoothstep easing.
- `zm_dragged_loop`: the body lies on its back with the upper torso raised steeply toward the grip.
  - Head lolls back and side to side.
  - Both hands wrap the dragger's forearms: palm on the sleeve, fingers curled round it, wrist in line
    with the forearm (5-45° bend instead of the lying pose's hand rotation). In the paired placement the
    NPC wrists sit 5.7 cm from the actor's forearm axis and the finger joints 5-8 cm, i.e. on the sleeve.
  - Legs are extended with the heels on the ground and alternate small knee flexes.
  - The spine chain is static, so the grab point does not move.
- `zm_dragged_end`: frames 0-18 slump from the loop's frame 0 back to the lying wounded pose. The fall
  eases in, so it speeds up at the end. Frames 18-42 hold the lying pose while the player stands up.
- `zm_drag_grab` (pick-up):
  - Frames 0-20: from standing with the arms hanging, the player crouches at the casualty's head (knees
    nearly on the ground) and reaches both hands to the collar.
  - Frames 20-24: the fingers close on the vest.
  - Frames 24-42: the player heaves the torso up. The right foot steps forward into the pull stance, and
    the last frame is exactly `zm_drag_pull_loop` frame 0.
  - From frame 20 on, the left hand is on the NPC grab point to within 0.05 mm on every frame.
- `zm_drag_release` (drop):
  - Frame 0 is exactly `zm_drag_pull_loop` frame 0.
  - Frames 0-18: the player lowers the body with the hands on the grab point (within 0.05 mm), and the
    right foot steps back.
  - Frames 18-22: the hands open.
  - Frames 22-42: the player stands up with the arms hanging.
  - Peak head speed in grab and release is 2.65 m/s.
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
- `zm_dragged_start`'s last frame and `zm_dragged_end`'s first frame are 0.0 mm from loop frame 0. The same holds for the actor: `zm_drag_grab`'s last frame and `zm_drag_release`'s first frame match pull-loop frame 0.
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

- **Attach the proxy to the actor root, not the hand, for all three phases.**
  - Parent the proxy at NPC root = actor root + (-0.005, 0, 1.0835) in game axes, with zero rotation
    (bone `root_stalker`, which none of these motions moves).
  - The grab point moves in NPC space during pick-up and drop: from the lying chest to the loop grab
    point it travels 0.32 m along the body and rises 0.41 m. A constant hand-local offset is therefore
    only valid during the loop.
  - With the root offset, the actor's hands stay on the collar through pick-up, loop and drop, because
    the motions were authored against that pairing.
- At pick-up, the real NPC's root must sit at that same offset in front of the player, facing the same
  way, with its head toward the player.
  - Place it there, or walk the player to the matching spot before starting.
  - The proxy's lying pose at frame 0 matches the vanilla `wounded_heavy_1` pose.
- Play the actor and NPC motions together, with the player standing still during grab and release.
  Movement starts with the loops.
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

## HUD hands (first person)

Modded Exes' `g_legs` body hides the actor's upper arms in first person, so the world-model arms are not
seen by the player. First-person arms come from HUD hands motions instead.

- File: `00_Core/gamedata/meshes/anomaly_weapons/hud_hands_animation/zm_hud_hands_f04_drag.omf`.
  Anomaly loads every `.omf` in that folder for the HUD hands.
- Skeleton: the 42-bone HUD hands rig (single bone part `default`, like `zm_hud_hands_saline.omf`).
- Config: `00_Core/gamedata/configs/mod_system_zm_f04.ltx`, section `[zm_f04_hud]:hud_base`. It has no
  `item_visual` (hands only).

| Motion | LTX line | Frames | Length | Flags | Pairs with |
|---|---|---|---|---|---|
| `zm_f04_hud_grab` | `anm_grab` | 0-42 | 1.4 s | 2 (`stopatend`) | `zm_drag_grab` |
| `zm_f04_hud_pull` | `anm_pull` | 0-36 | 1.2 s | 0 (loops) | `zm_drag_pull_loop` |
| `zm_f04_hud_release` | `anm_release` | 0-42 | 1.4 s | 2 (`stopatend`) | `zm_drag_release` |

- Grab: hands come up from below the screen (frames 0-20), close as fists on the collar at the bottom of
  the view (20-24), then heave up to the pull grip (24-42). Release is the reverse.
- Pull: per step the hands yank up to 10 cm back and up, then give back; the hands sway toward the
  stepping side and the leading hand rides higher. Grip: pronated fists, wrist in line with the forearm.
- The grab's last frame, the pull loop's first and last frames and the release's first frame are
  identical (0.0 mm on every bone).
- Reference camera: the motions were authored with the camera at `[actor_hud]` position
  (-0.044, -0.156, 0.100) relative to the hands model, orientation 0. `hands_position` in the LTX is that
  value. At the pull grip the fists sit 0.58 m in front of the camera, 12° below the view centre, which is
  where the world grip appears for an eye 0.85 m above the ground looking at it (a low crouch).
- Script call (Modded Exes only; gate on version >= 20260316 like the body motions):
  `game.play_hud_motion(2, "zm_f04_hud", "anm_pull", false, speed)`, with `anm_grab` / `anm_release`
  for pick-up and drop. Use the same speed factor as the body loop.
- The in-game camera does not follow the body animation, so all first-person motion is in the hands.
  The world NPC's hands hold the world-model forearms, which are near but not exactly on the HUD
  forearms; that cannot match exactly because HUD hands are camera-relative.
- Round-trip re-import matched the source within 0.05 mm.

## Sources (read-only; not shipped)

- Skeleton: 47-bone Anomaly stalker rig, from `stalker_neutral\1.ogf` (Dux's Characters Kit in the
  user's GAMMA). Its motion refs are `actors\stalker_animation` plus the scripts, smart-cover and scenario sets.
- Bone parts: `stalker_animation.omf` (xAGNA v1.05). The partition is the same as RemadeAnimations.
- Reference pose: `wounded_idle_0_new` from `stalker_scripts_animation.omf` (xAGNA v1.05).
- Flags reference: FPV Drone `leer_third_person_dialog.omf` (`third_person_idle_1`).
- HUD hands skeleton: `wpn_hand_bandit_novice.ogf` (THAP Rework in the user's GAMMA), 42 bones,
  same bone list as `zm_hud_hands_saline.omf`.
- Exporter: io_scene_xray 2.47.0 in Blender 5.4, OMF format `cscop` (v7), high quality.
  - Round-trip re-import matched the source within 0.11 mm on every bone and frame.
  - Pose bones must use `ZXY` Euler mode, which the importer assumes.
