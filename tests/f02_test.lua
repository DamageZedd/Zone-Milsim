-- F02 Limb Triage + wound model tests. Run via: lua tests/run_tests.lua
-- Uses the global harness H. Extra engine stubs are set per test and removed in done().
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "hit", "ini_sys", "utils_item", "utils_obj", "zzz_player_injuries",
	"DIK_keys", "game", "zm_f02_ui" }

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	level.get_target_obj = nil
	db.actor = nil
end

-- Minimal engine/vanilla stubs used by F02.
local function stubs(opts)
	opts = opts or {}
	rawset(_G, "hit", { burn = 0, shock = 1, chemical_burn = 2, radiation = 3, telepatic = 4,
		strike = 5, wound = 6, explosion = 7, fire_wound = 8, light_burn = 11, dummy = 12 })
	local ini = opts.ini or {}
	rawset(_G, "ini_sys", {
		r_float_ex = function(_, sec, key) return ini[sec] and ini[sec][key] end,
		r_string_ex = function(_, sec, key) return ini[sec] and ini[sec][key] end,
		section_exist = function(_, sec) return ini[sec] ~= nil end,
	})
	H.discharged = {}
	rawset(_G, "utils_item", {
		discharge = function(obj) table.insert(H.discharged, obj:section()) ; obj._gone = true ; return 0 end,
		get_ammo = function(sec) return ini[sec] and ini[sec].ammo or {} end,
	})
	H.saved_vars = {}
	rawset(_G, "utils_obj", { save_var = function(_, k, v) H.saved_vars[k] = v end })
	rawset(_G, "DIK_keys", H.enum({ DIK_F6 = 64, DIK_ESCAPE = 1 }))
	rawset(_G, "game", { translate_string = function(s) return s end })
	-- UI stub so the logic can call open/close without the engine window class.
	H.ui_calls = {}
	rawset(_G, "zm_f02_ui", {
		open = function(id) table.insert(H.ui_calls, "open:" .. tostring(id)) end,
		refresh = function() end,
		close = function() table.insert(H.ui_calls, "close") end,
		is_open = function() return false end,
	})
	if opts.bhs then
		local maxhp = { head = 11, torso = 11, leftarm = 5, rightarm = 5, leftleg = 5, rightleg = 5 }
		local health, timedhp = {}, {}
		for k, v in pairs(maxhp) do health[k] = v ; timedhp[k] = 0 end
		rawset(_G, "zzz_player_injuries", { maxhp = maxhp, health = health, timedhp = timedhp })
	end
end

local function make_actor(opts)
	opts = opts or {}
	local a = H.make_npc(0, opts)
	a.health = opts.health or 1
	a._pos = { x = 0, y = 0, z = 0 }
	a._inv = opts.inv or {}
	a._slots = opts.slots or {}
	function a:position() return self._pos end
	function a:change_health(d) self.health = math.max(0, math.min(1, self.health + d)) end
	function a:item_in_slot(n) return self._slots[n] end
	function a:iterate_inventory(fn)
		for _, it in ipairs(self._inv) do if not it._gone then fn(self, it) end end
	end
	function a:kill() self._killed = true ; self._alive = false end
	db.actor = a
	return a
end

local function item(sec)
	local it = { _sec = sec }
	function it:section() return self._sec end
	function it:id() return 1000 + #self._sec end
	return it
end

local function make_npc_ext(id, opts)
	local n = H.make_npc(id, opts)
	n.health = (opts and opts.health) or 1
	function n:change_health(d) self.health = math.max(0, math.min(1, self.health + d)) end
	function n:kill() self._killed = true ; self._alive = false end
	return n
end

local function boot(mcm, opts)
	stubs(opts)
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core")
	core.on_game_start()
	local tri = H.load_script("zm_f02_triage")
	tri.on_game_start()
	return core, tri
end

local function first_update(core, actor_opts)
	local a = make_actor(actor_opts)
	H.fire("actor_on_first_update")
	return a
end

local function weapon(id, sec)
	local wpn = H.make_npc(id)
	function wpn:section() return sec end
	function wpn:get_ammo_type() return 0 end
	return wpn
end

-- ---------------------------------------------------------------- wound model
test("f02 zones from bone names (exes) and numeric fallback", function()
	boot()
	local w = H.load_script("zm_f02_wounds")
	local n = H.make_npc(5, { bones = { [1] = "bip01_head", [2] = "bip01_l_thigh", [3] = "bip01_neck",
		[4] = "bip01_r_forearm", [5] = "bip01_spine2", [6] = "bip01_pelvis", [7] = "jaw_1", [8] = "bip01_r_calf" } })
	local z, l = w.zone_from_bone(n, 1) ; eq(z, "brain") ; eq(l, "head")
	z, l = w.zone_from_bone(n, 2) ; eq(z, "thigh") ; eq(l, "leftleg")
	z, l = w.zone_from_bone(n, 3) ; eq(z, "neck") ; eq(l, "head")
	z, l = w.zone_from_bone(n, 4) ; eq(z, "forearm") ; eq(l, "rightarm")
	z, l = w.zone_from_bone(n, 5) ; eq(z, "chest") ; eq(l, "torso")
	z = w.zone_from_bone(n, 6) ; eq(z, "pelvis")
	z = w.zone_from_bone(n, 7) ; eq(z, "face")
	z, l = w.zone_from_bone(n, 8) ; eq(z, "calf") ; eq(l, "rightleg")
	z, l = w.zone_from_bone(nil, 15) ; eq(z, "brain") ; eq(l, "head")
	z, l = w.zone_from_bone(nil, 3) ; eq(z, "thigh") ; eq(l, "leftleg")
	z, l = w.zone_from_bone(nil, 999) ; eq(z, "chest") ; eq(l, "torso")
	done()
end)

test("f02 penetrating brain hit is lethal; helmet-stopped is not", function()
	boot()
	local w = H.load_script("zm_f02_wounds")
	w.set_rng(function() return 0.0 end)
	local wd = w.classify("brain", "head", { penetrated = true, dmg = 0.5, kind = "bullet" })
	ok(wd.lethal, "lethal")
	local wd2 = w.classify("brain", "head", { penetrated = false, dmg = 0.5, kind = "bullet" })
	ok(not wd2.lethal, "stopped by helmet") ; eq(wd2.bleed, 0) ; ok(wd2.concussion, "concussion")
	done()
end)

test("f02 leg hit through plate carrier: femoral arterial bleed", function()
	boot()
	local w = H.load_script("zm_f02_wounds")
	w.set_rng(function() return 0.1 end) -- < 0.64 arterial chance, < 0.3 fracture
	local wd = w.classify("thigh", "leftleg", { penetrated = true, dmg = 0.3, kind = "bullet" })
	ok(wd.arterial, "arterial") ; eq(wd.bleed, 12) ; ok(wd.fracture, "fracture") ; ok(not wd.lethal)
	w.set_rng(function() return 0.9 end)
	local wd2 = w.classify("thigh", "leftleg", { penetrated = true, dmg = 0.3, kind = "bullet" })
	ok(not wd2.arterial) ; ok(wd2.bleed > 0 and wd2.bleed < 12, "minor bleed scaled")
	done()
end)

test("f02 armor-stopped torso hit does not bleed; penetrating torso is internal", function()
	boot()
	local w = H.load_script("zm_f02_wounds")
	w.set_rng(function() return 0.99 end)
	local a = w.classify("chest", "torso", { penetrated = false, dmg = 0.2, kind = "bullet" })
	eq(a.bleed, 0) ; ok(not a.internal)
	local b = w.classify("abdomen", "torso", { penetrated = true, dmg = 0.2, kind = "bullet" })
	ok(b.internal) ; ok(b.bleed > 0) ; ok(not b.lethal)
	done()
end)

test("f02 lethal chances follow MCM", function()
	local core = boot({ ["zm/f02/lethal_head"] = 0 })
	core.refresh_settings()
	local w = H.load_script("zm_f02_wounds")
	w.set_rng(function() return 0.0 end)
	ok(not w.classify("brain", "head", { penetrated = true, dmg = 1, kind = "bullet" }).lethal, "0 = never")
	done()
end)

test("f02 apply caps bleed and keeps flags", function()
	local core = boot()
	local w = H.load_script("zm_f02_wounds")
	for _ = 1, 10 do w.apply(7, { limb = "leftleg", bleed = 12, arterial = true, fracture = true }) end
	local rec = core.get_limbs(7).leftleg
	eq(rec.bleed, w.BLEED_CAP) ; ok(rec.arterial) ; ok(rec.fracture)
	done()
end)

test("f02 minor bleeding clots, arterial does not", function()
	boot()
	local w = H.load_script("zm_f02_wounds")
	local minor = { bleed = 3, arterial = false, internal = false }
	local art = { bleed = 12, arterial = true }
	for _ = 1, 10 do w.clot(minor, 1) ; w.clot(art, 1) end
	ok(minor.bleed < 3, "clotted") ; eq(art.bleed, 12)
	done()
end)

-- ---------------------------------------------------------------- penetration (player)
test("f02 actor penetration: vest covers torso but not legs", function()
	local ini = {
		ammo_545 = { k_ap = 0.04 },          -- k_ap*10 = 0.4
		vest = { hit_fraction_actor = 0.3 }, -- plate class 0.7
	}
	boot(nil, { ini = ini })
	local w = H.load_script("zm_f02_wounds")
	local outfit = item("vest")
	function outfit:condition() return 1 end
	function outfit:cast_CustomOutfit()
		return { GetBoneArmor = function(_, b) return (b == 11 or b == 12 or b == 13 or b == 2) and 0.2 or 0.0 end }
	end
	make_actor({ slots = { [7] = outfit } })
	ok(not w.actor_penetrated("ammo_545", 12, "chest"), "plate stops 5.45 in chest")
	ok(w.actor_penetrated("ammo_545", 3, "thigh"), "leg uncovered")
	ok(w.actor_penetrated("ammo_545", 15, "brain"), "no helmet")
	done()
end)

-- ---------------------------------------------------------------- player hit flow
test("f02 player hit: cached in before_hit, measured on update, recorded on actor limbs", function()
	local core, tri = boot(nil, { ini = { ammo_9 = { k_ap = 0.1 }, wpn_x = { ammo = { "ammo_9" } } } })
	local a = first_update(core)
	tri.set_rng(function() return 0.1 end)
	weapon(77, "wpn_x")
	local shit = { type = 8, power = 0.4, weapon_id = 77, draftsman = H.make_npc(50) }
	H.fire("actor_on_before_hit", shit, 3, { ret_value = true })
	a.health = 0.7
	H.clock = 10 ; H.fire("actor_on_update")
	local rec = core.get_limbs(0).leftleg
	ok(rec and rec.bleed > 0, "leg bleeding recorded")
	done()
end)

test("f02 player lethal wound kills when lethal_wounds on and emits f02_wound", function()
	local core, tri = boot(nil, { ini = { ammo_9 = { k_ap = 0.1 }, wpn_x = { ammo = { "ammo_9" } } } })
	local a = first_update(core)
	tri.set_rng(function() return 0.0 end)
	local got
	core.on("f02_wound", function(id, wd) got = wd end, "core")
	weapon(77, "wpn_x")
	H.fire("actor_on_before_hit", { type = 8, power = 1, weapon_id = 77 }, 15, { ret_value = true })
	a.health = 0.5 ; H.clock = 10 ; H.fire("actor_on_update")
	ok(got and got.lethal, "event lethal") ; ok(a._killed, "killed")
	done()
end)

test("f02 lethal_wounds off: lethal flagged but no kill", function()
	local core, tri = boot({ ["zm/f02/lethal_wounds"] = false },
		{ ini = { ammo_9 = { k_ap = 0.1 }, wpn_x = { ammo = { "ammo_9" } } } })
	local a = first_update(core)
	tri.set_rng(function() return 0.0 end)
	weapon(77, "wpn_x")
	H.fire("actor_on_before_hit", { type = 8, power = 1, weapon_id = 77 }, 15, { ret_value = true })
	a.health = 0.5 ; H.clock = 10 ; H.fire("actor_on_update")
	ok(not a._killed)
	done()
end)

-- GAMMA ADB runs first: it takes the health itself, zeroes shit.power and sets ret_value = false.
test("f02 player hit already applied by GAMMA still wounds, with the damage really taken", function()
	local core, tri = boot(nil, { ini = {} })
	local a = first_update(core)
	tri.set_rng(function() return 0.9 end)
	H.clock = 10 ; H.fire("actor_on_update")
	local got
	core.on("f02_wound", function(_, wd) got = wd end, "core")
	a.health = 0.8
	H.fire("actor_on_before_hit", { type = 6, power = 0 }, 3, { ret_value = false })
	H.clock = 20 ; H.fire("actor_on_update")
	ok(got, "claw wound recorded") ; eq(got.limb, "leftleg")
	ok(math.abs(got.dmg - 0.2) < 1e-6, "damage measured from before the hit")
	ok(core.get_limbs(0).leftleg.bleed > 0, "bleeding")
	done()
end)

test("f02 one impact reported twice makes one wound", function()
	local core, tri = boot(nil, { ini = {} })
	local a = first_update(core)
	tri.set_rng(function() return 0.9 end)
	H.clock = 10 ; H.fire("actor_on_update")
	local n = 0
	core.on("f02_wound", function() n = n + 1 end, "core")
	a.health = 0.8
	H.fire("actor_on_before_hit", { type = 6, power = 0 }, 3, { ret_value = false })
	H.fire("actor_on_before_hit", { type = 6, power = 0 }, 3, { ret_value = false })
	H.clock = 20 ; H.fire("actor_on_update")
	eq(n, 1, "claw")
	a.health = 0.6
	H.fire("actor_on_before_hit", { type = 8, power = 0 }, 3, { ret_value = true })
	H.fire("actor_on_before_hit", { type = 8, power = 0 }, 3, { ret_value = false })
	H.clock = 30 ; H.fire("actor_on_update")
	eq(n, 2, "bullet")
	done()
end)

test("f02 player hit cancelled by another mod makes no wound", function()
	local core, tri = boot(nil, { ini = {} })
	first_update(core)
	H.clock = 10 ; H.fire("actor_on_update")
	local got
	core.on("f02_wound", function(_, wd) got = wd end, "core")
	H.fire("actor_on_before_hit", { type = 6, power = 0 }, 3, { ret_value = false })
	H.clock = 20 ; H.fire("actor_on_update")
	eq(got, nil)
	done()
end)

-- ---------------------------------------------------------------- companion hit flow
test("f02 companion hit via core limb_damaged adds wound; floor marks downed", function()
	local core, tri = boot()
	first_update(core)
	tri.set_rng(function() return 0.1 end)
	local n = make_npc_ext(9, { bones = { [3] = "bip01_l_thigh" } })
	H.add_companion_squad(1, { 9 })
	H.fire("npc_on_hit_callback", n, 0.4, nil, nil, 3)
	local rec = core.get_limbs(9).leftleg
	ok(rec.bleed > 0 and rec.arterial, "arterial on companion")
	n.health = 0.06
	H.clock = 2000 ; H.fire("actor_on_update")
	ok(n.health >= 0.05 - 1e-9, "floored")
	H.clock = 4000 ; H.fire("actor_on_update")
	ok(core.is_npc_downed(9), "marked downed at floor")
	done()
end)

test("f02 player bleeding drains health each second", function()
	local core = boot()
	local a = first_update(core)
	core.set_limb(0, "leftleg", "bleed", 10)
	core.set_limb(0, "leftleg", "arterial", true)
	H.clock = 1000 ; H.fire("actor_on_update")
	H.clock = 2000 ; H.fire("actor_on_update")
	ok(a.health < 1 and a.health > 0.97, "drained ~0.01/s: " .. a.health)
	done()
end)

-- ---------------------------------------------------------------- treatments
test("f02 treatment rules: tourniquet only on limbs", function()
	local _, tri = boot()
	ok(tri.can_treat("tourniquet", "leftleg"))
	ok(not tri.can_treat("tourniquet", "head"))
	ok(not tri.can_treat("splint", "torso"))
	ok(tri.can_treat("bandage", "head"))
	ok(not tri.can_treat("nope", "head"))
	done()
end)

test("f02 find_item prefers listed sections and skips script medkits", function()
	local core, tri = boot()
	first_update(core, { inv = { item("medkit_script"), item("medkit_army"), item("bandage") } })
	local _, sec = tri.find_item("medkit") ; eq(sec, "medkit_army")
	_, sec = tri.find_item("bandage") ; eq(sec, "bandage")
	eq(tri.find_item("splint"), nil)
	eq(tri.count_items("bandage"), 1)
	done()
end)

test("f02 timed tourniquet completes, consumes item, stops arterial bleed, emits limb_treated", function()
	local core, tri = boot()
	first_update(core, { inv = { item("jgut") } })
	core.set_limb(0, "leftleg", "bleed", 12) ; core.set_limb(0, "leftleg", "arterial", true)
	local ev
	core.on("limb_treated", function(id, limb, kind, info) ev = { id, limb, kind, info } end, "core")
	ok(tri.start(0, "leftleg", "tourniquet"), "started")
	H.clock = 1000 ; H.fire("actor_on_update")
	eq(core.get_limbs(0).leftleg.bleed, 12, "not yet")
	H.clock = 3000 ; H.fire("actor_on_update")
	eq(core.get_limbs(0).leftleg.bleed, 0) ; ok(core.get_limbs(0).leftleg.tourniquet)
	eq(H.discharged[1], "jgut")
	ok(ev and ev[1] == 0 and ev[2] == "leftleg" and ev[3] == "tourniquet" and ev[4].item == "jgut", "event")
	eq(tri.action(), nil)
	done()
end)

test("f02 treatment cancels on movement and keeps the item", function()
	local core, tri = boot()
	local a = first_update(core, { inv = { item("bandage") } })
	core.set_limb(0, "rightarm", "bleed", 3)
	ok(tri.start(0, "rightarm", "bandage"))
	a._pos = { x = 2, y = 0, z = 0 }
	H.clock = 500 ; H.fire("actor_on_update")
	eq(tri.action(), nil, "cancelled") ; eq(#H.discharged, 0)
	ok(core.get_limbs(0).rightarm.bleed > 2.5, "not treated (only clotting)")
	done()
end)

test("f02 treatment cancels when hit", function()
	local core, tri = boot()
	first_update(core, { inv = { item("bandage") } })
	ok(tri.start(0, "rightarm", "bandage"))
	H.fire("actor_on_before_hit", { type = 5, power = 0.1 }, 2, { ret_value = true })
	H.clock = 100 ; H.fire("actor_on_update")
	eq(tri.action(), nil, "cancelled by hit")
	done()
end)

test("f02 start refuses without item or for invalid limb", function()
	local core, tri = boot()
	first_update(core, { inv = {} })
	local s, why = tri.start(0, "leftleg", "tourniquet") ; ok(not s) ; eq(why, "no_item")
	s, why = tri.start(0, "head", "tourniquet") ; ok(not s) ; eq(why, "bad_limb")
	done()
end)

test("f02 bandage does not stop internal bleeding; medkit slows it; surgery stops it", function()
	local core, tri = boot()
	first_update(core)
	core.set_limb(0, "torso", "bleed", 5) ; core.set_limb(0, "torso", "internal", true)
	tri.apply_treatment(0, "torso", "bandage", "bandage")
	eq(core.get_limbs(0).torso.bleed, 5)
	tri.apply_treatment(0, "torso", "medkit", "medkit")
	ok(math.abs(core.get_limbs(0).torso.bleed - 2) < 1e-6, "medkit -60%")
	tri.apply_treatment(0, "torso", "surgery", "surgery_kit")
	eq(core.get_limbs(0).torso.bleed, 0) ; ok(not core.get_limbs(0).torso.internal)
	done()
end)

test("f02 BHS: bandage adds temporary HP to chosen limb and persists vars", function()
	local core, tri = boot(nil, { bhs = true })
	first_update(core)
	local b = zzz_player_injuries
	b.health.leftleg = 1
	tri.apply_treatment(0, "leftleg", "bandage", "bandage")
	eq(b.health.leftleg, 4) ; eq(b.timedhp.leftleg, 3) ; eq(b.health.rightleg, 5, "other limb untouched")
	eq(H.saved_vars["health.leftleg"], 4) ; eq(H.saved_vars["timedhp.leftleg"], 3)
	done()
end)

test("f02 BHS: splint makes a 0-HP limb usable with permanent HP", function()
	local core, tri = boot(nil, { bhs = true })
	first_update(core)
	local b = zzz_player_injuries
	b.health.rightarm = 0 ; core.set_limb(0, "rightarm", "fracture", true)
	tri.apply_treatment(0, "rightarm", "splint", "zm_f02_splint")
	eq(b.health.rightarm, 1) ; eq(b.timedhp.rightarm, 0)
	ok(not core.get_limbs(0).rightarm.fracture) ; ok(core.get_limbs(0).rightarm.splinted)
	done()
end)

test("f02 BHS: medkit heals x2 the BHS amount, capped at max", function()
	local core, tri = boot(nil, { bhs = true })
	first_update(core)
	local b = zzz_player_injuries
	b.medkits = { medkit = { leftarm = 2, torso = 5 } }
	b.health.leftarm = 0
	tri.apply_treatment(0, "leftarm", "medkit", "medkit")
	eq(b.health.leftarm, 4) ; eq(b.timedhp.leftarm, 4)
	b.health.torso = 8
	tri.apply_treatment(0, "torso", "medkit", "medkit")
	eq(b.health.torso, 11, "capped")
	done()
end)

test("f02 companion medkit restores health and emits medkit kind", function()
	local core, tri = boot()
	first_update(core)
	local n = make_npc_ext(9, { health = 0.2 })
	local kind
	core.on("limb_treated", function(_, _, k) kind = k end, "core")
	tri.apply_treatment(9, "torso", "medkit", "medkit")
	ok(n.health > 0.45, "healed") ; eq(kind, "medkit")
	done()
end)

test("f02 target selection: companion in range else self", function()
	local core, tri = boot()
	first_update(core)
	local n = make_npc_ext(9, { info = { npcx_is_companion = true }, pos = { x = 1, y = 0, z = 0 } })
	level.get_target_obj = function() return n end
	eq(tri.pick_target(), 9)
	function n:position() return { x = 50, y = 0, z = 0 } end
	eq(tri.pick_target(), 0)
	level.get_target_obj = nil
	eq(tri.pick_target(), 0)
	done()
end)

test("f02 hotkey opens UI; disabled feature ignores it", function()
	local core = boot({ ["zm/f02/key"] = 64 })
	first_update(core)
	H.fire("on_key_press", 64)
	eq(H.ui_calls[1], "open:0")
	H.mcm_values["zm/core/f02_enabled"] = false ; H.fire("on_option_change")
	H.fire("on_key_press", 64)
	eq(#H.ui_calls, 2, "only close added by disable") ; eq(H.ui_calls[2], "close")
	done()
end)

test("f02 limb view merges BHS HP for the player", function()
	local core, tri = boot(nil, { bhs = true })
	first_update(core)
	zzz_player_injuries.health.leftleg = 2
	core.set_limb(0, "leftleg", "bleed", 12) ; core.set_limb(0, "leftleg", "arterial", true)
	local v = tri.limb_view(0, "leftleg")
	eq(v.hp, 2) ; eq(v.maxhp, 5) ; eq(v.state, "critical")
	eq(tri.limb_view(0, "head").state, "ok")
	done()
end)

test("f02 save/load round trip, no errors", function()
	local core = boot({})
	first_update(core)
	local m = {} ; H.fire("save_state", m)
	eq(m.zone_milsim.f02.v, 1)
	H.fire("load_state", m)
	ok(not H.log_has("error"), table.concat(H.log_lines, " | "))
	done()
end)

test("f02 MCM rows and kinds have strings", function()
	local _, tri = boot({})
	local f = io.open(H.TEXT_DIR .. "ui_st_zm_f02.xml", "r") ; local xml = f:read("*a") ; f:close()
	for _, row in ipairs(tri.zm_feature.mcm_options()) do
		if row.type == "desc" then
			ok(xml:find('id="' .. row.text .. '"', 1, true), "desc " .. row.text)
		elseif row.type ~= "line" then
			ok(xml:find('id="ui_mcm_zm_f02_' .. row.id .. '"', 1, true), "caption " .. row.id)
		end
	end
	for _, k in ipairs({ "bandage", "tourniquet", "splint", "medkit", "surgery" }) do
		ok(xml:find('id="ui_st_zm_f02_kind_' .. k .. '"', 1, true), "kind " .. k)
	end
	done()
end)

test("f02 no blood is lost while downed, and whoever revives the player dresses the wounds", function()
	local core, tri = boot({})
	first_update(core)
	H.load_script("zm_f02_wounds")
	local function secs(n) for _ = 1, n do H.clock = H.clock + 1000 ; H.fire("actor_on_update") end end
	core.set_limb(0, "leftleg", "bleed", 12) ; core.set_limb(0, "leftleg", "arterial", true) ; core.set_limb(0, "leftleg", "fracture", true)
	secs(3) ; local b = tri.get_blood_volume() ; ok(b < 100, "bleeds while up")
	core.set_actor_downed(true, {}) ; secs(5) ; eq(tri.get_blood_volume(), b)
	tri.set_blood_volume(10) ; core.set_actor_downed(false)
	local r = core.get_limbs(0).leftleg
	eq(r.bleed, 0) ; ok(not r.arterial and r.bandaged) ; ok(r.fracture, "the fracture stays") ; eq(tri.get_blood_volume(), 50)
	secs(5) ; ok(tri.get_blood_volume() >= 50)
	done()
end)
