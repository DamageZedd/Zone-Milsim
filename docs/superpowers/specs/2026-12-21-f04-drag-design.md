# F04 Drag Wounded — design (approved 2026-12-21)

## Intent
Let the player grab any downed or wounded NPC (companion, random stalker or enemy) and drag
them to cover, so it reads as a real drag: the body hangs from the player's hand and moves with it,
with authored animations on both sides. No per-tick teleporting of a visible body.

## Goals
- Works on any downed (`zm_core.is_npc_downed`) or vanilla-wounded (`xr_wounded.is_wounded`) stalker.
- Body visibly attached to the player's hand bone; follows it the same frame.
  - **Update 2026-12-21:** the proxy is parented to the actor *root* at the paired offset from `docs/features/f04-anims.md`, not to the hand. The paired motions keep the hands on the collar through grab, pull and release, and a hand-local offset was only valid during the loop.
- Authored animations: NPC grabbed / dragged loop / release; player full-body pull; player HUD hands pull.
- No conflict with GAMMA animation overhauls (xAGNA, RemadeAnimations, GFY, Dorns Prone Fix).

## Non-goals
- Ground collision for the dragged body (legs may dip on steep slopes; possible follow-up via bone callback).
- Dragging corpses (vanilla already does) or mutants.
- Carrying (fireman's carry).

## Anti-goals
- Overwriting any shared `.omf` (would break the animation overhauls).
- Leaving an NPC hidden, script-controlled, or collision-less after any exit path (save, level change,
  death, feature off, error).

## Approaches considered
1. Slide the live NPC behind the player each tick (`set_npc_position`) in its wounded pose — rejected:
   looks like teleporting.
2. Ragdoll stand-in physics object dragged with vanilla corpse drag — rejected by user in favour of authored animation.
3. Custom animation on the live NPC, moved every frame — superseded: still a position set, not attached.
4. **Chosen: hand-attached proxy.** A Modded Exes script attachment using the NPC's own visual,
   parented to the actor's hand bone (`set_parent(db.actor)`, `set_parent_bone`), playing the drag loop
   (`play_motion`). The real NPC is hidden (`set_bone_visible(root,false,true)`), collision off
   (`set_enable_movement_collision(false)`), script-controlled, and kept at the proxy's pelvis so AI and
   saves stay consistent. Release swaps back in the same frame at the same pose.

## Engine facts relied on
- xray-monolith PR #457: every `*.omf` in `gamedata/meshes/actors/modded_stalker_animations/` is loaded
  for any model whose motion refs include `stalker_animation.omf` (actor included). FPV Drone in the
  user's GAMMA already ships a file there and plays it with `db.actor:play_cycle`.
- Script attachments: `set_type(script_attachment_type.World)`, `set_model`, `set_parent`,
  `set_parent_bone`, `set_position/rotation` offsets, `play_motion`, `bone_position`.

## Behaviour
- Key: MCM key bind, default **J**. Look at a valid target within `range_m` (2 m) and press to grab;
  press again to release.
- MCM: `friendly_only` (off), `speed_mult` (0.4), `release_on_hit` threshold (0.15 health lost), offsets for
  fine-tuning the hand grip (`grip_x/y/z`).
- While dragging: weapon holstered, jump/weapon binds blocked, speed scaled (GAMMA `speed`
  module when present, else walk accel), actor full-body plays `zm_drag_pull_loop`, HUD hands play the
  pull motion if available.
- Auto-release: key again, target revived / died / bled out / despawned, player downed, hit above
  threshold, level change (`actor_on_net_destroy`), save (`zm_feature.save`), feature off, proxy lost,
  real NPC > 3 m from proxy.
- Release: real NPC moved to the proxy pelvis on a valid level vertex, made visible, collision on,
  script control off, plays `zm_dragged_end` if present; proxy removed.
- Fallback when the drag animations aren't loaded (model lacks `stalker_animation.omf`, or the .omf is
  missing): no proxy; the real NPC is moved behind the hand each frame in its wounded pose.

## Animation assets (Blender session)
`gamedata/meshes/actors/modded_stalker_animations/zm_f04_drag.omf`, stalker skeleton:
`zm_dragged_start`, `zm_dragged_loop` (looping, collar/upper chest at the grip point), `zm_dragged_end`,
`zm_drag_pull_loop` (actor full body, walking backwards bent, both hands gripping).
HUD: `zm_f04_hud_pull` hand motion (separate HUD omf + `[zm_f04_hud]` section), optional.
Grip point contract: in `zm_dragged_loop` the midpoint between bones `bip01_neck` and `bip01_spine2`
is the grab point; in `zm_drag_pull_loop` it sits in the actor's `bip01_l_hand`.

## Save data
None. The drag is always released before saving.

## Left to the builder
Exact bone used as the parent (left vs right hand), offset defaults, and HUD motion wiring are tuned in
the first in-game test.
