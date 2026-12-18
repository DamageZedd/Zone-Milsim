# Changelog

All notable changes to **Zone Milsim** are documented in this file.

## [Unreleased]

### Added
- **Custom AAA 3D Device Source Models & 2K Textures (`assets/blend/`, `assets/textures/`, `docs/previews/`):**
  - **Kestrel 5700X Elite Ballistics** (`zm_kestrel_v8.blend`) — photo-exact FDE shell, open teardrop thermistor window + blue coil/bead, 6-blade impeller with 12 o'clock notch & Torx hub, curved-smile LCD bezel + live Zone Milsim metric ballistics texture, and all 10 individually sculpted recessed buttons.
  - **Safran Vectronix Vector 21 Nite LRF** (`zm_vector21_v7.blend`) — stealth-chine hexagonal housing, 3 wide concave U-shaped finger scoops on each flank, zero-twist flush `Dist`/`Azi` controls, deep anodized 42 mm objective barrels, Ø41 mm 8-fluted rear eyepieces, RS232 cap + tether wire, stainless D-rings, and underside tripod socket + data plate.
  - **Trimble Nomad Tactical Ballistic Computer / Horus ATragMX** (`zm_ballistic_calc_v2.blend`) — Tactical OD green hourglass polycarbonate chassis, wrap-around black shock bumpers with 6 rear flutes, recessed 3:4 portrait VGA live Horus ATragMX display, 22 individually sculpted domed keys, 6 indented chin speaker slots, rear vertical stylus garage + stylus, battery pack, and bottom I/O port bay.
  - **3M Peltor ComTac V Active Tactical Headset** (`zm_comtac_v4.blend`) — smooth helmet-clearance pebbled OD earcups, flush recessed AAA battery doors, contoured porous acoustic foam ambient mics, debossed `PELTOR` & curved `ComTac™ V` markings, wide rubberized headband with 11 indented inner cavities and debossed outer `PELTOR` lettering, upward-arching `∩` stainless clips, coaxial outward-flaring pivot arms & stainless wire bails, MT33 corrugated gooseneck boom mic, and coiled NATO TP-120 downlead plug.
  - **500 mL 0.9% NaCl IV Saline Bag** (`zm_f02_saline_wip.blend`) — initial WIP source model & medical label texture.
- **Physical Handheld Device Pipeline (F11 / F06):**
  - Upgraded Kestrel 5700X, Ballistic Computer, and Vector 21 to physical handheld devices (`D_CUSTOM` 3D LCD cycling + binocular slot).
  - Integrated Living Devices dynamic `script_light` screen glow and Western Goods multi-page 3D LCD cycling.
- **Milsim Modules F01–F13:**
  - Complete implementation of all 13 modular features (Downed/Bleed-Out, Limb Triage/Blood/IV Saline/TQ Timer, AI Medics, Dragging, 0.1-MIL Scope Zeroing, Vector 21 Rangefinding, Tactical Callouts & Suppressive Orders, Suppression & Cover, IR IFF Strobes, Lasting Injuries, Precision Ballistics/DOPE/Atmospherics/Coriolis/Spin Drift, Mag Feel & Barrel Heat Mirage, and Hearing Trauma & Active ComTacs).
  - Full 164-case Lua 5.1 automated unit test suite (`tests/run_tests.lua`).
