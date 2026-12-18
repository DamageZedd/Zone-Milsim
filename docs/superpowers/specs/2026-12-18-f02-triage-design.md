# F02 Limb Triage + Wound Model — Design

Date: 2026-12-18 · Status: approved in conversation (user picks marked "user"), builder calls marked "call".

## Intent
Milsim casualty care inspired by *Bellum*: where you are hit, and whether the armor
there stopped the round, decides the wound. Wounds are treated limb by limb, by you on
yourself or on a companion, with real GAMMA medical items, taking time.
User direction: "as real as possible" — penetrating head shots kill, a leg hit under a
good plate carrier still bleeds badly (plates do not cover legs).

## Goals / non-goals / anti-goals
- Goals: per-hit wound classification (zone, penetration, bleed type, fracture, lethal);
  per-limb triage screen for player and companions; timed, interruptible, item-consuming
  treatments; BHS-compatible player limb HP; `limb_treated` event for F10.
- Non-goals: changing hit damage (GAMMA Actor Damage Balancer / grok_bo own damage);
  deciding downed vs dead (F01); NPC armor profiles (use post-armor damage).
- Anti-goals: double-counting GAMMA balance (never touch `shit.power`, never cancel hits);
  monkey-patching BHS; breaking saves.

## Approaches
1. **Logic modules + thin UI (picked, call).** `zm_f02_wounds` (pure wound model),
   `zm_f02_triage` (contract, callbacks, bleeding, treatments, BHS adapter),
   `zm_f02_ui` (CUIScriptWnd only). Everything but the window is offline-testable.
2. Single script with UI inside — UI class cannot load offline, logic goes untested.
3. Hook BHS's own medical flow — needs monkey patches of GAMMA's BHS copies. Rejected.

## Decisions
| Topic | Decision |
|---|---|
| Splint | new item `zm_f02_splint` (DLTX, inherits `bandage` visuals/icon), sold by medics (user) |
| Player limb HP | targeted BHS-style: item's BHS per-limb amount x2 on the chosen limb as temporary (blue) HP; splint makes a 0-HP limb usable (+1 permanent) (user) |
| Companion wounds | F02 derives bleeding/fractures from hits (user) |
| Realism | penetration per bone vs ammo AP; zones with arterial/internal bleeding; lethal penetrating head shots (user) |
| Internal (torso) bleeding | field care only slows it (bandage none, medkit -60 %); surgery item stops it (call; user may override) |
| Who kills | F02 flags `lethal`; with `lethal_wounds` on, F02 kills the victim. F01 should honour `f02_wound.lethal` (skip downed) — merge-time wiring (call) |

## Live environment facts (GAMMA HUDLESS)
- Live BHS copy = `479- Voiced Actor Refined` (overrides Medications Balance and base BHS);
  all keep globals `health/maxhp/timedhp` and persist via `utils_obj.save_var(db.actor,"health.<limb>")`
  / `"timedhp.<limb>"`. F02 writes globals AND those vars.
- ADB applies player damage in `actor_on_before_hit` (`shit.power = 0`, `set_health_ex`), so
  F02 caches the hit in `actor_on_before_hit` and measures health loss on the next update.
- ADB penetration: ammo `k_ap*10` vs outfit armor `(1 - hit_fraction_actor) * condition`,
  one value for every body bone. F02 does its own read-only per-bone check (below).
- BHS resets all limb HP when the player goes down (F01 cancels death; BHS death handler runs).

## Wound model (`zm_f02_wounds`)
Zone from bone name (exes `bone_name`), numeric fallback = stalker skeleton ids:
| Zone | Bones | Limb |
|---|---|---|
| brain | bip01_head, eyes | head |
| face | jaw, eyelids | head |
| neck | bip01_neck | head |
| chest | bip01_spine2 | torso |
| abdomen | bip01_spine, bip01_spine1 | torso |
| pelvis | bip01_pelvis | torso |
| upperarm | clavicle, upperarm | l/r arm |
| forearm | forearm, hand, fingers | l/r arm |
| thigh | thigh | l/r leg |
| calf | calf, foot, toe | l/r leg |

Penetration (player, bullets): armor class at the zone vs `k_ap*10`:
- body zones: plate class `(1 - hit_fraction_actor) * cond` of the outfit (same as ADB);
- arm/leg zones: plate class x coverage, coverage = outfit `GetBoneArmor(bone) / GetBoneArmor(spine)`
  clamped 0..1 (soft armor ratio from `bones_koeff_protection`; exos cover limbs, vests do not);
- brain/face/neck: helmet class `(1 - hit_fraction_actor) * cond` x (bone armor ratio vs
  `bip01_head` for face/neck); no helmet -> outfit head bone ratio x plate class (sealed suits).
Companions: penetration = post-armor damage >= `npc_pen_dmg` (core already records it).

Wound per hit (bleed in units, 1 unit = 0.001 health/s; chances MCM-tunable where noted):
| Zone | Penetrating | Armor stopped |
|---|---|---|
| brain | lethal (p `lethal_head` 0.9) else 8 | concussion, no bleed |
| face | 5 | none |
| neck | carotid arterial 20 (p 0.6) else 6; lethal p `lethal_neck` 0.25 | none |
| chest | internal 5; lethal p `lethal_chest` 0.1 | blunt; rib fracture p 0.1 if dmg >= 0.4 |
| abdomen | internal 4 | blunt |
| pelvis | internal 6 | blunt |
| upperarm | brachial arterial 8 (p 0.25) else 2; fracture p 0.3 | none |
| forearm | 1.5; fracture p 0.25 | none |
| thigh | femoral arterial 12 (p 0.35) else 3; fracture p 0.3 | none |
| calf | 1.5; fracture p 0.25 | none |
Non-arterial bleed scales x clamp(0.5 + 2*dmg, 0.5, 2). Knife/claw (`hit.wound`): laceration
2 units, no lethal. Explosion: shrapnel 2 units + fracture p 0.15 on limbs. Bleed per limb is
capped (40 units). Minor bleeding clots (-1 %/s); arterial and internal do not.

## Bleeding effects
Tick 1 s. Player: `db.actor:change_health(-units*0.001*bleed_mult)`; going below zero leads to
the normal death path (F01 downs, unless lethal). Companions (online, alive):
health drain floored at 0.05; reaching the floor calls `zm_core.mark_npc_downed(id, true, {cause="bleeding"})`.

## Treatments
| Kind | Items (first match) | Limbs | Time | Effect |
|---|---|---|---|---|
| bandage | `bandage`, `*bandage*` | any | 4 s | stops minor bleed; arterial -40 %; internal none; player BHS temp +bandage amount |
| tourniquet | `jgut`, `*tourniquet*` | arms, legs | 2.5 s | stops all bleed on limb, `tourniquet=true` |
| splint | `zm_f02_splint`, `*splint*` | arms, legs | 8 s | clears fracture, `splinted=true`; BHS 0-HP limb -> 1 permanent |
| medkit | `medkit`, `medkit_army`, `medkit_scientic` | any | 6 s | stops minor bleed, internal -60 %, heals limb dmg; player BHS x2 temp; companion +0.3 health |
| surgery | `*surg*` | any | 20 s | stops internal and arterial (tourniquet released), clears fracture |
Time x MCM `time_mult`. Cancelled if the player moves > 0.75 m, is hit, the target dies or
leaves `range_m`, the screen closes or the feature is turned off. Item consumed only on
success (`utils_item.discharge`). Success emits core `limb_treated(id, limb, kind, {item=section, by=0})`.

## Events
- Emits `limb_treated(id, limb, kind, info)` (core-listed; F10 cures on `medkit`/`surgery`).
- Emits private `f02_wound(id, wound)` with `wound = {zone, limb, penetrated, bleed, arterial,
  internal, fracture, lethal, dmg}` (for F01 lethal wiring / F10).
- Consumes `limb_damaged` (companion hits recorded by core).

## UI
Hotkey (MCM key_bind): aiming at a companion within `range_m` -> their screen, else self.
1024x768 layout, horizontal sizes corrected with `utils_xml.screen_ratio()` for 16:9 / 21:9.
Left: six limb buttons arranged as a body, coloured by worst state; right: limb detail,
five treatment buttons with item counts, text progress bar and status line.

## Save
Wound state lives in the core limb store (saved by core). F02 saves only `{ v = 1 }`;
an in-progress treatment is not saved (cancelled on load).

## Left to the builder
String wording, exact colours, MCM ranges, trader file names for the splint.
