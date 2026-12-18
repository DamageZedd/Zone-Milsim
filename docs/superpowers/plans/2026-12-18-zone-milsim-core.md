# Zone Milsim Core Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the Zone Milsim shared core (`zm_core`, `zm_mcm`, 10 feature stubs, localization, docs) that loads cleanly in GAMMA with all stubs on.

**Architecture:** `zm_core.script` owns state, events, ticks, save/load and a static registry of feature modules; each `zm_fNN_*.script` exposes a `zm_feature` table; `zm_mcm.script` builds one MCM page from the registry. Tested offline with a Lua 5.1 harness that emulates X-Ray's per-script environments and lazy module loading.

**Tech Stack:** Lua 5.1 (X-Ray scripts), MCM, Modded Exes callbacks, `C:\Program Files (x86)\Lua\5.1\lua.exe` + `luac.exe` for tests.

**Spec:** `docs/superpowers/specs/2026-12-18-zone-milsim-core-design.md`

## Global Constraints

- Prefix `zm_` on every script and string id; feature ids `f01`..`f10`.
- Modded Exes required; MCM, BHS, Dynamic Suppression optional (guard every access).
- Raw engine callbacks registered only in `on_game_start`.
- Save blob `m_data.zone_milsim = { v = 1, core = {...}, fNN = {...} }`, plain data only.
- Text XML: `windows-1251` header, ASCII-only.
- Every function < 200 locals; `luac -p` clean.
- Package root `00_Core/gamedata/`.

## Review Focus

- Saves from before the mod existed (`m_data.zone_milsim == nil`) and with a newer/unknown `v` → load with empty state, no error.
- A feature module missing or throwing in `on_enable`/listener/tick → logged with owner, other features keep running.
- MCM absent (`ui_mcm == nil`) → all features enabled, `cfg` returns defaults.
- Toggling a feature off mid-game → its ticks and event listeners stop firing immediately; `on_disable` called once.
- Registry entries for NPC ids that no longer exist after load → pruned, no crash.

---

### Task 1: Harness + core registry, config, logging, events, ticks

**Files:**
- Create: `tests/harness.lua` (engine stubs + X-Ray-style script loader), `tests/run_tests.lua`
- Create: `00_Core/gamedata/scripts/zm_core.script`

**Interfaces:**
- Produces (zm_core): `FEATURES` (ordered list `{id="f01", module="zm_f01_downed"}`...), `features()`, `get_feature(id)`, `enabled(id)`, `cfg(id, key)`, `log(owner, fmt, ...)`, `dbg(owner, fmt, ...)`, `on(event, fn, owner)`, `off(event, fn)`, `emit(event, ...)`, `tick(owner, interval_ms, fn)`, `untick(owner, fn)`, `now()`, `dist(a, b)`, `refresh_settings()`.
- Harness: `load_script(name)` loads `00_Core/gamedata/scripts/<name>.script` into an env whose `__index` is `_G`; `_G` lazily loads unknown names that match a script file; stubs `printf`, `time_global`, `RegisterScriptCallback`, `ui_mcm` (switchable nil/table), `db.actor`, `level`, `alife`, `axr_companions`.

- [ ] Write tests: registry lists 10 features; enabled defaults true without MCM; MCM value false disables feature; `cfg` falls back to feature defaults; emit skips disabled owner; emit isolates erroring listener (second still called, error logged with owner); tick interval + gate.
- [ ] Run `lua tests/run_tests.lua` → fails (no zm_core).
- [ ] Implement zm_core part 1. Toggle changes call feature `on_enable`/`on_disable` via pcall and emit `feature_toggled`. One `actor_on_update` drives ticks.
- [ ] Run tests → pass. Commit.

### Task 2: Core state: downed, wounded registry, limbs, companions, save/load

**Files:** Modify `zm_core.script`, `tests/run_tests.lua`.

**Interfaces:**
- Produces: `is_actor_downed()`, `set_actor_downed(bool, info, bled_out)`, `actor_downed_info()`; `mark_npc_downed(id, bool, info)`, `is_npc_downed(id_or_obj)`, `downed_npcs()`; `LIMBS`, `limb_from_bone(obj, bone_id)`, `add_limb_damage(id, limb, amount, bone_id)`, `get_limbs(id)`, `set_limb(id, limb, field, value)`, `clear_limbs(id)`; `get_companions()`, `is_companion(obj_or_id)`; `save_state(m_data)`, `load_state(m_data)`.
- Limb record: `{ dmg=0, bleed=0, fracture=false, bandaged=false, splinted=false }`. Limb store capped at 64 NPC entries (oldest evicted; actor never evicted).

- [ ] Write tests: actor downed emits events; NPC registry + events; limb_from_bone names (`bip01_head`→head, `bip01_l_calf`→leftleg, `bip01_r_forearm`→rightarm, unknown→torso); limb store cap 64; save/load roundtrip incl. feature tables; load nil + future version; load prunes missing NPCs; companions memo.
- [ ] Run → fail. Implement. Register `npc_on_hit_callback` (companions only → `add_limb_damage`), `save_state`, `load_state`, `actor_on_first_update` (call `on_enable` for enabled features), `on_option_change` in `on_game_start`.
- [ ] Run → pass. Commit.

### Task 3: MCM builder, 10 stubs, localization

**Files:** Create `zm_mcm.script`, `zm_f01_downed`, `zm_f02_triage`, `zm_f03_medics`, `zm_f04_drag`, `zm_f05_zeroing`, `zm_f06_rangefinding`, `zm_f07_callouts`, `zm_f08_suppression`, `zm_f09_iff`, `zm_f10_injuries` (`.script`), `configs/text/eng/ui_st_zm_core.xml`, `ui_st_zm_f01.xml`..`ui_st_zm_f10.xml`.

**Interfaces:**
- `zm_mcm.on_mcm_load()` returns `{ id="zm", gr={ core subpage (fNN_enabled checks, debug check), one subpage per feature with its `mcm_options()` rows } }`.
- Stub: `zm_feature` with id, defaults `{}`, `mcm_options` returning one `desc` row, `on_enable`/`on_disable` logging via `zm_core.dbg`, `save`/`load` storing `t.stub_v = 1`.

- [ ] Write tests: MCM tree shape (11 subpages `core`,`f01`..`f10`; no `ui_mcm.get` during build); all stubs load and toggle; every MCM text id has a `<string id>` in the XML files.
- [ ] Run → fail. Implement. Run → pass. `luac -p` all scripts; `luac -l -l` local counts < 200. Commit.

### Task 4: Docs + packaging

**Files:** `docs/ARCHITECTURE.md`, `docs/features/f01.md`..`f10.md`, `README.md`, `fomod/info.xml`, `fomod/ModuleConfig.xml`, `.gitattributes`.

- [ ] ARCHITECTURE: core API reference (signatures from Tasks 1–2), events table, feature contract, per-feature ownership + group map, MCM id rules, test commands, install-path references. Commit.

### Task 5: In-game smoke test

- [ ] With user approval (given): junction `C:\GAMMA\mods\Zone Milsim (dev)` → `00_Core`; enable in `GAMMA HUDLESS` modlist (backup first). User launches: load/new game, open MCM page, toggle a feature, save, load.
- [ ] Read newest `xray_*.log` for `[ZM]`, `SCRIPT ERROR`, `FATAL`. Fix and repeat.
- [ ] Remove junction, restore modlist. Commit fixes.
