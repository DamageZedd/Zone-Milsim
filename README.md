# Zone Milsim

Milsim-style addon for S.T.A.L.K.E.R. Anomaly 1.5.3 / G.A.M.M.A., inspired by Bellum:
go down instead of dying, limb-by-limb triage, AI medics, dragging wounded, scope zeroing,
rangefinding, companion callouts, suppression, IR friend-or-foe, lasting injuries.
Ten modules, each toggled in MCM -> Zone Milsim.

Status: core framework only; features are stubs.

## Requirements
- Anomaly 1.5.3 with **Modded Exes** (included in GAMMA)
- Optional: MCM, Body Health System (GAMMA)

## Install
MO2: install the archive (FOMOD) or add `00_Core` as a mod. Safe to add mid-game.

## Development
- Design: `docs/superpowers/specs/2026-12-18-zone-milsim-core-design.md`
- Architecture, core API and file ownership: `docs/ARCHITECTURE.md`
- Per-feature docs: `docs/features/`
- Tests: `lua tests/run_tests.lua` (Lua 5.1)
