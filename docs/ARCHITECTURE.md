# Zone Milsim — Architecture

Core-owned document. Feature sessions document their own work in
`docs/features/fNN.md`, **not here** (avoids merge conflicts). Design rationale:
[`docs/superpowers/specs/2026-12-18-zone-milsim-core-design.md`](superpowers/specs/2026-12-18-zone-milsim-core-design.md).

Baseline: Anomaly 1.5.3 + **Modded Exes (required)**, Lua 5.1. MCM, Body Health
System (BHS) and Dynamic Suppression are optional soft integrations.

## Layout

```
00_Core/gamedata/
  scripts/zm_core.script        core (state, events, ticks, save, config)   [core]
  scripts/zm_mcm.script         MCM page builder                            [core]
  scripts/zm_fNN_<name>.script  one per feature                             [feature]
  configs/text/eng/ui_st_zm_core.xml                                        [core]
  configs/text/eng/ui_st_zm_fNN.xml                                         [feature]
fomod/                          FOMOD installer                             [core]
tests/harness.lua, run_tests.lua  offline Lua 5.1 harness                   [core]
tests/fNN_test.lua              feature tests (auto-run)                    [feature]
docs/ARCHITECTURE.md, README.md                                             [core]
docs/features/fNN.md                                                        [feature]
```

## Feature groups and file ownership

| Group (session) | Features |
|---|---|
| G1 casualty | F01 downed, F03 medics, F04 drag, F10 injuries |
| G2 triage | F02 triage |
| G3 marksman | F05 zeroing, F06 rangefinding |
| G4 comms | F07 callouts, F08 suppression, F09 IFF |

| ID | Script (stub exists) | Text | Doc |
|---|---|---|---|
| f01 | `zm_f01_downed.script` | `ui_st_zm_f01.xml` | `docs/features/f01.md` |
| f02 | `zm_f02_triage.script` | `ui_st_zm_f02.xml` | `docs/features/f02.md` |
| f03 | `zm_f03_medics.script` | `ui_st_zm_f03.xml` | `docs/features/f03.md` |
| f04 | `zm_f04_drag.script` | `ui_st_zm_f04.xml` | `docs/features/f04.md` |
| f05 | `zm_f05_zeroing.script` | `ui_st_zm_f05.xml` | `docs/features/f05.md` |
| f06 | `zm_f06_rangefinding.script` | `ui_st_zm_f06.xml` | `docs/features/f06.md` |
| f07 | `zm_f07_callouts.script` | `ui_st_zm_f07.xml` | `docs/features/f07.md` |
| f08 | `zm_f08_suppression.script` | `ui_st_zm_f08.xml` | `docs/features/f08.md` |
| f09 | `zm_f09_iff.script` | `ui_st_zm_f09.xml` | `docs/features/f09.md` |
| f10 | `zm_f10_injuries.script` | `ui_st_zm_f10.xml` | `docs/features/f10.md` |
| f14 | `zm_f14_fires.script` | `ui_st_zm_f14.xml` | `docs/features/f14.md` |
| f15 | `zm_f15_smoke.script` | `ui_st_zm_f15.xml` | `docs/features/f15.md` |
| f16 | `zm_f16_report.script` | `ui_st_zm_f16.xml` | `docs/features/f16.md` |
| f17 | `zm_f17_pulse.script` | `ui_st_zm_f17.xml` | `docs/features/f17.md` |
| f18 | `zm_f18_databook.script` | `ui_st_zm_f18.xml` | `docs/features/f18.md` |
| f19 | `zm_f19_map.script`, `zm_f19_map_ui.script` | `ui_st_zm_f19.xml` | `docs/features/f19.md` |
| f20 | `zm_f20_evac.script` | `ui_st_zm_f20.xml` | `docs/features/f20.md` |
| f21 | `zm_f21_still.script` | `ui_st_zm_f21.xml` | `docs/features/f21.md` |
| f22 | `zm_f22_orders.script` | `ui_st_zm_f22.xml` | `docs/features/f22.md` |
| f23 | `zm_f23_tripflare.script` | `ui_st_zm_f23.xml` | `docs/features/f23.md` |
| f24 | `zm_f24_orders.script` | `ui_st_zm_f24.xml` | `docs/features/f24.md` |
| f25 | `zm_f25_pouches.script` | `ui_st_zm_f25.xml` | `docs/features/f25.md` |
| f26 | `zm_f26_prisoners.script` | `ui_st_zm_f26.xml` | `docs/features/f26.md` |
| f27 | `zm_f27_bounds.script` | `ui_st_zm_f27.xml` | `docs/features/f27.md` |
| f28 | `zm_f28_ambush.script` | `ui_st_zm_f28.xml` | `docs/features/f28.md` |
| f29 | `zm_f29_raid.script` | `ui_st_zm_f29.xml` | `docs/features/f29.md` |
| f30 | `zm_f30_hold.script` | `ui_st_zm_f30.xml` | `docs/features/f30.md` |
| f31 | `zm_f31_compass.script`, `zm_f31_lens_ui.script` | `ui_st_zm_f31.xml` | `docs/features/f31.md` |
| f32 | `zm_f32_base.script` | `ui_st_zm_f32.xml` | `docs/features/f32.md` |

**A feature `fNN` may create/edit only** (under `00_Core/gamedata/` unless noted):

- `scripts/zm_fNN_*.script` (main script + helper modules, e.g. `zm_f02_ui.script`)
- `scripts/modxml_zm_fNN*.script` (DXML handlers)
- DLTX: `configs/mod_system_zm_fNN*.ltx` (new item/weapon sections, overrides),
  `configs/items/trade/mod_trade_<trader>_zm_fNN.ltx` (trader stock), and any other
  `configs/**/mod_<base>_zm_fNN*.ltx` next to its base file
- `configs/ui/ui_zm_fNN*.xml`, `configs/text/eng/ui_st_zm_fNN*.xml`
- `textures/ui/zm/fNN/**` (own icon textures; **never edit the shared vanilla icon atlas**;
  verify the per-section custom icon key against Modded Exes before relying on it)
- `sounds/zm/fNN/**`, `anims/zm_fNN*`
- repo root: `docs/features/fNN.md`, `tests/fNN_test.lua`

Everything else is shared and changed only by the parent session. If a feature
needs a core change, write a note in the shared notes folder instead of editing
core. Every string id, event, section, item and global a feature adds carries
its prefix (`zm_fNN_`, or `fNN_` for events).

## Feature contract

Each feature script defines a global table `zm_feature` (see any stub):

| Field | Type | Called |
|---|---|---|
| `id` | `"fNN"` | — |
| `name` | string id (`ui_mcm_menu_zm_fNN`) | — |
| `defaults` | `{ key = value }` | merged over MCM row `def`s; read with `zm_core.cfg` |
| `mcm_options()` | array of MCM rows | main menu, by `zm_mcm`; must not call `ui_mcm.get` |
| `on_enable()` | — | first update of every level/load while on, and when toggled on |
| `on_disable()` | — | only when the player toggles it off: undo effects now |
| `save(t)` | write plain data into `t` | every save |
| `load(t)` | read `t` (`{}` on new/old saves) | every load, **before** objects spawn |

Lifecycle rules:

- Register raw engine callbacks **only in the feature's `on_game_start()`**
  (vanilla `axr_main` deletes unused intercepts at `on_game_load`, so later
  registration fails). Start every handler with
  `if not zm_core.enabled(FID) then return end`.
- Register `zm_core.on(...)` listeners and `zm_core.tick(...)` once, also in
  `on_game_start()`; core skips them while the feature is off. Not in
  `on_enable` (it runs again after every level change → duplicates).
- Touch `db.actor`/world only from first update onward (`on_enable`, ticks,
  event handlers) — never in `on_game_start` or `load`.
- Never require another feature's module; talk through core events.

## Core API (`zm_core`)

Registry / config / logging

| Function | Notes |
|---|---|
| `features()` | ordered array `{ id, module }` for f01..f10 |
| `get_feature(id)` → table\|nil | the feature's `zm_feature`; logs once if missing |
| `enabled(id)` → bool | `true` for `"core"`/nil; `true` until settings are first read (at `load_state`; new games: first update) |
| `cfg(id, key)` → value | MCM `zm/<id>/<key>`, else defaults; nil for unknown keys |
| `refresh_settings()` | re-reads MCM; runs at `load_state`, first update and `on_option_change` |
| `log(owner, fmt, ...)` | always prints `[ZM][owner] ...` |
| `dbg(owner, fmt, ...)`, `is_debug()` | only when MCM `zm/core/debug` is on |
| `now()` | `time_global()` ms |
| `dist(a, b)` | vector distance, nil-safe |
| `VERSION`, `ACTOR_ID` (0), `LIMBS` | constants |

Events

| Function | Notes |
|---|---|
| `on(event, fn, owner)` | owner `"fNN"` or `"core"`; skipped while owner is disabled |
| `off(event, fn)` | |
| `emit(event, ...)` | each listener in `pcall`; errors logged as `[ZM][owner] listener error` |

Ticks

| Function | Notes |
|---|---|
| `tick(owner, interval_ms, fn(now_ms))` | driven by one shared `actor_on_update`; gated by owner; an erroring tick is logged and removed |
| `untick(owner, fn?)` | `fn` nil = all of owner's ticks |

Player downed state (F01 decides; core stores, broadcasts, saves)

| Function | Notes |
|---|---|
| `is_actor_downed()` | |
| `actor_downed_info()` → table\|nil | info given to `set_actor_downed`, plus `t` (ms) |
| `set_actor_downed(true, info)` | emits `actor_downed(info)` once |
| `set_actor_downed(false)` | emits `actor_revived(info)` |
| `set_actor_downed(false, nil, true)` | emits `actor_bled_out(info)` |

Wounded NPC registry (saved)

| Function | Notes |
|---|---|
| `mark_npc_downed(id_or_obj, bool, info)` | emits `npc_downed(id, info)` / `npc_revived(id, info)` |
| `is_npc_downed(id_or_obj)` | registry OR vanilla `xr_wounded.is_wounded` (online NPCs) |
| `downed_npcs()` → `{ [id] = info }` | copy |

Limb store (saved; actor key = `ACTOR_ID`; max 64 NPC entries, oldest evicted)

| Function | Notes |
|---|---|
| `LIMBS` | `head, torso, leftarm, rightarm, leftleg, rightleg` (BHS names) |
| `limb_from_bone(obj, bone_id)` → limb | exes `obj:bone_name()` pattern match, else stalker-skeleton numeric map, else `torso` |
| `add_limb_damage(id, limb, amount, bone_id?)` | emits `limb_damaged(id, limb, amount, bone_id)` |
| `get_limbs(id)` → `{ limb = rec }`\|nil | live table; rec = `{ dmg, bleed, fracture, bandaged, splinted }` |
| `set_limb(id, limb, field, value)` | creates the record if needed; any plain field |
| `clear_limbs(id)` | |

Core auto-records NPC limb damage from `npc_on_hit_callback` **for companions
only**, while F02, F03 or F10 is enabled. Player limb HP: when BHS is present
use `zzz_player_injuries.health / maxhp / timedhp` (plain globals, keys =
`LIMBS`); BHS's bone map `hitboxes` is local and not reachable.

Companions

| Function | Notes |
|---|---|
| `get_companions()` → `{ id, ... }` | from `axr_companions.companion_squads`, memoized 1 s |
| `is_companion(id_or_obj)` | `npcx_is_companion` info or squad membership |

Save/load: `m_data.zone_milsim = { v = 1, core = { actor_downed, actor_info,
downed, limbs }, f01 = {...}, ... }`. Other versions load clean (logged).
Registry/limb entries whose server object is gone are pruned at first update.

## Events

| Event | Args | Emitted by |
|---|---|---|
| `actor_downed` / `actor_revived` / `actor_bled_out` | info | core via `set_actor_downed` (F01; revive also F02/F03) |
| `npc_downed` / `npc_revived` | id, info | core via `mark_npc_downed` |
| `limb_damaged` | id, limb, amount, bone_id | core |
| `player_shot_npc` | npc, amount, bone_id | core (only when the engine did not report the hit) |
| `feature_toggled` | id, enabled | core |
| `limb_treated` | id, limb, kind (`"bandage"`, `"splint"`, `"tourniquet"`, ...) | F02 |
| `contact_spotted` | info `{ npc_id, dir_deg, dist_m, by_id }` | F07 |
| `suppressed` | power (0..1) | F08 |
| `friendly_fire` | victim_id, shooter_id | F09 |

Feature-private events use the `fNN_` prefix and are documented in `docs/features/fNN.md`.

## MCM

One entry **Zone Milsim** (`zm`): subpage `core` (`fNN_enabled` checkboxes,
`debug`), then subpages `f01`..`f10` from each `mcm_options()`. MCM builds
captions from the option id, so `zm_mcm` sets `hint = "zm_<page>_<id>"` on
option rows (not on desc/line/slide/title):

| What | String id |
|---|---|
| page | `ui_mcm_menu_zm` |
| subpage | `ui_mcm_menu_zm_<page>` |
| option caption / tooltip | `ui_mcm_zm_<page>_<id>` / `ui_mcm_zm_<page>_<id>_desc` |
| desc row | its own `text` id |

Each feature defines its ids in its own `ui_st_zm_fNN.xml` (`windows-1251`
header, ASCII-only). Missing ids show as raw keys (no crash); the test suite checks them.

## Testing

```
lua tests/run_tests.lua                       # Lua 5.1, from repo root
luac -p 00_Core/gamedata/scripts/*.script     # syntax
luac -o NUL -l -l <file>                      # every function < 200 locals
```

`tests/harness.lua` emulates the X-Ray loader (per-script environments, lazy
module load) with engine stubs. `run_tests.lua` auto-runs `tests/fNN_test.lua`
for each feature that has one, with the harness as global `H` (`H.test`, `H.eq`,
`H.ok`, `H.load_script`, `H.fire`, `H.set_mcm`, `H.make_npc`, ...). **Never edit
`harness.lua` or `run_tests.lua`**: define extra engine stubs inside your own
test file, per test, and clean them up. Lua 5.1 lives in `C:\Program Files (x86)\Lua\5.1\`.

## Reference paths (this machine, read-only)

| What | Path |
|---|---|
| MO2 / GAMMA | `C:\GAMMA` (profile `GAMMA HUDLESS`) |
| Game + Modded Exes | `C:\Anomaly` |
| Vanilla scripts / configs | `C:\Anomaly\unpacked_scripts\scripts`, `C:\Anomaly\unpacked_configs\configs` |
| Log | `C:\Anomaly\appdata\logs\xray_<user>.log` |
| BHS | `C:\GAMMA\mods\184- Body Health System - Grokitach` |
| MCM | `C:\GAMMA\mods\109- MCM Mod Configuration Menu - RavenAscendant` |
| Dynamic Suppression (disabled) | `C:\GAMMA\mods\xx-Dynamic Suppression - Victor` |
