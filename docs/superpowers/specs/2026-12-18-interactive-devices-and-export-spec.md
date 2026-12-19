# Zone Milsim — Interactive Handheld Devices, Weapon Auto-Sync & X-Ray `.ogf` Export Spec

**Date:** 2026-12-18
**Status:** Approved Design Direction — Ready for Implementation
**Goal:** Export all 5 approved AAA Blender source models to S.T.A.L.K.E.R. Anomaly / G.A.M.M.A. (`.ogf` + baked PBR `.dds`) and implement authentic, military-simulation-grade interactive device operation modeled on **Western Goods**, **Living Devices**, **Wearable Devices**, and **Anomaly's interactive 3D PDA**.

---

## 1. Approved Source Models & Game Asset Export (`assets/blend/` → `00_Core/gamedata/`)

All 5 close-up AAA Blender 5.4 source models are approved and tracked in `assets/blend/`:

| # | Device | Source `.blend` | Game Item Section | Target `.ogf` Paths (HUD & World) |
|---|--------|-----------------|-------------------|-----------------------------------|
| 1 | **Kestrel 5700X Elite Ballistics** | `assets/blend/zm_kestrel_v8.blend` | `zm_kestrel` | `dynamics/zm/zm_kestrel_world.ogf` + `dynamics/zm/zm_kestrel_hud.ogf` |
| 2 | **Safran Vectronix Vector 21 Nite LRF** | `assets/blend/zm_vector21_v7.blend` | `zm_f06_lrf_pro` | `dynamics/zm/zm_vector21_world.ogf` + `dynamics/zm/zm_vector21_hud.ogf` |
| 3 | **Trimble Nomad / Horus ATragMX** | `assets/blend/zm_ballistic_calc_v2.blend` | `zm_ballistic_calc` | `dynamics/zm/zm_ballistic_calc_world.ogf` + `dynamics/zm/zm_ballistic_calc_hud.ogf` |
| 4 | **3M Peltor ComTac V Headset** | `assets/blend/zm_comtac_v4.blend` | `zm_comtac` | `dynamics/zm/zm_comtac_world.ogf` (+ wearable helmet/headgear attachment visual) |
| 5 | **Baxter Viaflex 500 mL IV Saline Bag** | `assets/blend/zm_f02_saline_v3.blend` | `zm_f02_saline` | `dynamics/zm/zm_saline_world.ogf` (+ medical use animation hook) |

### Export Pipeline Requirements
1. **Clean Game-Ready Retopo / LODs:** Preserve close-up hero silhouette, sculpted buttons, recessed optics, impeller blades, and clear PVC bag contours within Anomaly close-up HUD poly budgets (clean triangulated manifold meshes, split sharp edges).
2. **Baked PBR `.dds` Textures:** Bake albedo (`DXT5`), normal + specular (`_bump.dds`), and green-channel roughness/error map (`_bump#.dds`) into `00_Core/gamedata/textures/zm/`, plus dynamic multi-page LCD UI shaders (`ui_zm_kestrel_screen`, `ui_zm_nomad_screen`, `ui_zm_vector21_reticle`).
3. **Armature & Bone Compatibility:**
   - Standard **Barry's Devices of Anomaly Redone / Western Goods / Living Devices / Wearable Devices** left-hand detector/device rig (`wpn_body`, `screen_bone`, `light_bone_1`, left-hand grip pivot).
   - Separate screen surface material slot bound to dynamic 3D UI / `CUI3DStatic` / `ui_pda` render target or Western Goods multi-page shader so the screen updates live and illuminates in the dark via Living Devices `script_light`.

---

## 2. Left-Hand Hold + Right-Hand Weapon Ergonomics (Wearable Devices Style)

- **Dual-Wield Left-Hand Operation:** Like Anomaly's detector slot and **Wearable Devices**, pulling out the **Kestrel 5700X**, **Trimble Nomad (ATragMX)**, or **Vector 21 Nite** holds the physical device in the **left hand** while keeping your **rifle/weapon ready in your right hand** (compatible with one-handed/rifle-lowered detector stance; automatically lowers cleanly on sprint/ADS/reload).
- **Wearable ComTac V (`zm_comtac`):** Functions as a wearable tactical earpiece/headset (slot/toggleable wearable attachment) providing active gunshot attenuation + ambient sound amplification, low-battery/power toggle, and seamless compatibility with F13 hearing trauma.
- **Physical IV Saline Bag (`zm_f02_saline`):** Displays the physical 500 mL Baxter Viaflex bag during F02 timed fluid-resuscitation treatment and world drops.

---

## 3. PDA-Style Mouse-Release Interactive Programming (Real-Life Operation)

Complex ballistic devices (**Kestrel 5700X** and **Trimble Nomad / Horus ATragMX**) MUST NOT be static read-only displays. Just like **Anomaly's interactive 3D PDA**, when holding the device up in your left hand:

- **Toggle Focus / Cursor Mode:** Pressing **Zoom / Interact / Middle-Click (configurable in MCM)** brings the device closer to the eye and **releases the mouse cursor**, allowing the player to **directly click physical device buttons (and Nomad touchscreen fields)** to program the device as it works in real life! Pressing `ESC` / `RMB` / toggle key immediately releases cursor and returns control to the weapon.
- **Kestrel 5700X Elite Ballistics — Clickable Real-Life Controls:**
  - **Power (`⏻`):** Turn unit on/off (conserves battery, toggles Living Devices glow).
  - **Backlight (Bulb):** Cycle `OFF → White Low → Red NV-Safe` backlight (drives live `script_light` color & intensity).
  - **Gear / Menu:** Switch between `Ballistics Main`, `Environment (Temp / Pressure / Density Altitude / Humidity)`, `Wind Capture`, `Target Card`, and `Gun Profile`.
  - **Capture (Red Dash):** Live-sample current in-game wind speed, wind direction (relative to player facing!), temperature, barometric pressure, and altitude.
  - **D-Pad (`▲ ▼ ◄ ►`) + Center `Enter`:** Step target range (`±10 m` / `±1 m`), target wind clock (`1–12 o'clock`), target inclination angle, compass azimuth (for Coriolis & Eötvös), or cycle saved Gun Profiles (`Gun 1..N`).
  - **Real-Time Live Output:** Elevation (`E` in MIL + 0.1-MIL clicks), Windage (`W` in MIL, L/R + gust bracket), Lead, Density Altitude, and one-click sync to F05 scope turret or DOPE card.
- **Trimble Nomad / Horus ATragMX — Clickable Touchscreen & Keypad Programming:**
  - **Full 4-Tab Interactive Solver:**
    1. **Gun Card:** Caliber, Bullet Weight (gr), Ballistic Coefficient (`G1`/`G7`), Muzzle Velocity (`m/s`), Bore Height (`cm`), Barrel Twist & Direction (`R`/`L` for Spin Drift), Zero Range (`m`), Click Value (`0.1 MIL` / `0.25 MOA`), and **Auto-Detect Active Weapon** button.
    2. **Atmos Card:** Temperature (°C), Station Pressure (hPa), Humidity (%), Altitude (m) — manually editable or **Sync from Kestrel** (if carrying a Kestrel 5700X).
    3. **Target Card:** Distance (m), Azimuth (° true for Coriolis/Eötvös), Inclination (°), Wind Speed 1/2 (m/s) & Wind Clock, Target Speed (m/s) — manually editable or **Sync from Vector 21 LRF** (if carrying a Vector 21).
    4. **DOPE / Range Card:** Generates a full multi-range table (`100 m – 1200 m` in `50 m` / `100 m` steps) showing Elevation MIL, Windage MIL, Spin Drift, Coriolis, Time of Flight, and Remaining Velocity/Energy — with clickable rows to push directly to your scope zero or printable kneeboard/DOPE sheet.
  - **Interactive Physical Keys:** Clickable `Fn`, numeric/arrow D-pad, `Enter`, `Power`, and screen soft-buttons matching the physical Trimble Nomad keypad.
- **Vector 21 Nite LRF — Real-Life Dual-Button Operation:**
  - **`Dist` Button (LMB / Key):** Fires Class 1M eye-safe laser, returns exact **Slope Distance**, **Horizontal Equivalent Distance**, and **Inclination Angle** on the internal red LED reticle / readout.
  - **`Azi` Button (RMB / Key):** Samples digital magnetic compass **Azimuth (°)** and elevation angle.
  - **Auto-Link (LiNK / RS-232):** Automatically pushes the last lased `(range, inclination, azimuth)` straight into the Kestrel 5700X and Trimble Nomad ATragMX Target Card!

---

## 4. Automatic Right-Hand Weapon & Ammo Detection

When the player equips a firearm in their right hand (or presses **"Auto-Detect Weapon"** on the Kestrel / ATragMX):
1. Inspect `db.actor:active_item()` (falling back to primary rifle slots 2/3 if holstered) and read its exact `section`, upgrades, suppressor attachment state, condition, and currently loaded ammo section (`wpn:get_ammo_type()`).
2. Read live Anomaly LTX parameters (`bullet_speed`, `k_air_resistance`, `k_ap`, `k_disp`, `silencer_bullet_speed`, scope `zoom_factor` / zero step) and combine with a curated **real-world milsim caliber/cartridge ballistic database** (5.45×39, 5.56×45 M855/Mk262, 7.62×39, 7.62×51 M80/M118LR, 7.62×54R 7N1/7N14, 9×39 SP-5/SP-6, .300 Win Mag, .338 Lapua Magnum, .50 BMG, 12.7×55, etc.) for authentic:
   - **G1 / G7 Ballistic Coefficient**
   - **Bullet Weight (grains)** & **Caliber Diameter**
   - **Barrel Twist Rate & Direction** (for accurate Spin Drift)
   - **Optic Bore Height** (iron / red dot / LPVO / high sniper rail)
   - **Suppressor & Barrel Condition Velocity Adjustment**
3. Auto-populate the active Gun Profile in the Kestrel 5700X and Trimble Nomad ATragMX — while preserving **manual shooter truing** (players can override MV, BC, or zero range per weapon ID and persist those trued profiles across saves!).

---

## 5. Comprehensive Field-Manual Tooltips & In-Game Documentation

Every Zone Milsim device (`zm_kestrel`, `zm_f06_lrf_pro`, `zm_ballistic_calc`, `zm_comtac`, `zm_f02_saline`) must include clear, structured, milsim-authentic item tooltips (`st_zm_*_descr` in `eng` XML) detailing:
- Real-world purpose & physical specs
- Exact controls (equip left-hand with rifle, enter mouse-click programming mode, capture wind/atmos, lase range/azimuth, sync devices)
- Step-by-step sniper workflow: **1. Detect Weapon → 2. Kestrel Capture Atmos/Wind → 3. Vector 21 Lase Target (`Dist`/`Azi`) → 4. Program/Read Hold on Kestrel or ATragMX → 5. Dial F05 0.1-MIL Turrets & Engage**.
