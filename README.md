# Zone Milsim

Tactical milsim overhaul for **S.T.A.L.K.E.R. Anomaly 1.5.3 / G.A.M.M.A.**, combining casualty/triage medicine, precision long-range ballistics with physical handheld instruments, active hearing protection, magazine feel & barrel heat mirage, suppression, and squad comms. All 13 modules are independently configurable via **MCM → Zone Milsim**.

## Modules (18 Features)

| ID | Module | Summary |
|----|--------|---------|
| **F01** | Downed & Bleed-Out | Go down instead of dying instantly (player & companions), prone lock, bleed-out timer, BHS limb preservation, Ironman/Azazel safe. |
| **F02** | Limb Triage & Blood/IV | Look at a wounded limb and tap the use key to treat it. Per-limb arterial/internal/minor bleeding, tourniquet timers, blood volume, 500 mL IV saline transfusion, timed treatments, BHS integration. |
| **F03** | AI Medics | Companion and friendly NPC medics claim, approach, revive, and treat downed/injured squadmates. |
| **F04** | Casualty Dragging | Hold the use key to drag downed allies out of the line of fire to cover before triage. |
| **F05** | Scope Zeroing & 0.1-MIL Turrets | Click-by-click elevation/windage zeroing with real trajectory pitch adjustment, 3D scope dials your hand pinches and twists, and true-to-life brightness controls for red dots. |
| **F06** | Rangefinding & Vector 21 LRF | Self-estimation progression, spotter companion callouts, and physical **Safran Vectronix Vector 21 Nite** laser rangefinder integration. |
| **F07** | Tactical Callouts & Suppressive Orders | Compass/clock enemy contact callouts over voice/radio and squad suppressive fire orders. |
| **F08** | Suppression & Cover | Bullet fly-by and impact suppression, recoil scaling, blur (Dynamic Suppression compatible), and AI cover reaction. |
| **F09** | IR Friend-or-Foe & FF Discipline | NVG-visible IR strobes on companions, friendly-fire strike tracking, and goodwill penalties. |
| **F10** | Lasting Injuries | Post-revive limp and weapon aim shake until treated with medkit, medic, or surgery. |
| **F11** | Precision Ballistics & Handheld Devices | Full atmospheric density, wind drift, Coriolis, Eötvös, spin drift, weapon resting, spotter splash calls, and physical **Kestrel 5700X** & **Trimble Nomad (ATragMX)** handheld devices (`D_CUSTOM` 3D LCD cycling + Living Devices dynamic screen light). |
| **F12** | Magazine Feel & Barrel Heat | Quick magazine weight/round-count feel checks and sustained-fire barrel heat accumulation with optic mirage. |
| **F13** | Hearing Trauma & Active ComTacs | Unsuppressed gunfire acoustic trauma/ringing with attenuation from earplugs and **3M Peltor ComTac V** active headsets. |
| **F14** | Call for Fire | Lase a target with the Vector 21 and call a mortar crew over the radio: first round, correction, fire for effect. |
| **F15** | Smoke That Hides | Smoke grenades block the view of enemies and companions and lie along the wind. |
| **F16** | After-Action Report | A page after each fight: rounds, hits, longest hit, bleeding time, hits on friends, who saved you, what to train. |
| **F17** | Pulse | Running, load, wounds and fire drive it up; heartbeats and breathing move the sights while you aim. |
| **F18** | Data Book | A notebook of the true elevations of your rifles, without a battery. |
| **F19** | Map & Compass | A paper map with a grid that does not show where you are; bearings to landmarks do. |
| **F20** | Casualty Evacuation | Down twice: drag him to the pickup, mark it with smoke, hold it. |
| **F21** | Keeping Still | Harder to see while you do not move; a companion keeps watch and reports. |
| **F22** | Squad Orders by Map | Click a place on the paper map: your companions go there and take post. |
| **F23** | Trip Flare | A wire across the path; whoever walks into it stands in white light. |
| **F24** | Mission Orders | Your jobs as orders of five paragraphs at the paper map, with rally point and smoke as the signal to fall back. |
| **F25** | Vest and Pack | Quick reloads as long as the pouches hold magazines; after that you dig in the pack. |
| **F26** | Prisoners | Question wounded enemies; a dressed wound buys the truth. Take them along and hand them over at a camp. |
| **F27** | Fire and Movement | One part covers, the other moves; one key held switches. |
| **F28** | Ambush | The squad lies beside a path and waits for your first shot. |
| **F29** | Raid With a Plan | Scout an objective, set H-hour, squad and mortar start together. |
| **F30** | Hold the Point | Prepare a place, then hold it against three waves. |
| **F31** | Compass in the Hand | A US lensatic compass: read bearings at the chest, or sight on a target and read them in the lens. |
| **F32** | Forward Base | Carry a radio and sandbags to a place and dig in: supplies and bearers for you, a target for them. |

## Milsim Boot Camp

![The gate of the boot camp](docs/previews/boot_camp_gate.jpg)

A training camp on its own map, reached from the main menu and the pause menu: a 1000 m firing range with pop-up and moving targets, a kill house, an aid post, a street for squad and night work, and seventeen lessons, each ending in a timed drill. Your running game is saved before you leave and loaded when you come back. The map uses the base game's textures and grass.

## Custom AAA 3D Device Models (`assets/blend/`)

All 5 high-detail close-up first-person Blender source models (`assets/blend/` + 2K textures in `assets/textures/`) are **approved**:

1. **Kestrel 5700X Elite Ballistics** (`assets/blend/zm_kestrel_v8.blend`) — Approved
2. **Safran Vectronix Vector 21 Nite LRF** (`assets/blend/zm_vector21_v7.blend`) — Approved
3. **Trimble Nomad Tactical Ballistic Computer / ATragMX** (`assets/blend/zm_ballistic_calc_v2.blend`) — Approved
4. **3M Peltor ComTac V Active Tactical Headset** (`assets/blend/zm_comtac_v4.blend`) — Approved
5. **Baxter Viaflex 500 mL 0.9% NaCl IV Saline Bag** (`assets/blend/zm_f02_saline_v3.blend`) — Approved

| Kestrel 5700X | Vector 21 Nite |
|---|---|
| ![Kestrel 5700X](docs/previews/compare_kestrel_side_by_side.png) | ![Vector 21 Nite](docs/previews/compare_vector21_side_by_side.png) |

| Trimble Nomad (ATragMX) | 3M Peltor ComTac V |
|---|---|
| ![Trimble Nomad](docs/previews/compare_nomad_side_by_side.png) | ![3M Peltor ComTac V](docs/previews/compare_comtac_side_by_side.png) |

| Baxter Viaflex 500 mL IV Saline Bag |
|---|
| ![Baxter Viaflex 500 mL IV Saline Bag](docs/previews/compare_saline_side_by_side.png) |

See the **[Operator's Field Guide & Getting Started](docs/FIELD_GUIDE.md)** for full step-by-step instructions on buying/spawning devices, inventory slots (`Slot 8` Detector / `Slot 4` Binocular), PDA-style mouse-release programming (`[H]`), and executing a 600 m+ sniper kill-chain.

All 5 models are exported as un-baked, full-quality X-Ray OGF v4 HUD & World meshes (`00_Core/gamedata/meshes/dynamics/zm/`) backed by 23 lossless dedicated high-res `.dds` textures, custom 30-phalanx finger-mapped `.omf` animations (`hud_animation/` & `hud_hands_animation/`), custom 3D inventory icons (`ui_icon_zm_devices.dds`), left-hand wearable-device rigs (`lh_lead_gun = true`), Zone-wide DLTX trader supplies, Debug Spawner `Items (Device)` / `Items (Medical)` integration, and field-manual item tooltips. See [docs/superpowers/specs/2026-12-18-interactive-devices-and-export-spec.md](docs/superpowers/specs/2026-12-18-interactive-devices-and-export-spec.md) for the technical spec.

## Requirements
- S.T.A.L.K.E.R. Anomaly 1.5.3 with **Modded Exes** (included in G.A.M.M.A.)
- Optional / Integrated: MCM, Body Health System (G.A.M.M.A.), Western Goods, Living Devices, Wearable Devices, Dynamic Suppression

## Install
Install via Mod Organizer 2 using the FOMOD installer or add `00_Core` directly as a mod. Safe to add mid-game.

## Development & Tests
- Architecture & core API: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- Per-feature documentation: `docs/features/`
- What could come next: [docs/IDEAS.md](docs/IDEAS.md)
- Run unit test suite (Lua 5.1):
  ```bash
  lua tests/run_tests.lua
  ```
