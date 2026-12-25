# Changelog

All notable changes to **Zone Milsim** are documented in this file.

## [Unreleased]

### Added: fire support, smoke, after-action report
- **Call for fire (F14):** lase a target with the Vector 21 and press the order key: a mortar crew fires one round. Lase the strike, send the correction, then six rounds for effect. 60 to 500 m, 15,000 RU, then 12 hours without rounds.
- **Smoke that hides (F15):** the game's smoke grenade now hides what is behind it, from enemies and companions. It lies along the wind for 40 s. Some traders sell it.
- **After-action report (F16):** when a fight is over a page shows rounds and hits, longest hit, enemies down, time spent bleeding, hits on friends, who saved you, and what to train.

### Added: pulse and data book
- **Pulse (F17):** running, load, wounds and incoming fire drive it up, and while you aim each heartbeat and breath moves the sights. Rest, crouch or brace the weapon.
- **Data book (F18):** a notebook that writes down the true elevation of every shot whose impact was seen. Read it with the rifle in hand; it needs no battery.

### Added: map and compass, casualty evacuation, observation post
- **Map and compass (F19):** a paper map with a 100 m grid that does not know where you are. Look at a landmark, open the map (`M`), click the landmark: a line leads back to you, two lines cross where you stand. Marks, distances, mortar targets by map. The PDA no longer shows your own position (option).
- **Casualty evacuation (F20):** a companion who goes down twice in a short time cannot walk any more. Drag him to the pickup named by grid reference, mark it with smoke and hold it until the bearers are there.
- **Squad orders by map (F22):** click a place on the paper map and your companions go there, take post and report; one part covers while the other moves.
- **Trip flare (F23):** set it across a path with **Set it here**; whoever walks into the wire stands in white light for most of a minute.
- **Weapons come back** after dragging or being revived, also with mods that put empty hands into their place (Wearable Devices).
- **Keeping still (F21):** crouch or lie flat without moving and you are noticed much later; a companion beside you reports what he sees.

### Added: mission orders, vest and pack, prisoners
- **Mission orders (F24):** your jobs as orders of five paragraphs at the paper map: enemy as a report with a time on it, target grid, support, signal. Mark a rally point; smoke at your feet in a fight sends the squad back there. A page sums the job up.
- **Vest and pack (F25):** six magazines in the vest reload as quickly as ever. After that you put the weapon down and dig in the pack. In a lull the pouches fill up again while you stay where you are.
- **Prisoners (F26):** question wounded enemies. Dress the wound first and you get the truth, otherwise perhaps a lie or silence. What they say goes on the map. A bandaged prisoner can be taken along with his hands up and handed over at a camp of your side: money at once, a full report two hours later. Leave him unguarded and he runs.
- **Wet, cold hands:** two minutes in heavy rain and your hand turns the scope dials much slower; under a roof it warms up. Option in F05.
- **List of lessons in the menu:** the Boot Camp button shows every lesson with your best time and takes you straight to it.

### Added: squad tactics
- **Fire and movement (F27):** hold the order key: the squad covers while you move; hold it again and they move past you while you cover. Enemies under fire notice less, so covering fire protects whoever moves.
- **Ambush (F28):** on the paper map let the squad lie beside a path. They hold their fire and count who walks in; your first shot starts it.
- **Raid with a plan (F29):** mark an objective, scout it through glass, set H-hour. Your order knows only what you have seen. Squad and mortar start together.
- **Compass in the hand (F31):** hold the map key. A US lensatic compass with a floating dial, real degrees and mils, its own grip and motions. The aim key brings its sights to the eye with the bearing in the lens; the wheel clicks the bezel; seven tritium lights; anomalies pull the needle.
- **Forward base (F32):** carry a radio and sandbags to a place and dig in. Order supplies there, take rounds and bandages at the radio, let the bearers come to it. Hostile squads nearby find it in time and come for the radio: near and risky, or far and safe.
- **Compass and anomalies:** the needle answers to the anomalies themselves; before, it only knew the middle of large fields.
- **Hold the point (F30):** five minutes to prepare a place, then three waves from different sides, then relief and pay.

### Added: Milsim Boot Camp
- Lessons 15 Mission orders, 16 Vest and pack, 17 Prisoners, with their boards beside the map lesson.
- Lesson 14 Map and compass: find out where you are, then find three places by their grid reference.
- Lesson 13 Obstacle course: a run over the course, then three plates at 50 m with a racing pulse. Your best times hang by the flag. The camp has a loading picture.
- Lesson 11 Fire and smoke, lesson 12 Final exercise: one run through the camp against the clock, with a report of its parts. Five soldiers now live in the camp.
- A training camp on a map of its own, reached from the main menu and the pause menu, with seventeen lessons that end in a timed drill: scopes, firing range, devices, spotter, moving targets, squad lane, kill house, aid post, eyes and ears (with the hot barrel), night patrol, fire and smoke, final exercise, obstacle course, map and compass, mission orders, vest and pack, prisoners. The map is part of the download (about 60 MB unpacked).

### Changed: impacts without a scope
- Over iron sights, a red dot or from the hip a bullet leaves its hole, the game's own small effect and beyond 60 m one short wisp of dust. No sparks and no hanging clouds. The large puffs stay for magnified scopes, where you correct by them.

### Changed: every device has a job
- **Kestrel** is the only source of wind and air. It measures while you hold it; the last reading stays and gets old. Its own solution uses the rifle's book speed.
- **Nomad** is the only device that knows your rifle. Rifles differ by up to 4 % in bullet speed and lose up to 12 % when worn; the 100 m zero stays exact. One impact seen by you or your spotter fills the True page. It also gives the lead for moving targets and the range card.
- **Vector 21** works like binoculars: fire key lases, holding it while you follow somebody gives their speed, the use key changes the mode, the bearing is always shown, the display dims with night vision. The Home, End and Insert keys are no longer needed. It measures only while you look through it.
- **Your hands turn the dials.** The text at a dial shows what the devices ask for, for example `U 0.0 > U 0.9`. MCM option **Devices turn the scope dials** (off) brings the old way back.
- **One bullet:** every shot you fire, aimed or from the hip, with or without a scope, is now this mod's bullet with its wind, drag and drop; the engine's own ends at the muzzle. Option **Own ballistics for every gun**.
- **Realistic bullet drag for the whole game:** 0.3 instead of the base game's 1, so rifle bullets reach past 1000 m instead of dying at 510 to 710 m. This applies to every weapon, enemies included: they reach farther and hit harder at range.
- **Impacts you can see at any distance:** the engine leaves out bullet holes beyond 100 m and its effects are too small to see from there. Each impact now gets a hole and dust for the material: brown from soil, pale from concrete and brick, chips from wood, sparks from metal, a splash from water. A small cloud up close; from 60 m on a plume about half a metre wide that hangs for about three seconds, until a bolt-action's view is back at 10x, and drifts with the wind; denser past 180 m. Metal throws glowing bits. The bullet holes are our own drawings, plain enough to correct a scope by: dark, with a chipped rim in the colour of the material, sized by calibre, and they stay for 15 minutes. Option **Visible impacts at a distance**.
- **Companions' wounds** fit the hit: the damage was read in the wrong unit, so every scratch counted as the worst wound possible. Rifle hits now go through, pistol hits mostly bruise. The option **Companion penetration threshold** starts at 0.06.
- **Suppressive fire** works: companions learn about the enemies near the mark and engage, and those keep their heads down.
- **Real reticles, true to the dials:** scopes with dials show the reticle of the real scope, drawn after the maker's figures: PSO-1, 1P59 (its range ring turns with the zoom), 1P78 Kashtan, ACOG RCO, Leupold M-TMR and CM-R2, March FML-1 and FMC-3, Burris Ballistic CQ, Vortex JM-1 and EBR-9, PSO-1M2-1 of the VSS, PN-23 mil-dot, TMR on the M24 and M98B, PU, Trihawk, Monstrum circle dot, SUSAT. A mil on the glass is ten clicks of the dials at every zoom. These scopes also have their real magnification; the wheel turns it in even steps. A few scopes whose real figures we have not found keep their reticle. Option **Reticle that matches the dials**.
- **The spotter calls your hits:** "Target down" for a kill, "Hit! Still up" for a wound, from 40 m on.
- **Contact reports by radio** put a dot on the reported place for 8 seconds.
- **Ringing ears** drown out shouted reports; radio reports need the ComTac.
- **A hot barrel** opens the group. **Bracing** the weapon (crouched low, or with the barrel over a wall or rock) lowers recoil and tightens the group to about a third.
- **Broken bones** make you limp or shake until splinted. You are told when a medic is coming and when a companion stays injured.
- Dry run: new stages for the Nomad and for a long shot with every device and with each one missing.

### Removed
- The 2D range card and its key; the Nomad has the range card.

### Added
- **F01 companions fall back to a camp (`zm_f01_camp`):** Story companions such as Hip and Fanatic now go down as well. When nobody helps in time they fall back to the nearest friendly camp and wait there until you fetch them; ordinary companions die. Option: **When a companion is not helped in time**. They call out the time left, by radio when far away. Enemies ignore a downed companion, and time stands still while you treat or drag them.
- **Revive prompt:** a downed companion with nothing to treat shows **[F] Revive**. One medkit gets them up.
- **Prompts on the use key (`zm_prompts`, `zm_prompts_ui`):** Look at a wounded companion and every limb that needs care gets a dot. The one you look at shows the wound and the treatment you have for it; tap the use key to treat it. Hold the use key to drag a downed stalker, tap to let go. Hold it while wounded and looking at nothing to treat yourself. Short key hints appear when you take up a scope, red dot, Kestrel, Nomad or Vector 21. Options: **Key hints** and **Dots on wounded limbs**.
- **Medics after a fight:** companions come to a downed player even when they sensed danger a moment ago, and stop the bleeding.
- **Hits under GAMMA's ballistics:** your own bullets now count for wounds and friendly fire, and a companion you hit goes down instead of dying.
- **Companions taken on one by one** count as companions everywhere.
- **Dragging** moves the stalker's own body, lying with the head in your hands; it was invisible in first person.
- **Interaction Dot Marks** steps aside while a treatment prompt is on a body.
- **Combat dry run (`zm_dryrun`):** with Debug on and a key set in MCM, plays one engagement against a frozen target at 200 m and checks every system on the way, shots measured in mil. Not active otherwise.
- **F05 scope dials and red dot controls (`zm_f05_turrets`, `zm_f05_turrets_ui`, `zm_f05_turret_data`, `zm_f05_sights`):** Delete turns the scope to you with 3D elevation / windage dials on it. The mouse moves your hand: point, hold left mouse to pinch a dial, move the mouse to twist it click by click (0.1 mil), release to let go. The other hand keeps the rifle; on scopes with the windage dial on the left the left hand does the work. A click panel is the fallback. The value stands beside the dial you use, and the Kestrel and Nomad show what the scope is set to. Red dots, holographic and thermal sights can no longer be zeroed or dialled; they get the brightness controls of the real sight.
- **Full S.T.A.L.K.E.R. G.A.M.M.A. Systems Integration & QA/Performance Pass (`zm_f01..f13`, `mod_trade_*.ltx`, `mod_system_zm_f11.ltx`, `tests/test_gamma_compat.lua`):**
  - **Body Health System (BHS) & FDDA Bridge (`zm_f02_triage.script`):** `zm_f02_splint` restores broken limbs (`0 -> 1` permanent HP) and stabilizes damaged `timedhp`; `zm_f02_saline` safely restores torso/head temp HP alongside blood volume, refreshes `medkits.lastregen`, clamps `timedhp`, and skips `game.play_hud_motion` when FDDA is busy (`fdda_busy()`).
  - **Mags Redux & GBOOBS Ballistics Bridge (`zm_f12_weapons.script`, `zm_f11_ballistics.script`, `zm_f05_zeroing.script`):** Added `magazine_binder.get_mag_loaded` & `magazines.get_sec_chambered` support for mixed/extended magazines and jams; fixed F05 & F11 to apply GBOOBS per-ammo `k_air_resistance` (clamped `[0.01, 5.0]`), `k_ap`, and `k_hit`.
  - **G.A.M.M.A. Economy, Dynamic Suppression & Devices (`mod_trade_*.ltx`, `zm_f08_suppression.script`, `mod_system_zm_f11.ltx`):** Standardized all 32 trader patches to `![supplies_*]` (0 `@[` remaining), moved Barman's high-tier devices into active `![supplies_1]`, added Western Goods/Living Devices battery & condition bar fields to Kestrel/Nomad, and made F08 respect Dynamic Suppression's MCM toggle.
  - **QA, Bug Fixes & Hot-Path Performance:** Eliminated all `select(2, pcall(...))` error-string hazards across all 22 scripts, fixed in-place `device().cam_pos`/`cam_dir` mutation in `UpdateLight()`, eliminated 30 tables/sec GC churn in `zm_f01_downed.script` and per-bullet allocations in `zm_f08_suppression.script`, and added idle fast-paths in `zm_f08`/`zm_f12`.
  - Expanded automated Lua 5.1 unit test suite to **184 passing tests** (`tests/test_gamma_compat.lua`).
- **Custom Tactile `.ogg` Audio Pack (`00_Core/gamedata/sounds/zm/*.ogg`, `zm_f11_interactive_ui.script`, `zm_f06_vector21_ui.script`, `zm_f13_hearing.script`, `zm_f02_triage.script`):**
  - Rebuilt all 12 genuine mono 44.1 kHz Ogg Vorbis device sound effects using physical-modeling Foley & hardware acoustics (`zm_kestrel_click/capture/power`, `zm_nomad_click/power`, `zm_vector21_laser/mode`, `zm_comtac_power/vol/plug`, `zm_saline_cap/prime`) wired with safe `pcall` + `sound_object` guards across all 5 physical milsim devices.
- **Visual Wind Cues & Squad Radio Buddy Lasing (`zm_f11_ballistics.script`, `zm_f06_rangefinding.script`, `zm_f07_callouts.script`, `st_zm_nextwave.xml`, `tests/test_f07_buddy_lasing.lua`, `tests/test_f11_wind_cues.lua`):**
  - **F11 Visual Wind Cues & Scoped Mirage Drift:** Added `get_visual_wind_cue()` (Beaufort 0–6 field cues, crosswind clock, wind value, mirage lean angle & drift direction relative to aim), `read_scoped_wind_cue()` on zoomed optics/LRF/binocs, and extended `read_kestrel()` with visual mirage readouts.
  - **F06/F07 Squad Radio Net & Buddy Lasing:** Vector 21 Nite lases now emit `vector21_lased`, triggering nearest alive Tactical Radio companion acknowledgements (`[Radio] Copy target, BRG %03d, %d meters. Eyes on.`) and adding 3-digit magnetic bearing (`BRG %03d`) to radio contact callouts when carrying a Vector 21 or Kestrel.
  - Expanded automated Lua 5.1 unit test suite to **177 passing tests** (+9 new tests).
- **FOMOD Installer & Field Guide Polish (`fomod/ModuleConfig.xml`, `fomod/info.xml`, `docs/FIELD_GUIDE.md`, `st_zm_pda_guide.xml`):**
  - Audited and updated `fomod/info.xml` and verified `fomod/ModuleConfig.xml` installs all `00_Core/gamedata` assets cleanly; updated both Markdown and in-game PDA Field Guide chapters for tactile audio, visual wind cues, and buddy lasing.
- **In-Game PDA Field Guide Integration (`00_Core/gamedata/configs/plugins/mod_encyclopedia_zone_milsim.ltx`, `00_Core/gamedata/configs/text/eng/st_zm_pda_guide.xml`):**
  - Integrated the full 8-chapter **Zone Milsim: Field Guide** directly into Anomaly's native **PDA → Guide** tab via non-destructive DLTX patching (`unlocked=1` on both new games and existing saves): Getting Started & Equipment, Kestrel 5700X, Trimble Nomad (ATragMX), Vector 21 Nite LRF, ComTac V & Hearing Protection, Field Triage / IV Saline / Revives, 600 m+ Sniper Workflow, and Controls / Keybinds / MCM.
- **Operator's Field Guide & Full OGF Texture Path Fix (`docs/FIELD_GUIDE.md`, `README.md`, `00_Core/gamedata/meshes/dynamics/zm/*.ogf`):**
  - Added comprehensive player-facing instructional manual ([docs/FIELD_GUIDE.md](docs/FIELD_GUIDE.md)) covering MO2/G.A.M.M.A. setup, Debug Spawner categories, Zone-wide trader tables & goodwill tiers, step-by-step operating manuals for all 5 physical devices, default keybinds, and a 600 m+ sniper kill-chain walkthrough.
  - Fixed `io_scene_xray` texture node naming on all 10 un-baked `.ogf` v4 meshes (`5` HUD + `5` World) so every child `OGF_TEXTURE` chunk resolves to its exact `item\zm\*.dds` texture path on disk.
- **Un-Baked Full-Quality World OGFs, Zone-Wide Trader Supplies & Debug Spawner Devices Parity (`00_Core/gamedata/meshes/dynamics/zm/`, `00_Core/gamedata/configs/items/trade/`, `mod_system_zm_*.ltx`):**
  - Re-exported all 5 dropped/table world models (`zm_kestrel_world.ogf`, `zm_ballistic_calc_world.ogf`, `zm_vector21_world.ogf`, `zm_comtac_world.ogf`, `zm_f02_saline_world.ogf`) directly from the un-decimated `.blend` meshes using the 23 lossless dedicated high-resolution `.dds` textures so world items match first-person HUD quality 1:1.
  - Added 18 safe DLTX `@[supplies_1..3]` trader supply configs across all major factions and hubs (Mercenaries/Meeker, Freedom/Ashot, Duty, Military/Escort, Ecologists Sakharov & Hermann, Clear Sky Spore, ISG, Stalker Basic, Sidorovich, Barman, Barkeep, Hawaiian, Beard, and all Medics) so every device is purchasable at lore-appropriate goodwill tiers.
  - Standardized `kind = i_device` across all electronic/recon/hearing devices (`zm_kestrel`, `zm_ballistic_calc`, `zm_f06_lrf_pro`, `zm_f06_rangefinder`, `zm_comtac`, `zm_earplugs`, `zm_f07_radio`, `zm_f09_ir_strobe`) so all appear cleanly under **Debug Menu → Item Spawner → Items (Device)** (`zm_f02_saline` & `zm_f02_splint` under **Items (Medical)**), with verified inventory slots (`slot = 8` detector slot for Kestrel 5700X & Trimble Nomad; `slot = 4` binocular slot for Vector 21 Nite).
- **Custom 30-Phalanx Finger-Mapped 1st-Person Animations & Lossless Un-Baked AAA HUD Meshes (`00_Core/gamedata/meshes/`, `00_Core/gamedata/textures/item/zm/`, `mod_system_zm_f11.ltx`, `mod_system_zm_f13.ltx`, `mod_system_zm_f02.ltx`):**
  - Replaced Smart-UV baked HUD meshes with full-resolution, un-decimated original AAA meshes (`zm_kestrel_hud.ogf`, `zm_ballistic_calc_hud.ogf`, `zm_vector21_hud.ogf`, `zm_comtac_hud.ogf`, `zm_f02_saline_hud.ogf`) backed by 23 lossless dedicated high-resolution `.dds` textures (preserving crisp 2K LCD screens, exact real screen dimensions, button legends, data plates, and Baxter IV label with zero baking blur).
  - Authored and exported custom CoP/Anomaly `.omf` hand & device animation sets mapped to all 42 Anomaly HUD skeleton bones (30 finger phalanges) via an auto-calibrated anatomical finger-IK solver:
    - **Kestrel 5700X (`zm_hud_hands_kestrel.omf`, `zm_hud_kestrel.omf`):** Draw + thumb Power-On press (`zm_kestrel_show`), Power-Off press + stow (`zm_kestrel_hide`), Red Capture button tap (`zm_kestrel_idle_2`), unobstructed outer-sidewall thumb rest during `idle` / `zoom_idle` so 100% of front buttons remain clear for mouse control, walk/sprint, plus live spinning wind-impeller bone (`impeller`).
    - **Trimble Nomad ATragMX (`zm_hud_hands_nomad.omf`, `zm_hud_nomad.omf`):** Draw + green Power key press (`zm_nomad_show`), Power-Off hold + stow (`zm_nomad_hide`), Tab key tap (`zm_nomad_idle_2`), unobstructed outer-bumper thumb rest during `idle` / `zoom_idle` for mouse control, walk/sprint, and `cover` bone 3D screen mount.
    - **Safran Vectronix Vector 21 Nite (`zm_hud_hands_vector21.omf`, `zm_hud_vector21.omf`):** Authentic two-handed binocular hold (`zm_vector21_draw`, `zm_vector21_holster`, `zm_vector21_idle`, `zm_vector21_aim`, `zm_vector21_walk`, `zm_vector21_sprint`) with left/right index fingers on `AZI`/`DIST` top buttons, middle/ring/pinky seated side-by-side in the 3 sculpted concave top finger slots, and both thumbs bracing underneath.
    - **3M Peltor ComTac V (`zm_hud_hands_comtac.omf`, `zm_hud_comtac.omf`):** Two-handed earcup wear (`zm_comtac_wear`), remove (`zm_comtac_remove`), and left-temple ambient gain button tap (`zm_comtac_btn`) triggered automatically via `game.play_hud_motion` in `zm_f13_hearing.script`.
    - **Baxter 500 mL IV Saline Bag (`zm_hud_hands_saline.omf`, `zm_hud_saline.omf`):** Two-handed IV infusion animation (`zm_saline_use` — left hand pinching top shoulder with label unobstructed, right thumb & index pinching/twisting the blue Baxter twist-off port cap and priming the bag) triggered automatically in `zm_f02_triage.script`.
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
