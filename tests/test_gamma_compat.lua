-- Offline unit tests for G.A.M.M.A. compatibility bridges (loaded by tests/run_tests.lua).
-- Covers: BHS (f02), FDDA guard (f02), Mags Redux (f12), GBOOBS ballistics (f05/f11), Dynamic Suppression (f08).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local EXTRA_STUBS = {
	"DIK_keys", "actor_menu", "game", "hit", "sound_object", "utils_obj", "utils_item",
	"time_global", "zzz_player_injuries", "enhanced_animations", "magazine_binder",
	"magazines", "SYS_GetParam", "ini_sys", "nms_main", "level", "IsWeapon", "AC_ID",
	"vector", "axr_main",
}

local function cleanup()
	for _, k in ipairs(EXTRA_STUBS) do rawset(_G, k, nil) end
	db.actor = nil
end

local function make_actor(items)
	items = items or {}
	local a = H.make_npc(0, { pos = { x = 0, y = 0, z = 0 } })
	a.health = 1
	a._items = items
	function a:iterate_inventory(fn)
		for _, obj in ipairs(self._items) do fn(self, obj) end
	end
	function a:object(sec)
		for _, obj in ipairs(self._items) do
			if obj:section() == sec then return obj end
		end
		return nil
	end
	function a:active_item() return self._active_item end
	function a:item_in_slot() return self._slot_item end
	function a:change_health(d) self.health = math.max(0, math.min(1, self.health + d)) end
	function a:give_game_news() end
	return a
end

local function make_item(sec)
	return {
		_sec = sec,
		section = function(self) return self._sec end,
	}
end

local function make_wpn(opts)
	opts = opts or {}
	local id = opts.id or 101
	local sec = opts.sec or "wpn_ak74"
	local fire_dist = opts.fire_dist or 400
	local elapsed = opts.elapsed
	local mag_size = opts.mag_size or 30
	local gl_mode = opts.gl_mode == true
	local scope_status = opts.scope_status or 1
	local w = {
		_id = id,
		_sec = sec,
		_fire_dist = fire_dist,
		id = function(self) return self._id end,
		section = function(self) return self._sec end,
		GetAmmoElapsed = function() return elapsed end,
		get_ammo_in_magazine = function() return elapsed end,
		GetAmmoMagSize = function() return mag_size end,
		weapon_in_grenade_mode = function() return gl_mode end,
		IsZoomed = function() return opts.zoomed == true end,
		GetScopeStatus = function() return scope_status end,
		IsScopeAttached = function() return opts.scoped ~= false end,
		IsSilencerAttached = function() return opts.suppressed == true end,
		GetFireDistance = function(self) return self._fire_dist end,
		SetFireDistance = function(self, d) self._fire_dist = d end,
		GetHitPower = function() return opts.hit_power end,
		GetHitImpulse = function() return opts.hit_impulse end,
		get_ammo_type = function() return opts.ammo_type or 0 end,
		condition = function() return opts.condition or 1.0 end,
	}
	H.objects[id] = w
	return w
end

local function boot_features(mcm, scripts)
	H.reset()
	H.set_mcm(mcm or {})
	rawset(_G, "DIK_keys", H.enum({
		DIK_H = 35, DIK_COMMA = 51, DIK_PRIOR = 201, DIK_NEXT = 209,
		DIK_LBRACKET = 26, DIK_RBRACKET = 27, DIK_K = 37, DIK_J = 36, DIK_U = 22,
	}))
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	rawset(_G, "game", {
		translate_string = function(id) return id end,
		hud_calls = {},
		play_hud_motion = function(...) game.hud_calls[#game.hud_calls + 1] = { ... } end,
	})
	rawset(_G, "hit", { fire_wound = 6, wound = 3, explosion = 7, strike = 4 })
	rawset(_G, "time_global", function() return H.clock end)
	rawset(_G, "utils_item", { discharge = function() end })
	rawset(_G, "AC_ID", 0)
	local core = H.load_script("zm_core")
	core.on_game_start()
	for _, s in ipairs(scripts or {}) do
		local mod = H.load_script(s)
		if mod and mod.on_game_start then mod.on_game_start() end
	end
	core.refresh_settings()
	return core
end

-- ----------------------------------------------------------------- BHS Bridge (f02)
test("gamma f02 BHS bridge: splint heals broken limb 0->1 perm HP and stabilizes damaged timedhp", function()
	local saved = {}
	boot_features({}, { "zm_f02_wounds", "zm_f02_triage" })
	db.actor = make_actor({ make_item("zm_f02_splint") })
	H.fire("actor_on_first_update")

	rawset(_G, "utils_obj", { save_var = function(_, k, v) saved[k] = v end })
	rawset(_G, "zzz_player_injuries", {
		health  = { head = 4, torso = 5, leftarm = 3, rightarm = 3, leftleg = 0, rightleg = 3 },
		maxhp   = { head = 5, torso = 5, leftarm = 5, rightarm = 5, leftleg = 5, rightleg = 5 },
		timedhp = { head = 0, torso = 0, leftarm = 2, rightarm = 0, leftleg = 0, rightleg = 0 },
		medkits = { lastregen = 100 },
	})

	-- Broken limb (0 HP) -> 1 permanent HP, timedhp remains 0, persisted
	zm_core.set_limb(0, "leftleg", "fracture", true)
	ok(zm_f02_triage.apply_treatment(0, "leftleg", "splint", "zm_f02_splint"))
	eq(zzz_player_injuries.health.leftleg, 1, "broken limb healed to 1")
	eq(zzz_player_injuries.timedhp.leftleg, 0, "permanent HP does not add timedhp")
	eq(saved["health.leftleg"], 1, "health persisted")
	eq(saved["timedhp.leftleg"], 0, "timedhp persisted")
	eq(zm_core.get_limbs(0).leftleg.fracture, false, "fracture cleared")
	eq(zm_core.get_limbs(0).leftleg.splinted, true, "splinted set")

	-- Damaged limb (>0 HP, timedhp=2) -> stabilized (timedhp decremented by 1), persisted
	zm_core.set_limb(0, "leftarm", "fracture", true)
	ok(zm_f02_triage.apply_treatment(0, "leftarm", "splint", "zm_f02_splint"))
	eq(zzz_player_injuries.health.leftarm, 3, "health unchanged on non-zero limb")
	eq(zzz_player_injuries.timedhp.leftarm, 1, "timedhp stabilized down by 1")
	eq(saved["timedhp.leftarm"], 1, "stabilized timedhp persisted")
	cleanup()
end)

test("gamma f02 BHS bridge: saline restores blood + temp HP, refreshes lastregen, clamps timedhp, no-ops without BHS", function()
	local saved = {}
	boot_features({}, { "zm_f02_wounds", "zm_f02_triage" })
	db.actor = make_actor({ make_item("zm_f02_saline") })
	H.fire("actor_on_first_update")

	rawset(_G, "utils_obj", { save_var = function(_, k, v) saved[k] = v end })
	rawset(_G, "zzz_player_injuries", {
		health  = { head = 4, torso = 2, leftarm = 3, rightarm = 3, leftleg = 3, rightleg = 3 },
		maxhp   = { head = 5, torso = 5, leftarm = 5, rightarm = 5, leftleg = 5, rightleg = 5 },
		timedhp = { head = 4, torso = 2, leftarm = 0, rightarm = 0, leftleg = 0, rightleg = 0 },
		medkits = { lastregen = 500 },
	})

	H.clock = 9876
	zm_f02_triage.set_blood_volume(40)
	ok(zm_f02_triage.apply_treatment(0, "torso", "saline", "zm_f02_saline"))
	eq(zm_f02_triage.get_blood_volume(), 75, "blood volume +35")
	eq(zzz_player_injuries.health.torso, 4, "torso +2 temp HP")
	eq(zzz_player_injuries.timedhp.torso, 4, "torso timedhp clamped to new_h=4")
	eq(zzz_player_injuries.health.head, 5, "head capped at maxhp=5")
	eq(zzz_player_injuries.timedhp.head, 5, "head timedhp clamped to maxhp=5")
	eq(zzz_player_injuries.medkits.lastregen, 9876, "lastregen refreshed to time_global()")
	eq(saved["health.torso"], 4, "torso health persisted")
	eq(saved["health.head"], 5, "head health persisted")

	-- Safely no-ops on BHS when zzz_player_injuries is absent, still restores blood volume
	rawset(_G, "zzz_player_injuries", nil)
	zm_f02_triage.set_blood_volume(80)
	ok(zm_f02_triage.apply_treatment(0, "torso", "saline", "zm_f02_saline"))
	eq(zm_f02_triage.get_blood_volume(), 100, "blood volume clamped to 100 without BHS")
	cleanup()
end)

-- ----------------------------------------------------------------- FDDA Guard (f02)
test("gamma f02 FDDA guard: saline skips HUD motion when enhanced_animations is busy", function()
	boot_features({}, { "zm_f02_wounds", "zm_f02_triage" })
	db.actor = make_actor({ make_item("zm_f02_saline") })
	H.fire("actor_on_first_update")

	-- Busy via used_item
	rawset(_G, "enhanced_animations", { used_item = "medkit" })
	ok(zm_f02_triage.start(0, "torso", "saline"))
	eq(#game.hud_calls, 0, "skipped when used_item set")
	zm_f02_triage.cancel("test")

	-- Busy via anim_section
	rawset(_G, "enhanced_animations", { anim_section = "anm_eat" })
	ok(zm_f02_triage.start(0, "torso", "saline"))
	eq(#game.hud_calls, 0, "skipped when anim_section set")
	zm_f02_triage.cancel("test")

	-- Busy via ea_flag
	rawset(_G, "enhanced_animations", { ea_flag = true })
	ok(zm_f02_triage.start(0, "torso", "saline"))
	eq(#game.hud_calls, 0, "skipped when ea_flag true")
	zm_f02_triage.cancel("test")

	-- Idle -> plays HUD motion
	rawset(_G, "enhanced_animations", {})
	ok(zm_f02_triage.start(0, "torso", "saline"))
	eq(#game.hud_calls, 1, "played when FDDA idle")
	eq(game.hud_calls[1][1], 2)
	eq(game.hud_calls[1][2], "zm_f02_saline_hud")
	zm_f02_triage.cancel("test")
	cleanup()
end)

-- ----------------------------------------------------------------- Mags Redux Bridge (f12)
test("gamma f12 Mags Redux: extended mag, no-mag empty, chambered-only, jammed, and GL bypass", function()
	boot_features({}, { "zm_f12_weapons" })
	db.actor = make_actor()
	H.fire("actor_on_first_update")

	rawset(_G, "SYS_GetParam", function(_, sec, key)
		if sec == "mag_ak74_60" and key == "max_mag_size" then return 60 end
		return nil
	end)

	local cur_mag = { section = "mag_ak74_60", loaded = {} }
	local is_jammed = false
	rawset(_G, "magazine_binder", {
		is_supported_weapon = function(sec) return sec == "wpn_ak74" end,
		get_mag_loaded = function() return cur_mag end,
	})
	rawset(_G, "magazines", {
		is_jammed_weapon = function() return is_jammed end,
	})

	-- 1. Extended mag (58/60 -> full)
	local w = make_wpn({ id = 201, sec = "wpn_ak74", elapsed = 58, mag_size = 30 })
	db.actor._active_item = w
	local st = zm_f12_weapons.get_mag_state(w)
	eq(st.mag_size, 60, "uses extended mag capacity")
	eq(st.elapsed, 58)
	eq(st.mag_sec, "mag_ak74_60")
	eq(st.no_mag, false)
	eq(st.jammed, false)
	local key = zm_f12_weapons.check_magazine()
	eq(key, "ui_st_zm_f12_mag_full")

	-- 2. Fallback to #mag_data.loaded when GetAmmoElapsed returns nil
	local w_nil_el = make_wpn({ id = 202, sec = "wpn_ak74", elapsed = nil, mag_size = 30 })
	cur_mag = { section = "mag_ak74_60", loaded = { "a","a","a","a","a","a","a","a","a","a" } }
	local st_fb = zm_f12_weapons.get_mag_state(w_nil_el)
	eq(st_fb.elapsed, 10, "reads count from mag_data.loaded")
	eq(st_fb.mag_size, 60)

	-- 3. No mag / empty
	cur_mag = nil
	local w_empty = make_wpn({ id = 203, sec = "wpn_ak74", elapsed = 0, mag_size = 30 })
	db.actor._active_item = w_empty
	local st_empty = zm_f12_weapons.get_mag_state(w_empty)
	eq(st_empty.no_mag, true)
	eq(st_empty.elapsed, 0)
	eq(zm_f12_weapons.check_magazine(), "ui_st_zm_f12_mag_empty")

	-- 4. Chambered-only (no mag, 1 round in chamber)
	local w_ch = make_wpn({ id = 204, sec = "wpn_ak74", elapsed = 1, mag_size = 30 })
	db.actor._active_item = w_ch
	local st_ch = zm_f12_weapons.get_mag_state(w_ch)
	eq(st_ch.no_mag, true)
	eq(st_ch.elapsed, 1)
	eq(zm_f12_weapons.check_magazine(), "ui_st_zm_f12_mag_almost_empty")

	-- 5. Jammed weapon flag
	is_jammed = true
	cur_mag = { section = "mag_ak74_60", loaded = {} }
	local st_jam = zm_f12_weapons.get_mag_state(w)
	eq(st_jam.jammed, true, "reports jammed state from Mags Redux")

	-- 6. Grenade launcher mode bypasses Mags Redux
	local w_gl = make_wpn({ id = 205, sec = "wpn_ak74", elapsed = 1, mag_size = 1, gl_mode = true })
	local st_gl = zm_f12_weapons.get_mag_state(w_gl)
	eq(st_gl.mag_sec, nil, "GL mode bypasses mag_sec")
	eq(st_gl.no_mag, false, "GL mode bypasses no_mag")
	eq(st_gl.jammed, false, "GL mode bypasses jammed")
	eq(st_gl.mag_size, 1)
	eq(st_gl.elapsed, 1)
	cleanup()
end)

-- ----------------------------------------------------------------- GBOOBS Ballistics (f05 & f11)
test("gamma f05 GBOOBS: per-ammo k_air_resistance clamping and application on bullet swap", function()
	boot_features({ ["zm/core/f11_enabled"] = false }, { "zm_f05_zeroing" })
	db.actor = make_actor()
	H.fire("actor_on_first_update")

	local ammo_kar = {}
	local spawned = {}
	rawset(_G, "IsWeapon", function() return true end)
	rawset(_G, "level", {
		object_by_id = function(id) return H.objects[id] end,
		gravity = function() return 19.62 end,
		add_bullet = function(tbl) spawned[#spawned + 1] = tbl end,
	})
	rawset(_G, "ini_sys", {
		r_float_ex = function(_, sec, key, def)
			if sec == "bullet_manager" and key == "air_resistance_k" then return 0.4 end
			if key == "k_air_resistance" then return ammo_kar[sec] end
			return def
		end,
	})

	local w = make_wpn({ id = 301, sec = "wpn_svd", fire_dist = 800, scope_status = 1, zoomed = true })
	db.actor._active_item = w
	H.fire("actor_on_weapon_zoom_in", w)

	local function fire_ammo(sec)
		spawned = {}
		H.fire("bullet_on_init", {
			parent_id = 0, weapon_id = 301, section = sec,
			position = { x = 0, y = 1.6, z = 0 },
			direction = { x = 0, y = 0, z = 1 },
			speed = 830,
		})
		return spawned[1] and spawned[1].air_resistance
	end

	ammo_kar["ammo_normal"] = 0.5
	ammo_kar["ammo_low"]    = 0.0001
	ammo_kar["ammo_high"]   = 99.0

	eq(fire_ammo("ammo_normal"), 0.4 * 0.5, "normal k_air_resistance applied")
	eq(fire_ammo("ammo_low"),    0.4 * 0.01, "low k_air_resistance clamped to 0.01")
	eq(fire_ammo("ammo_high"),   0.4 * 5.0, "high k_air_resistance clamped to 5.0")
	eq(fire_ammo("ammo_absent"), 0.4, "absent k_air_resistance falls back to base_k")
	cleanup()
end)

test("gamma f11 GBOOBS & Mags Redux: get_sec_chambered + k_air_resistance/k_ap/k_hit readouts", function()
	boot_features({}, { "zm_f11_ballistics" })
	db.actor = make_actor()
	H.fire("actor_on_first_update")

	local ammo_tbl = {
		["ammo_7.62x54_ap"] = { k_air_resistance = 0.75, k_ap = 0.85, k_hit = 1.25 },
		["ammo_7.62x54_lo"] = { k_air_resistance = 0.001, k_ap = 0.1, k_hit = 0.9 },
		["ammo_7.62x54_hi"] = { k_air_resistance = 20.0, k_ap = 1.0, k_hit = 1.5 },
	}
	rawset(_G, "ini_sys", {
		r_float_ex = function(_, sec, key, def)
			if sec == "bullet_manager" and key == "air_resistance_k" then return 0.5 end
			if sec == "wpn_svd" and key == "bullet_speed" then return 830 end
			local t = ammo_tbl[sec]
			if t and t[key] ~= nil then return t[key] end
			return def
		end,
		r_string_ex = function(_, sec, key)
			if sec == "wpn_svd" and key == "ammo_class" then return "ammo_7.62x54_7h1, ammo_7.62x54_ap" end
			return nil
		end,
	})

	local chambered = "ammo_7.62x54_ap"
	rawset(_G, "magazines", { get_sec_chambered = function() return chambered end })

	local w = make_wpn({ id = 401, sec = "wpn_svd", ammo_type = 0 })
	local prof = zm_f11_ballistics.detect_weapon_profile(w)
	eq(prof.ammo_sec, "ammo_7.62x54_ap", "chambered round read from magazines.get_sec_chambered")
	eq(prof.k_air_res, 0.75)
	eq(prof.air_k, 0.5 * 0.75, "air_k uses k_air_resistance")
	eq(prof.k_ap, 0.85)
	eq(prof.k_hit, 1.25)

	-- Clamping low/high
	chambered = "ammo_7.62x54_lo"
	local p_lo = zm_f11_ballistics.detect_weapon_profile(w)
	eq(p_lo.k_air_res, 0.01, "low clamped to 0.01")
	eq(p_lo.air_k, 0.5 * 0.01)

	chambered = "ammo_7.62x54_hi"
	local p_hi = zm_f11_ballistics.detect_weapon_profile(w)
	eq(p_hi.k_air_res, 5.0, "high clamped to 5.0")
	eq(p_hi.air_k, 0.5 * 5.0)

	-- Nil-safe fallback when magazines and GBOOBS keys are absent
	rawset(_G, "magazines", nil)
	local p_def = zm_f11_ballistics.detect_weapon_profile(w)
	eq(p_def.ammo_sec, "ammo_7.62x54_7h1", "falls back to ammo_class[0]")
	eq(p_def.k_air_res, nil)
	eq(p_def.k_ap, nil)
	eq(p_def.k_hit, nil)
	cleanup()
end)

-- ----------------------------------------------------------------- Dynamic Suppression (f08)
test("gamma f08 Dynamic Suppression: respects near_miss_suppression/enabled == false", function()
	local pp_added = {}
	local function run_case(nms_present, nms_enabled)
		pp_added = {}
		local mcm = { ["zm/f08/blur"] = true }
		if nms_enabled ~= nil then mcm["near_miss_suppression/enabled"] = nms_enabled end
		boot_features(mcm, { "zm_f08_suppression" })
		db.actor = make_actor()
		rawset(_G, "nms_main", nms_present and {} or nil)
		rawset(_G, "level", {
			object_by_id = function(id) return H.objects[id] end,
			add_pp_effector = function(name, id) pp_added[#pp_added + 1] = { name, id } end,
			set_pp_effector_factor = function() end,
			remove_pp_effector = function() end,
		})
		zm_f08_suppression.add_power(0.6)
		zm_f08_suppression.update(H.clock)
		return #pp_added
	end

	eq(run_case(true, true),  0, "defers blur when Dynamic Suppression installed and enabled")
	eq(run_case(true, nil),   0, "defers blur when Dynamic Suppression installed and MCM unset")
	eq(run_case(true, false), 1, "engages F08 blur when Dynamic Suppression installed but disabled")
	eq(pp_added[1][1], "blur.ppe")
	eq(run_case(false, nil),  1, "engages F08 blur when Dynamic Suppression absent")
	cleanup()
end)
