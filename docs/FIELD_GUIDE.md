# Zone Milsim — Operator's Field Guide & Getting Started

Welcome to **Zone Milsim**, a modular tactical military simulation overhaul for **S.T.A.L.K.E.R. Anomaly 1.5.3 / G.A.M.M.A.**  
This guide covers installation, how to acquire every device in the Zone (or via the Debug Spawner), inventory slot rules, and step-by-step operating instructions for every piece of milsim equipment.

> **In-Game PDA Field Guide:** This entire Field Guide is also built directly into your in-game PDA under **PDA → Guide → Zone Milsim: Field Guide** (all 8 chapters are unlocked automatically on both new games and existing saves).

---

## 1. Getting Started

### Installation (Mod Organizer 2 / G.A.M.M.A.)
1. Install **Zone Milsim** via MO2's FOMOD installer (or enable `00_Core` directly).
2. Place **Zone Milsim** near the bottom of your MO2 load order (after *Western Goods*, *Living Devices*, *Wearable Devices*, *BHS*, and *MCM*). All edits are non-destructive DLTX/DXML and safe to add mid-save.
3. Launch the game and open **ESC → Mod Configuration Menu (MCM) → Zone Milsim**.
   - Every module (**F01–F13**) can be toggled independently and every hotkey can be rebound.

### Testing Immediately via the Debug Spawner
If you want to try the gear right away (with Debug Mode enabled in Anomaly Launcher):
1. Press **F7** in-game to open the Debug Menu → **Item Spawner**.
2. Open **Items (Device)** to spawn:
   - `zm_kestrel` — **Kestrel 5700X Elite Ballistics**
   - `zm_ballistic_calc` — **Trimble Nomad (Horus ATragMX v4)**
   - `zm_f06_lrf_pro` — **Safran Vectronix Vector 21 Nite LRF**
   - `zm_comtac` — **3M Peltor ComTac V Active Tactical Headset**
   - `zm_earplugs` — **Foam Earplugs**
   - `zm_f06_rangefinder` — **Compact Rangefinder**
   - `zm_f07_radio` — **Field Tactical Radio**
   - `zm_f09_ir_strobe` — **IR IFF Strobe**
3. Open **Items (Medical)** to spawn:
   - `zm_f02_saline` — **Baxter Viaflex 500 mL IV Saline Bag**
   - `zm_f02_splint` — **Field Splint**

---

### Learn it in the Boot Camp

Press **Milsim Boot Camp** in the main menu or the pause menu. Walk to a board and tap your use key to begin its lesson. Everything you need is handed to you and taken back afterwards.

| Lesson | You learn |
|---|---|
| 1 Scopes | dials, clicks, marks |
| 2 Firing range | zero, read a miss, correct it |
| 3 Devices | laser, wind meter, ballistic computer |
| 4 Spotter | shoot by the calls of your partner |
| 5 Moving targets | measure the speed, aim ahead |
| 6 Squad lane | contact calls, suppressive fire, moving under fire |
| 7 Kill house | clear rooms; white is a foe, green a friend |
| 8 Aid post | treat, drag, revive |
| 9 Eyes and ears | magazine feel, earplugs, headset, hot barrel |
| 10 Night patrol | night vision, infrared strobe, friend or foe |
| 11 Fire and smoke | mortar fire by laser and radio, hiding behind smoke |
| 12 Final exercise | everything in one run |
| 13 Obstacle course | shooting with a racing pulse |
| 14 Map and compass | finding yourself and a grid reference without the PDA |

The last step of each lesson is a timed drill; your best time is kept.

## 2. Where to Buy Devices in the Zone

All devices are injected via safe DLTX trader profiles (`@[supplies_1..3]`) and unlock progressively with faction goodwill:

| Device | Inventory Slot | Base Cost | Primary Traders (Goodwill Tier) |
| :--- | :--- | ---: | :--- |
| **Foam Earplugs** (`zm_earplugs`) | Inventory | 250 RU | All Faction Traders & Medics (Tier 1) |
| **3M Peltor ComTac V** (`zm_comtac`) | Wearable (Right-Click) | 8,500 RU | Mercenaries, Military, ISG, Freedom, Duty, Clear Sky, Sidorovich, Barkeep, Hawaiian, Beard (Tier 1) |
| **Kestrel 5700X Elite** (`zm_kestrel`) | **Slot 8 (Detector)** | 7,500 RU | Mercenaries, Military, Ecologists, Clear Sky, ISG, Barman, Hawaiian, Beard (Tier 1); Freedom, Duty, Loners, Sidorovich, Barkeep (Tier 2) |
| **Vector 21 Nite LRF** (`zm_f06_lrf_pro`) | **Slot 4 (Binocular)** | 14,000 RU | ISG (Tier 1); Mercenaries, Military, Freedom, Duty, Ecologists, Clear Sky, Loners, Hub Traders (Tier 2) |
| **Trimble Nomad ATragMX** (`zm_ballistic_calc`) | **Slot 8 (Detector)** | 12,000 RU | ISG (Tier 1); Mercenaries, Military, Ecologists, Clear Sky, Barkeep, Hawaiian, Beard (Tier 2); Freedom, Duty, Loners, Sidorovich (Tier 3) |
| **Baxter 500 mL IV Saline** (`zm_f02_saline`) | Inventory (F02 Triage) | 1,800 RU | All Medics, Sakharov, Hermann (Tier 1) |
| **Field Splint** (`zm_f02_splint`) | Inventory (F02 Triage) | 650 RU | All Medics, Sakharov, Hermann (Tier 1) |

---

## 3. Device Operating Manuals

### 3.0 Holding a device next to your weapon
* With the Kestrel or Nomad in the detector slot, press your **detector key** with any weapon out, rifles included. The device comes up in your left hand and the weapon is held up in your right. Press it again to put the device away.
* **Left click** while the device is in your hand brings it up to program it. The weapon goes away while you press keys and comes back when you leave with `Esc`. (Can be turned off in MCM: *Left click starts programming*.)
* You can walk, sprint and change weapons with the device in hand. Aiming or reloading puts it away.
* The near blur of Screen Space Shaders is off while a device is in your hand, so the screen stays sharp.

### 3.0 Automatic Setup (both devices)
Both devices are ready as soon as you draw them. You only program them to change something.

| Value | Automatic source |
|---|---|
| Weapon, ammo, muzzle velocity, zero | The firearm in your right hand, or the last one you held while it is put away. The first shot replaces the listed muzzle velocity with the measured one, upgrades included. |
| Wind speed and clock | The game's own weather wind, the same one that bends the grass. `W1` is the steady wind, `W2` the gust peak. |
| Direction and angle | Where you look, or your last laser ping in that direction |
| Range | Your last laser ping (300 m before the first) |
| Temperature, pressure, humidity | Weather and time of day |

* **Changing a value** while programming keeps it until you capture again. Your own values are marked with `*` (for example `Wind*`), automatic ones are not. They are saved with your game.
* **Back to automatic:** red Capture button on the Kestrel, double-arrow key on the Nomad.
* **Dialing:** Elevation counts from your current zero. Turrets, zero and wind act on aimed shots through a scope; iron sights can be added in MCM → F05.
* **Turning the dials by hand:** Press **Delete** with a scoped weapon in hand. The scope tilts towards you and the mouse moves your pointing hand. **Hold left mouse** on a dial to pinch it, then move the mouse: **left / right** for the elevation dial on top, **up / down** for the windage dial on the side. Every click is 0.1 mil; hold **Shift** for whole mils. Release the button and the hand lets go. **Backspace** returns to 0.0, the **mouse wheel** or **PgUp / PgDn** changes the zero, the arrow keys also turn the dials, **Esc** is done. The value stands beside the dial you used, the zero with the elevation dial; afterwards the setting is on the Kestrel's main screen and the Nomad's solution screen. On a scope whose dials are not mapped, or with *Turn the dials with your hand* off in MCM, buttons come up instead.
* **Reading the reticle:** on scopes with a mil scale one mark is 1 mil, ten clicks. See the bullet strike 2 marks low? Dial 20 clicks up. The PSO-1 and 1P59 chevrons below the first are for 1100, 1200 and 1300 m; the ACOG and Burris have marks for each hundred metres or yards instead of a mil scale. On the 1P59 turn the zoom until a standing man fits the broken lines: the pointer at the left shows his range in hundreds of metres.
* **Red dots and holographic sights are not zeroed.** Delete shows the controls the real sight has: EOTech up / down / NV buttons, Aimpoint and LCO dials, the single DeltaPoint button, the OKP-7 on / off button with automatic brightness, and nothing on battery-free sights such as the Meprolight M21. **PgUp / PgDn** also step the brightness, so you can judge it while aiming.
* `OUT OF RANGE` / `NO REACH` means the bullet runs out of speed before the target. Bullets have realistic drag, enemies' bullets too: rifles reach past 1000 m.

---

### 3.1 Kestrel 5700X Elite Ballistics (`zm_kestrel`)
**Slot:** **Detector Slot (`Slot 8`)** — held in your **left hand** while keeping your rifle or pistol ready in your right hand (`lh_lead_gun = true`). Drawing powers it on with a thumb press on the Power button; stowing powers it off.

* **What it is for:** the only source of wind and air. It measures while you hold it; the last reading stays and gets old. Measure again when the wind changes.
* **Quick read:** **`[J]`** shows the last reading and its age.
* **Interactive PDA-Style Programming:** Press **`[H]`** while holding the Kestrel (or **Right-Click → Program Kestrel 5700X** in inventory) with the Kestrel in the detector slot. Your weapon is put away, your right hand comes up, and **the mouse moves your index finger over the real keypad; click to press the key under it**. There is no pointer. The keyboard works too (W/S/A/D, Space, 1-5, Esc to exit). Needs the Modded Exes; turn it off or change the finger speed in MCM → F11:
  * **Main Screen:** Shows Elevation (`E <val>U/D MIL/MOA`), Active Target Slot (`[A]`–`[J]`), Windage Gust Bracket (`W <W1>/<W2>L/R`), Target Azimuth/Range (`Tgt...`), and live Wind clock/speed (`Wind...`).
  * **Gear Button (top-left):** `Environment`, `Target`, `LiNK Vector 21` (pull the last ping), `System & Units`.
  * **Red Dash Button (top-center):** Takes a reading and drops values you entered by hand.
  * **Bulb Button (top-right):** Cycles screen backlight **OFF → White → Red NV-Safe** (synced live to the 3D hand glow).
  * **D-Pad & Enter:** Navigate menus, switch Target Slots `A–J` and adjust values. **Enter** on the main screen tells what to dial.
  * **`5700X` Badge (bottom-right):** Auto-detects your right-hand rifle, loaded ammo, suppressor velocity factor, barrel wear, optic bore height, and current F05 zero.

---

### 3.2 Trimble Nomad — Horus ATragMX v4 (`zm_ballistic_calc`)
**Slot:** **Detector Slot (`Slot 8`)** — left-hand rugged ballistic computer compatible with right-hand weapons.

* **What it is for:** the only device that knows *your* rifle. Every barrel shoots a little faster or slower than the book and a worn one slower still. Fire at 150 m or more, watch the impact, open the `True` tab and accept the speed. It also gives the lead for moving targets and the range card for the rifle and ammo you carry.
* **Quick-Solve:** Press **`[U]`** to compute an instant firing solution for your last ranged target.
* **Interactive ATragMX Programming:** Press **`[H]`** while holding the Nomad (or **Right-Click → Program Trimble Nomad**) with the Nomad in the detector slot. As with the Kestrel, the mouse moves your index finger over the physical keypad and a click presses the key:
  * **5 Top Tabs:** `Gun` (weapon/ammo profile) | `Atmos` (temperature, pressure, humidity) | `Tgt` (Target `A–D`, latitude, azimuth, `WS1/WS2` wind speeds, `WD` wind clock, `IA` inclination, `TS` target speed, `TR` target range) | `RCard` (range card) | `True` (`Cal MV` / `Cal DSF` drop truing).
  * **Split-Screen Solution Panel:** Live `Elev` (MIL + exact 0.1-MIL clicks), `W1 / W2` gust windage, moving-target `Lead`, `ToF` (Time of Flight), remaining `Vel`, `Mach` (with **`!` transonic warning below `1.2 M`**), and impact `Energy (J)`.
  * **Keys under your finger:** 8/2 select a line, 4/6 change it, the two soft keys switch tabs, `ok`/`Enter` accept, 5 solves, 7/9 change target range by 100 m, 1/3 by 10 m, `Start` detects your rifle, the double arrow syncs the Kestrel, the pen arrow syncs the Vector 21, backspace zeroes wind and lead, power stops programming.
  * **Physical Keypad Shortcuts:**
    * **Yellow `Fn`:** Toggles ×5 coarse stepping for rapid range/wind entry.
    * **Kestrel BT Sync / Vector 21 RS-232 Sync:** Uses the last reading of your Kestrel and the live range/inclination/azimuth from your Vector 21.
    * **Auto-Detect Rifle:** Syncs your equipped right-hand firearm and loaded ammo.
    * **Enter:** Tells what to dial.

---

### 3.3 Safran Vectronix Vector 21 Nite LRF (`zm_f06_lrf_pro`)
**Slot:** **Binocular Slot (`Slot 4`)** — two-handed military Class 1M eye-safe laser rangefinder binocular with internal red-LED reticle HUD.

1. Equip in **Slot 4**, draw (`5` by default), and **Right-Click (Aim)** to look through the optics and activate the glowing red-LED reticle `( + )`.
2. **Controls while you look through:** the bearing is always shown.
   * **Fire key:** distance and angle of what the circle is on.
   * **Hold the fire key**, follow somebody, let go: their speed. The Nomad turns it into the lead.
   * **Use key:** next mode (range, horizontal and height, point to point).
   * With night vision on, the display dims by itself.
3. **RS-232 Auto-Link:** Every laser ping automatically pushes exact Range, Inclination, and Azimuth straight into your **Kestrel 5700X** and **Trimble Nomad ATragMX**.

---

### 3.4 3M Peltor ComTac V (`zm_comtac`) & Foam Earplugs (`zm_earplugs`)
**Role:** Active & passive hearing protection against unsuppressed gunfire and indoor blast trauma (F13).

* **Wear / Take Off ComTac V:** **Right-Click → Wear / Take Off ComTac V** in inventory (triggers first-person two-handed put-on/take-off animation). Does not occupy your helmet or detector slot.
* **Cycle Ambient Gain:** **Right-Click → Cycle Ambient Gain** (triggers left-temple button tap animation) to step through **`MUTED`**, **`LVL 1`**, **`LVL 2`**, **`LVL 3`**, **`LVL 4`**.
* **Double-Hearing Plug Mode:** Wearing **ComTac V** over inserted **Foam Earplugs** automatically engages **Plug Mode** (**97% blast attenuation** — essential for indoor CQB and heavy calibers).

---

### 3.5 Baxter Viaflex 500 mL IV Saline Bag (`zm_f02_saline`) & Limb Triage (F02)
**Role:** Tactical Combat Casualty Care (TCCC) for blood loss, arterial bleeds, and limb fractures.

**Treating a companion.** Look at a wounded companion from within 3 m. Each limb that needs care gets a dot: yellow is serious, red is critical. The dot nearest your crosshair grows and says what is wrong and what helps, for example "Left leg - arterial bleeding" and "[F] Tourniquet (2)". Tap your use key to do it. The bar beside the dot shows how far you are. You can look away, but moving away or getting hit cancels it. If the right item is missing it says so and offers the next useful one.

**A companion is down.** Companions, story characters such as Hip and Fanatic included, go down instead of dying. They call out how much time they have left. Enemies leave them alone. Treat their wounds, or tap your use key on **"[F] Revive"** when there is nothing to treat: one medkit gets them up. Time stands still while you treat or drag them. If you are too late, story companions fall back to the nearest friendly camp and wait there; walk up to them and they join you again. Other companions die. **MCM > Zone Milsim > F01 > When a companion is not helped in time** changes that. Beyond earshot you only hear them with a **Tactical Radio**.

**Dragging.** A downed stalker also shows "[Hold F] Drag" within 2 m. Hold the use key to grab them, tap it to let go.

**Treating yourself.** When you are wounded, look at nothing and hold the use key. This opens the Limb Triage screen. A hint reminds you when a wound appears and when your health drops.

The prompts always show the key you have bound. If a tap has nothing to treat, the game gets it, so you can still talk to a downed stalker.

1. On the triage screen, inspect each limb (Head, Torso, Left/Right Arm, Left/Right Leg) for **Minor**, **Arterial**, or **Internal** bleeding and fractures.
2. **Stop Arterial Bleeds First:** Apply a **Tourniquet** to bleeding limbs (watch the tourniquet timer—prolonged restriction causes secondary damage until treated with medkit/surgery).
3. **Restore Blood Volume:** Select **IV Saline** in Triage to administer a **500 mL Baxter 0.9% NaCl** transfusion (triggers first-person port-twist & bag-prime animation; stay still during treatment so you don't interrupt the IV line).
4. **Stabilize Fractures:** Apply a **Field Splint** (`zm_f02_splint`) to restore mobility on broken limbs.

---

### 3.6 Custom Tactile Device Audio
All 5 physical milsim devices feature custom 44.1 kHz mono tactile `.ogg` audio feedback (`gamedata/sounds/zm/`):
* **Kestrel 5700X:** Tactile rubber-dome button clicks, piezo wind-capture double-beep, and power chirp.
* **Trimble Nomad (ATragMX):** Rugged keypad/stylus tap and WinCE boot chime.
* **Vector 21 Nite LRF:** Quiet mode-cycle tick and Class-1 laser fire + confirmation tick.
* **3M Peltor ComTac V:** Active electronics startup chime, ambient gain step beep, and dual-tone **Plug Mode** confirmation.
* **Baxter IV Saline:** Twist-off port cap plastic snap and bag squeeze prime.

---

### 3.7 Visual Wind Cues & Scoped Mirage Drift (F11)
* **Field Wind Cues:** Read live wind conditions naturally from environmental cues (calm air, leaves rustling, grass bending, dust & mirage drift) paired with crosswind clock direction relative to your aim.
* **Scoped Mirage Drift:** Looking through a zoomed optic surfaces directional left/right optical mirage drift cues so you can read wind direction and holdover drift without breaking sight picture.

---

### 3.8 Squad Radio Net & Buddy Lasing (F06 / F07)
* **Your spotter** calls your hits from 40 m on: *"Target down"* or *"Hit! Still up"*. For a miss they call the correction.
* **Suppressive fire order:** companions go for the enemies at the place you look at, at any distance, and those keep their heads down.
* **Contact reports by radio** put a dot on the reported place for 8 seconds. With ringing ears you miss shouted reports, and radio ones too without the ComTac.
* **Buddy Lasing (Target Handoff):** When you lase a target with the **Vector 21 Nite** (`zm_f06_lrf_pro`), your nearest alive companion carrying a **Tactical Radio** (`zm_f07_radio`) automatically acknowledges on the squad net with the lased range and magnetic bearing (cooldown-gated to prevent radio spam).
* **Bearing-Enhanced Contact Callouts:** When you carry a **Vector 21 Nite** or **Kestrel 5700X**, companion Tactical Radio contact callouts include an exact 3-digit magnetic bearing (`BRG 045`) alongside cardinal/clock direction.

---

### 3.9 Calling mortar fire (F14)

You need the Vector 21 and the Tactical Radio, and 15,000 RU.

1. Look through the Vector 21 and lase the target, 60 to 500 m away.
2. Press the suppressive fire key (default `;`). One round comes after about 18 s, 40 to 80 m off.
3. Lase its dust and press the key again: that sends the correction.
4. When a strike lies within 25 m of the target, the key orders six rounds.

The crew refuses when friends are near the target. After a mission it needs 12 hours for new rounds.

### 3.10 Smoke (F15)

Throw the smoke grenade between you and them, upwind. After four seconds nobody sees through it for about 40 s. They still know where you were: move.

### 3.11 Pulse (F17)

After a sprint your sights jump with every heartbeat. Crouch and wait, or brace the weapon: that takes most of it away. A heavy pack, wounds and incoming fire keep the pulse up.

### 3.12 Data book (F18)

Carry it, shoot at 150 m or more and watch the impact: distance and true elevation are written down for that rifle and ammo. With the rifle in hand choose **Read** on the book in the inventory. Dial what it says when the Nomad's battery is dead.

### 3.13 Map and compass (F19)

The PDA no longer shows where you are. Look at something that is also on the map, press **M** and click it: you stand on the line. Do it again with a second landmark at about a right angle to the first: you stand where the lines cross. After a lase with the Vector 21 choose its entry on the right: it knows the distance, so one line is enough. Wheel zooms, the right button moves the sheet.

### 3.14 Casualty evacuation (F20)

A companion who goes down twice in a short time cannot walk any more. The radio names a pickup by grid reference. Drag him there, throw smoke, keep the enemy away for half a minute. Then fetch him at the camp.

### 3.15 Keeping still (F21)

Lie flat, lamp off, do not move for half a minute: enemies need about three times as long to notice you. A companion beside you quietly tells you bearing, distance and number of those he sees. Put it on the map.

### 3.16 Squad orders by map (F22)

Open the map, choose **Squad: go there** and click a place with a view of the enemy. When they report *In position*, move yourself. **Squad: follow me** calls them back. Out of earshot you need the radio.

### 3.17 Trip flare (F23)

Look across the path you want to close and choose **Set it here** on the flare. The wire runs left and right of it, three metres each way. Put it 40 to 60 m out: the light shows them and leaves you in the dark.

### 3.18 Mission orders (F24)

Open the map and choose **Orders**. Read who is there and how old the report is. Mark a **Rally point** where you leave cover: the order now gives distance and bearing to the target. If it goes wrong throw smoke at your own feet, and the squad falls back to that point while you leave under the smoke.

### 3.19 Vest and pack (F25)

Count your reloads. When *Last magazine in the vest* appears, get behind cover before the next one, or draw the pistol: it has its own pouches. Between two fights stay where you are for half a minute and the vest is full again.

### 3.20 Prisoners (F26)

Look at the body of a wounded enemy to dress his wound, then at his head to question him. A bandage buys the truth. Without it check what he says before you walk there.

Take him along when a camp of your side is near: **Take him along** at his body, then stay close or leave a companion with him. Before a fight tell him to wait beside your companion. Handed over at the camp he brings money, and two hours later every group of his people on that map.

### 3.21 Fire and movement (F27)

Tap the order key to suppress, **hold** it to work in bounds. "Covering you. Go!": run to the next cover. Hold again: they pass you while you fire; near misses are enough to keep heads down. If nobody fires they call for it.

### 3.22 Ambush (F28)

Put the squad beside the path, yourself where you see its whole length. Wait until they tell you that all are in the trap, then shoot the last man first.

### 3.23 Raid with a plan (F29)

Mark the objective, then scout from two sides: whoever you have not seen is not in your order. Post the squad with a view of the place, set H-hour long enough to get to your own way in, and do not fire before.

### 3.24 Hold the point (F30)

Choose a place with one covered side. Flares 40 to 60 m out, the squad where you cannot look, a rally point behind you. The next wave never comes from where the last one did.

### 3.25 Compass in the hand (F31)

Hold **`M`**: your left hand raises the compass, whatever weapon the right one holds.

* **Somebody calls "contact, bearing 110":** turn until the red 110 stands under the black line. That is where to look.
* **Report a bearing yourself:** press the **aim key**. Lay the wire on the target, read the red number in the lens, press it again to lower the compass.
* Stand still for a few seconds: the dial swings and settles. Hold it level. Running shakes it, anomalies pull it aside.
* **At night:** set the bezel with the **mouse wheel** so its long light covers the north arrow. Walk so that the two stay together.
* Hold **`M`** again to put it away.

### 3.26 Forward base (F32)

Buy a **base radio** and a few bundles of **empty sandbags**. Together they are heavy: share the way in with a rest or two.

* **Where:** behind a rise, 250 m or more from the next hostile camp if you want to keep it, nearer if you only need it for one job.
* **Set it up:** right-click the radio, **Set up the base here**. Then face the side they would come from, right-click a bundle, **Fill and lay here**, and stay put. Companions beside you dig along.
* **Supplies:** paper map, **Base: order supplies**. Take them with the use key at the radio, with the gun in your hands that needs the rounds.
* **The map tells you** whether the base is quiet, noticed or found. Every order makes some noise. When it is noticed, pack up or get ready.
* **Found while you are away:** you have five minutes. A companion posted at the radio keeps them from smashing it.

## 4. Long-Range Sniper Kill-Chain (600 m+ Cold-Bore Hit)

1. **Range it:** look through the **Vector 21** and press the **fire key**. If it moves, hold the key and follow it. The range goes to the Kestrel and the Nomad.
2. **Measure the wind:** hold up the **Kestrel** for a moment.
3. **Dial:** press **Delete**. The text at the dials shows what is needed, for example `U 0.0 > U 1.4`. Turn them until nothing more is asked for.
4. **Brace & Engage:** Rest your weapon against cover (`Weapon braced` indicator), read **Scoped Mirage Drift** and field wind cues through your optic, hold windage on your reticle, and send it. If you have a companion spotter, listen for their **splash correction** (*"Impact 0.4 mil low, 0.2 mil left"*) and refine on the fly.
5. **Watch the dust:** it hangs where the bullet struck for about three seconds, long enough to get back on the scope. How far it stands from the crosshair is your correction, and the way it drifts is the wind at the target.

---

## 5. Default Controls Quick Reference

All keybinds can be customized anytime in **MCM → Zone Milsim**. The use key is the game's own, set in the game's controls.

When you take up a scoped weapon, a red dot, the Kestrel / Nomad or the Vector 21, a short hint shows its key for about 4 seconds. Turn this off with **Key hints** on the Features page.

| Action | Default Key | Module |
| :--- | :--- | :--- |
| Program Kestrel 5700X / Trimble Nomad | **`H`** | F11 |
| Quick-Read Kestrel / Cycle 3D LCD | **`J`** | F11 |
| Quick-Solve Ballistic Solution | **`U`** | F11 |
| Vector 21, looking through: range, hold to follow for speed | **Fire** | F06 |
| Vector 21, looking through: next mode | **Use** | F06 |
| Range estimate without the Vector 21 | **`Home`** | F06 |
| Scope Zeroing (0.1-MIL Turrets) | MCM configurable | F05 |
| Scope dials / red dot controls | Delete | F05 |
| Treat the limb you look at (companion) | Tap **Use** (`F`) | F02 |
| Limb Triage & IV Saline screen for yourself | Hold **Use** (`F`) while wounded, looking at nothing | F02 |
| Drag a downed stalker / let go | Hold **Use** (`F`) / tap **Use** | F04 |
| Triage screen, drag (extra shortcuts) | Unbound, set in MCM | F02 / F04 |
| ComTac V Wear / Gain Cycle | Right-Click Item (or MCM hotkey) | F13 |
