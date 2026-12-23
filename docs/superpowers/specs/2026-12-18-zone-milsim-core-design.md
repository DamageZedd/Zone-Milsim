# Zone Milsim — Design (core + feature seams)

Date: 2026-12-18 · Status: approved 2026-12-18

## Intent

A milsim-flavoured addon for S.T.A.L.K.E.R. Anomaly 1.5.3 / GAMMA, inspired by the
casualty-care and marksmanship loop of the tactical shooter *Bellum*: getting hit
means going down and being dragged and patched up by your squad, not reloading a
save; long shots need range and zero; squadmates talk. Casualty features (downed
state, companion triage, AI medics, dragging) have essentially no existing Anomaly
mods, which is the main reason this exists.

The work is split: this design + a shared core is built first; then four parallel
sessions build feature groups in separate git worktrees and are merged afterwards.
So the core's real job is **clean seams**: shared state and events in one place,
and every feature owning its own files so merges never conflict.

## Decisions (made with the user)

| Topic | Decision |
|---|---|
| Name / prefix | **Zone Milsim**, file/ID prefix `zm_` |
| Engine | **Modded Exes required** (GAMMA ships them). Features may use exes-only callbacks (`bullet_on_update`, `bullet_on_impact`, exes `game_object` methods) without fallbacks. |
| Target | **GAMMA-first, plain Anomaly OK.** BHS, MCM, GAMMA meds, Dynamic Suppression are *soft* integrations: used when present, never required. |
| Packaging | **Homestead-style**: `00_Core/gamedata/...` (all 10 features, each toggleable) + `fomod/`. Room for later `01_*` patch folders. |
| Architecture | **Approach A**: `zm_core` (state, events, save, config, logging, tick scheduler) + static feature registry; the MCM page is built from each feature's own option list. |
| MCM | Optional (my call). Without MCM every feature is on with defaults. |

## Approaches considered

- **A. Core + registry + event bus (picked).** Shared state lives once; features
  interact only through core events; MCM page assembled from per-feature option
  lists, so no shared file is edited by feature sessions.
- **B. Independent scripts, conventions only.** Zero coupling, but 1/3/4/10 would
  each re-implement downed tracking and limb data and drift apart.
- **C. Features as plug-in tables inside `zm_core`.** Simplest wiring, but every
  session edits the same file → guaranteed merge conflicts. Rejected.

## Goals / non-goals / anti-goals

Goals
- One addon, 10 features, each independently toggleable at runtime in MCM.
- Core API covering: player-downed state, wounded-NPC registry, per-limb damage
  store (player + NPCs), companion list, save/load, config, logging, throttled ticks.
- Every feature owns its scripts, XML, LTX (via DLTX/DXML), textures, sounds, text.
- Loads cleanly with all stubs on; save/load safe from day one.

Non-goals (this phase)
- Implementing any feature behaviour (stubs only).
- Installing into GAMMA or pushing to GitHub (parent session does that).
- Russian or other localizations (English only; structure allows more).

Anti-goals
- Overriding vanilla files wholesale. Extension order: callbacks → DXML → DLTX →
  narrow monkey patch (preserving the original) → full override only as last resort,
  documented.
- A disabled feature that still costs per-frame time or changes gameplay.
- Saves that break when the mod or a feature is removed.

## Environment (read-only references, verified 2026-12-18)

| What | Path |
|---|---|
| MO2 instance (GAMMA) | `C:\GAMMA` (`ModOrganizer.exe`, `mods\`, active profile `GAMMA HUDLESS`) |
| Game root (Modded Exes in `bin\`, DX11/DX12 binaries dated 2026-12-16/17) | `C:\Anomaly` |
| Unpacked vanilla scripts (API reference) | `C:\Anomaly\unpacked_scripts\scripts` (414 files: `_g.script`, `axr_main.script`, `xr_wounded.script`, ...) |
| Unpacked vanilla configs | `C:\Anomaly\unpacked_configs\configs` |
| Game log | `C:\Anomaly\appdata\logs\xray_<user>.log` (newest `xray_*.log`) |
| Body Health System | `C:\GAMMA\mods\184- Body Health System - Grokitach\gamedata\scripts\zzz_player_injuries.script` |
| MCM | `C:\GAMMA\mods\109- MCM Mod Configuration Menu - RavenAscendant` |
| Dynamic Suppression (Victor) | `C:\GAMMA\mods\xx-Dynamic Suppression - Victor` — **installed but disabled** in active profile |
| Archive of downloaded mods | `D:\Stalker` (`D:\Stalker\G.A.M.M.A._Launcher_v8.6` holds only the launcher) |
| Lua 5.1 + luac | `C:\Program Files (x86)\Lua\5.1\` |
| User's prior mod (conventions) | `D:\docs\GitHub\Homestead` |

### Existing-mod findings that shape features

- **Suppression (F08)**: *Dynamic Suppression* (`nms_main.script`) already does
  player-side visual suppression (SSS DOF / PPE blur pulse from `bullet_on_update`
  and `bullet_on_impact`). It has **no aim/sway penalty and no NPC cover-seeking**.
  F08 therefore builds aim penalty + NPC cover behaviour, and only adds its own blur
  when `nms_main` is absent (detect the module).
- **BHS (F02, F10)**: per-limb player health lives in module globals
  `zzz_player_injuries.health`, `.maxhp`, `.timedhp` with keys `head, torso,
  leftarm, rightarm, leftleg, rightleg` (verified: plain globals at file lines 74/82/109).
  The bone→limb map `hitboxes` is **local** (line 607), so ZM keeps its own
  bone→limb mapping in core. Limp/shake
  helpers exist (`legs_limp`, `shaking_hands`). F02 reads/writes those when BHS is
  present; otherwise falls back to the core limb store.
- **Callbacks**: `actor_on_before_death(who_id, flags)` (set `flags.ret_value = false`
  to cancel death) is the F01 entry point. `npc_on_hit_callback(npc, amount, dir,
  who, bone_id)` and `npc_on_before_hit(npc, shit, bone_id, flags)` give NPC limb
  data. Vanilla `axr_main` deletes unused intercepts at `on_game_load`, so **raw
  engine callbacks must be registered in `on_game_start`**, never later.
- **Companions**: `axr_companions.companion_squads` (squad id → squad).
- **Wounded NPCs**: vanilla wounded state (`xr_wounded`) is the base for "downed
  companion" (F03/F04); medics extend vanilla help-wounded behaviour.

## Architecture

### Files

```
00_Core/gamedata/
  scripts/
    zm_core.script            core API (owned by core)
    zm_mcm.script             MCM page builder (owned by core)
    zm_f01_downed.script      ... one stub per feature ...
    zm_f10_injuries.script
  configs/text/eng/
    ui_st_zm_core.xml         core + MCM shared strings
    ui_st_zm_f01.xml ... ui_st_zm_f10.xml   one per feature
fomod/ info.xml, ModuleConfig.xml
docs/ARCHITECTURE.md          core-owned: core API, events, ownership rules, links
docs/features/fNN.md          one per feature, owned by that feature's session
```

### Feature contract

Each `zm_fNN_<name>.script` exposes a table `zm_feature`:

```lua
zm_feature = {
  id   = "f01",                -- fixed, matches registry
  name = "ui_mcm_zm_f01",      -- string id
  mcm_options = function() return { ...MCM option rows... } end,  -- optional
  defaults    = { key = value },   -- used when MCM absent; also MCM defs
  on_enable   = function() end,    -- toggled on (first update if enabled, or MCM)
  on_disable  = function() end,    -- toggled off: undo effects, clear timers
  save = function(t) end,          -- write plain data into t (core-owned sub-table)
  load = function(t) end,          -- read it back; t may be {} on old saves
}
```

- The registry is a **static list in `zm_core`** (`f01`→`zm_f01_downed`, ...). Core
  resolves modules by name, so no registration-timing problems and no shared file
  edits. Adding an 11th feature is a one-line core change.
- Raw engine callbacks: feature registers them in its own `on_game_start` and starts
  each with `if not zm_core.enabled("f01") then return end`. Core events and core
  ticks are gated automatically.
- Features never call each other. Cross-feature talk goes through core events.

### Core API (summary; full reference in ARCHITECTURE.md)

- Registry/config: `enabled(id)`, `cfg(id, key)`, `features()`.
- Events: `on(event, fn, owner_id)`, `off(event, fn)`, `emit(event, ...)`. Listeners
  run in `pcall`; errors are logged with owner and never break other listeners;
  listeners of disabled features are skipped.
- Ticks: `tick(owner_id, interval_ms, fn)` driven by one core `actor_on_update`,
  gated by feature enable, error-isolated.
- Player downed state: `is_actor_downed()`, `set_actor_downed(bool, info)`,
  `actor_downed_info()` → emits `actor_downed` / `actor_revived` / `actor_bled_out`.
- Wounded NPC registry: `mark_npc_downed(id, bool, info)`, `is_npc_downed(id_or_obj)`
  (registry OR vanilla wounded), `downed_npcs()` → emits `npc_downed` / `npc_revived`.
- Limb store: `LIMBS` (`head, torso, leftarm, rightarm, leftleg, rightleg`),
  `limb_from_bone(obj, bone_id)`, `add_limb_damage(id, limb, amount)`,
  `get_limbs(id)`, `set_limb(id, limb, field, value)`, `clear_limbs(id)`; per limb
  `{ dmg, bleed, fracture, bandaged, splinted }`. Core records NPC limb damage from
  `npc_on_hit_callback` for companions only (bounded), emits `limb_damaged`.
  Player limbs: actor id key; when BHS is present, features prefer BHS for HP.
- Companions: `get_companions()` (ids, memoized 1 s), `is_companion(obj_or_id)`.
- Save/load: one `m_data.zone_milsim = { v = 1, core = {...}, f01 = {...}, ... }`.
  Core prunes registry entries for dead/missing NPCs on load.
- Logging: `log(owner, fmt, ...)` always; `dbg(owner, fmt, ...)` only with MCM debug.
- Utils: `now()` (`time_global`), `dist(a, b)`.

### Core events (fixed names, owner documented)

| Event | Args | Emitted by |
|---|---|---|
| `actor_downed` | info | core (`set_actor_downed`, called by F01) |
| `actor_revived` | info | core (called by F01/F02/F03) |
| `actor_bled_out` | info | core (called by F01) |
| `npc_downed` / `npc_revived` | id, info | core (registry) |
| `limb_damaged` | id, limb, amount, bone_id | core |
| `limb_treated` | id, limb, kind | F02 |
| `contact_spotted` | info | F07 |
| `suppressed` | power | F08 |
| `friendly_fire` | victim_id, shooter_id | F09 |
| `feature_toggled` | id, enabled | core |

Feature sessions may add events prefixed `fNN_` (e.g. `f06_range_called`) and must
document them in their own `docs/features/fNN.md`.

### MCM layout

One mod entry **Zone Milsim** (`zm`): a `core` subpage (one enable checkbox per
feature + debug logging), then one subpage per feature built from its
`mcm_options()`. Paths: `zm/core/f01_enabled`, `zm/f05/<key>`. Never call
`ui_mcm.get` inside `on_mcm_load`. MCM builds option captions from the option
*id* (not the path), so `zm_mcm` sets `hint = "zm_<page>_<id>"`: page
`ui_mcm_menu_zm`, subpage `ui_mcm_menu_zm_<page>`, option `ui_mcm_zm_<page>_<id>`
(+ `_desc` tooltip). Details in ARCHITECTURE.md.
Each feature defines its own ids in its own `ui_st_zm_fNN.xml`; missing ids show
as raw keys, not crashes. Text XML: `windows-1251` header, ASCII-only content.

### Per-feature file ownership (rules)

For feature `fNN`, only these may be created/edited by that feature's session:
`scripts/zm_fNN_*.script`, `scripts/modxml_zm_fNN*.script` (DXML),
`configs/**/mod_*_zm_fNN*.ltx` (DLTX), `configs/ui/ui_zm_fNN*.xml`,
`configs/text/eng/ui_st_zm_fNN*.xml`, `textures/ui/zm/fNN/**`, `sounds/zm/fNN/**`,
`anims/zm_fNN*`, and `docs/features/fNN.md`.
Item icons: each feature ships its own icon texture under `textures/ui/zm/fNN/`;
never edit the shared vanilla icon atlas (exact per-section icon-texture key is
left to the builder to verify against Modded Exes).
Shared files (`zm_core.script`, `zm_mcm.script`, `ui_st_zm_core.xml`,
`docs/ARCHITECTURE.md`, README, fomod) are
changed only by the parent session; feature sessions request core changes as notes.

Feature groups: **G1 casualty** F01, F03, F04, F10 · **G2 triage** F02 ·
**G3 marksman** F05, F06 · **G4 comms** F07, F08, F09.

## Left to the builders (feature sessions)

- Crawl implementation for F01 (prone exists via the user's *Dorns Prone Fix*;
  decide whether to reuse it or force crouch + speed cap + camera).
- Zeroing mechanics for F05 (vanilla has no zero; likely reticle/HUD offset or
  ballistic tweak per scope — research first).
- NPC medic AI approach for F03 (vanilla `xr_help_wounded` extension vs custom
  scheme).
- Item sections (rangefinder, radio, IR strobe, splints) as DLTX `mod_system_zm_fNN.ltx`
  plus trader DLTX.

## Validation

`luac -p` + 200-local check on every script; offline Lua 5.1 harness that loads
`zm_core` and all stubs against engine stubs and runs register/toggle/save/load;
then a smoke boot in GAMMA (new game + save + load), checking the newest
`xray_*.log` for `[ZM]` errors and script errors. The repo is not installed into
GAMMA; how the smoke test is deployed is the user's call (see approval message).
