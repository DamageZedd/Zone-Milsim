# Changelog

All notable changes to **Zone Milsim** are documented in this file.

## [Unreleased]

### Added
- **Real-Life Device Firmware & Operating Systems (`zm_f11_interactive_ui.script`, `zm_f11_ballistics.script`, `zm_f06_vector21_ui.script`, `zm_f06_rangefinding.script`, `zm_f13_hearing.script`):**
  - **Kestrel 5700X Elite (Applied Ballistics):** Exact real-life Main Screen (`E / W1/W2 gust bracket / Tgt [A-J] / Wind`), real Gear Menu tree (`Target Card A-J`, `Range Card`, `Gun Profile`, `Cal MV` & `Cal DSF` truing wizards, `Environment` with ISA Density Altitude & Speed of Sound, `LiNK Vector 21` sync, `System` MIL/MOA & metric/imperial switching), Red Capture button, and Bulb OFF/White/Red-NV backlight synced to Living Devices.
  - **Horus ATragMX v4 on Trimble Nomad:** Authentic two-column split-screen `Inputs` + `Solution` display (`Target A-D`, `Lat`, `Dir`, `WS1/WS2`, `WD`, `IA`, `TS`, `TR` alongside `Elev Abs/Rel + clicks`, `W1`, `W2`, `Lead`, `TOF`, `Vel`, `Mach` with transonic `<1.2 M` warning, and `Kinetic Energy J`), plus `GunList`, `Atmos`, `Range Card`, and `Truing Drop (Cal MV / Cal DSF)`.
  - **Safran Vectronix Vector 21 Nite:** Real dual-button (`[Home]` Dist, `[End]` Azi compass/inclinometer, `[Insert]` mode cycle) operating modes (`DIST`, `H/V` horizontal & height delta, `AZI+INCL`, `P2P 1->2` 3D target-to-target distance/bearing, and `niGT` dimmed NV LED) with an internal glowing red-LED binocular HUD overlay (`ui_zm_f06_vector21.xml`).
  - **3M Peltor ComTac V:** Added 5-level right-earcup ambient gain stepping (`MUTED`, `LVL 1-4`) and automatic double-hearing **Plug Mode** (97% blast attenuation when worn over foam earplugs).
  - Expanded automated Lua 5.1 unit test suite to **168 passing tests**.
- **X-Ray `.ogf` v4 Game Meshes & Baked PBR `.dds` Assets (`00_Core/gamedata/meshes/dynamics/zm/`, `00_Core/gamedata/textures/`):**
  - Exported binary-verified X-Ray OGF v4 world & HUD meshes for all 5 custom devices (`zm_kestrel_world.ogf`, `zm_kestrel_hud.ogf`, `zm_vector21_world.ogf`, `zm_ballistic_calc_world.ogf`, `zm_ballistic_calc_hud.ogf`, `zm_comtac_world.ogf`, `zm_f02_saline_world.ogf`).
  - Baked 1024×1024 DXT5 PBR albedo, X-Ray swizzled `_bump.dds`, `_bump#.dds`, and dedicated 512×512 LCD maps for all 5 models with full mipmap chains.
  - Added custom 3D-rendered inventory icon atlas (`ui_icon_zm_devices.dds`) and orthographic interactive faceplate textures (`ui_zm_kestrel_panel.dds`, `ui_zm_nomad_panel.dds`).
- **PDA-Style Interactive Mouse-Release Device Programming (`zm_f11_interactive_ui.script`, `ui_zm_f11_kestrel_prog.xml`, `ui_zm_f11_nomad_prog.xml`):**
  - Press `[H]` (configurable in MCM → F11) or Right-Click → Program to release your mouse cursor onto a clickable diegetic Kestrel 5700X or Trimble Nomad (Horus ATragMX) faceplate while holding your rifle in your right hand (`lh_lead_gun = true`).
  - **Kestrel 5700X:** Clickable Gear (modes), Red Capture (live wind/temp/pressure), Bulb (Living Devices OFF / White / Red NV-safe backlight sync), D-Pad, Enter (auto-dial F05 turrets / pull LRF), Power, and `5700X` Auto-Detect Rifle button.
  - **Trimble Nomad (ATragMX):** Clickable `GUN / ATMOS / TARGET / DOPE` touchscreen tabs and full physical Nomad keypad (Auto-Detect Rifle, Kestrel BT sync, Vector 21 RS-232 sync, Yellow `Fn` ×5 coarse stepping, manual MV/BC/Zero/Bore truing, moving-target lead, and one-click F05 0.1-MIL turret dialing).
- **Automatic Right-Hand Weapon & Ammo Ballistic Detection (`zm_f11_ballistics.script`):**
  - Automatically detects the equipped firearm (or primary rifle in slot 2/3 when holding a left-hand device), loaded ammo type, suppressor velocity factor, barrel wear, optic bore height, and F05 zero range against a milsim caliber/BC database, with per-weapon manual truing persisted across saves.
- **Wearable ComTac V Toggle & Field-Manual Tooltips (`zm_f13_hearing.script`, `ui_st_zm_f11.xml`, `ui_st_zm_f13.xml`, `ui_st_zm_f02.xml`):**
  - Added Wearable Devices style Right-Click Wear / Take Off toggle for `zm_comtac` and detailed step-by-step field-manual descriptions for all 5 devices.
  - Expanded Lua 5.1 unit test suite to **166 passing tests**.
- **Custom AAA 3D Device Source Models & 2K Textures (`assets/blend/`, `assets/textures/`, `docs/previews/`):**
  - **Kestrel 5700X Elite Ballistics** (`zm_kestrel_v8.blend`) — photo-exact FDE shell, open teardrop thermistor window + blue coil/bead, 6-blade impeller with 12 o'clock notch & Torx hub, curved-smile LCD bezel + live Zone Milsim metric ballistics texture, and all 10 individually sculpted recessed buttons.
  - **Safran Vectronix Vector 21 Nite LRF** (`zm_vector21_v7.blend`) — stealth-chine hexagonal housing, 3 wide concave U-shaped finger scoops on each flank, zero-twist flush `Dist`/`Azi` controls, deep anodized 42 mm objective barrels, Ø41 mm 8-fluted rear eyepieces, RS232 cap + tether wire, stainless D-rings, and underside tripod socket + data plate.
  - **Trimble Nomad Tactical Ballistic Computer / Horus ATragMX** (`zm_ballistic_calc_v2.blend`) — Tactical OD green hourglass polycarbonate chassis, wrap-around black shock bumpers with 6 rear flutes, recessed 3:4 portrait VGA live Horus ATragMX display, 22 individually sculpted domed keys, 6 indented chin speaker slots, rear vertical stylus garage + stylus, battery pack, and bottom I/O port bay.
  - **3M Peltor ComTac V Active Tactical Headset** (`zm_comtac_v4.blend`) — smooth helmet-clearance pebbled OD earcups, flush recessed AAA battery doors, contoured porous acoustic foam ambient mics, debossed `PELTOR` & curved `ComTac™ V` markings, wide rubberized headband with 11 indented inner cavities and debossed outer `PELTOR` lettering, upward-arching `∩` stainless clips, coaxial outward-flaring pivot arms & stainless wire bails, MT33 corrugated gooseneck boom mic, and coiled NATO TP-120 downlead plug.
  - **Baxter Viaflex 500 mL 0.9% NaCl IV Saline Bag** (`zm_f02_saline_v3.blend`) — photo-exact flexible clear PVC pouch with RF heat-welded flange & double seam beads, Boolean-punched oval top hanger eyelet + weld ring, internal 0.9% NaCl liquid volume with concave capillary meniscus, twin frosted bottom ports (amber-core cream medication port + royal-blue ribbed twist-off administration cap), and 2K transparent-alpha flexo ink label (`zm_saline_label_v3.png`).
- **Interactive Devices & Export Architecture Spec (`docs/superpowers/specs/2026-12-18-interactive-devices-and-export-spec.md`):**
  - Specified `.ogf`/`.dds` export pipeline, left-hand wearable-device operation alongside right-hand weapons, PDA-style mouse-release clickable button programming for Kestrel 5700X & Trimble Nomad ATragMX, Vector 21 LRF auto-link, automatic active weapon/ammo ballistic detection, and field-manual item tooltips.
- **Physical Handheld Device Pipeline (F11 / F06):**
  - Upgraded Kestrel 5700X, Ballistic Computer, and Vector 21 to physical handheld devices (`D_CUSTOM` 3D LCD cycling + binocular slot).
  - Integrated Living Devices dynamic `script_light` screen glow and Western Goods multi-page 3D LCD cycling.
- **Milsim Modules F01–F13:**
  - Complete implementation of all 13 modular features (Downed/Bleed-Out, Limb Triage/Blood/IV Saline/TQ Timer, AI Medics, Dragging, 0.1-MIL Scope Zeroing, Vector 21 Rangefinding, Tactical Callouts & Suppressive Orders, Suppression & Cover, IR IFF Strobes, Lasting Injuries, Precision Ballistics/DOPE/Atmospherics/Coriolis/Spin Drift, Mag Feel & Barrel Heat Mirage, and Hearing Trauma & Active ComTacs).
  - Full 164-case Lua 5.1 automated unit test suite (`tests/run_tests.lua`).
