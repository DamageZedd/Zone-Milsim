-- Offline tests for F11 Precision Ballistics, Devices, Spotter Splash & Resting.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "AC_ID", "DIK_keys", "actor_menu", "game", "device", "ray_pick", "rq_target", "vector", "ini_sys", "axr_main" }

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
	level.gravity = nil
	level.get_weather = nil
	level.get_time_hours = nil
end

local function setup(opts)
	opts = opts or {}
	H.reset()
	H.set_mcm(opts.mcm)
	rawset(_G, "AC_ID", 0)
	rawset(_G, "DIK_keys", H.enum({ DIK_K = 37, DIK_J = 36, DIK_U = 22 }))
	rawset(_G, "rq_target", { rqtBoth = 3 })
	rawset(_G, "axr_main", { weapon_is_zoomed = opts.zoomed == true })
	rawset(_G, "vector", function() return { set = function(_, x, y, z) return { x = x, y = y, z = z } end } end)
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	local strings = {
		ui_st_zm_f11_name = "Ballistics",
		ui_st_zm_f11_kestrel_msg = "Kestrel: %.1f m/s from %d o'clock (%d%% cross) | %.0f C | %.0f hPa",
		ui_st_zm_f11_solver_msg = "Solution (%dm): UP %.1f mil (%d clicks) | WIND %.1f mil %s | ToF %.2fs",
		ui_st_zm_f11_splash_msg = "Spotter: Impact %.1f mil %s, %.1f mil %s",
		ui_st_zm_f11_splash_hit = "Spotter: On target!",
		ui_st_zm_f11_high = "high", ui_st_zm_f11_low = "low",
		ui_st_zm_f11_left = "left", ui_st_zm_f11_right = "right",
		ui_st_zm_f11_rested = "Weapon braced",
		ui_st_zm_f11_need_kestrel = "Need Kestrel",
		ui_st_zm_f11_need_solver = "Need Solver",
		ui_st_zm_f11_need_range = "Need Range",
	}
	rawset(_G, "game", { translate_string = function(id) return strings[id] or id end })
	local inv = opts.inv or {}
	db.actor = {
		position = function() return { x = 0, y = 0, z = 0 } end,
		object = function(_, sec) return inv[sec] end,
		active_item = function() return { section = function() return "wpn_svd" end } end,
		active_detector = function() return opts.held and { section = function() return opts.held end } or nil end,
	}
	rawset(_G, "ini_sys", { r_float_ex = function(_, sec, k, def) return k == "bullet_speed" and 830 or def end })
	rawset(_G, "device", function()
		return {
			cam_pos = { x = 0, y = 1.6, z = 0 },
			cam_dir = opts.cam_dir or { x = 0, y = 0, z = 1 },
		}
	end)
	rawset(_G, "ray_pick", function()
		local hit ; return { query = function() hit = true ; return true end, get_distance = function() return hit and (opts.ray_dist or 5) or 0 end }
	end)
	level.gravity = function() return 19.62 end
	level.get_weather = function() return opts.weather or "clear" end
	level.get_time_hours = function() return opts.hour or 12 end

	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f06_rangefinding").on_game_start()
	H.load_script("zm_f11_ballistics").on_game_start()
	H.fire("actor_on_first_update")
end

test("f11 atmospherics: cold high-pressure air is denser; hot temp boosts powder velocity", function()
	setup()
	local cold = zm_f11_ballistics.air_density_ratio(-10, 1030, 0.3)
	local hot  = zm_f11_ballistics.air_density_ratio(35, 985, 0.9)
	ok(cold > 1.05, "cold dense air > 1.05")
	ok(hot < 0.95, "hot thin air < 0.95")
	ok(zm_f11_ballistics.temp_velocity_mult(35) > 1.0, "warm powder faster")
	ok(zm_f11_ballistics.temp_velocity_mult(-10) < 1.0, "cold powder slower")
	done()
end)

test("f11 ballistics: wind drift, Coriolis, spin drift, and Eotvos", function()
	setup()
	zm_f11_ballistics.set_environment({ wind_speed = 8, wind_dir_deg = 270, temp_c = 15, pressure_hpa = 1013 })
	local cross, head = zm_f11_ballistics.wind_components(0, 8, 270)
	ok(cross > 7.9 and math.abs(head) < 0.1, "west wind pushes northbound shot right")
	local pt_e = zm_f11_ballistics.solve_ballistic_point(800, 830, 19.62, 0.3, { azim_deg = 90, coriolis = true, spin = true, cross_right = 8 })
	local pt_w = zm_f11_ballistics.solve_ballistic_point(800, 830, 19.62, 0.3, { azim_deg = 270, coriolis = true, spin = true, cross_right = 8 })
	ok(pt_e.wind_drift_m > 0, "wind drifts bullet right")
	ok(pt_e.coriolis_m > 0 and pt_e.spin_m > 0, "Coriolis and spin drift right in Northern Hemisphere")
	ok(pt_e.drop_m < pt_w.drop_m, "Eotvos: shooting East drops slightly less than West")

	done()
end)

test("f11 devices: Kestrel and Ballistic Solver readouts & adjust_shot", function()
	setup({ inv = { zm_kestrel = true, zm_ballistic_calc = true }, held = "zm_kestrel" })
	zm_f11_ballistics.set_environment({ wind_speed = 6, wind_dir_deg = 90, temp_c = 5, pressure_hpa = 1020 })
	local kmsg = zm_f11_ballistics.read_kestrel()
	ok(kmsg and kmsg:find("6.0 m/s", 1, true), "Kestrel reports wind")
	local pt, smsg = zm_f11_ballistics.run_solver(500)
	ok(pt and pt.elev_mil > 0, "solver computes elevation")
	ok(smsg and smsg:find("500m", 1, true), "solver message shows range")

	local d2, s2, k2 = zm_f11_ballistics.adjust_shot({ x = 0, y = 0, z = 1 }, 830, 0.3, 500, 19.62, 0)
	ok(d2.x ~= 0, "wind/Coriolis deflects bullet laterally")
	ok(s2 < 830, "cold 5 C lowers muzzle speed slightly")
	eq(k2, 0.3, "the engine ignores another drag; its effect is in the direction")
	done()
end)

test("f11 spotter splash calls vertical and horizontal mil error", function()
	setup()
	H.add_companion_squad(1, { 77 })
	H.objects[77] = { id = function() return 77 end, alive = function() return true end, position = function() return { x = 5, y = 0, z = 0 } end }
	local got
	zm_core.on("f11_splash", function(e) got = e end, "core")
	-- Impact 300 m ahead, 0.6 m low (-2 mil), 0.3 m left (-1 mil)
	H.fire("bullet_on_impact", { parent_id = 0, position = { x = -0.3, y = 1.0, z = 300 } })
	ok(got ~= nil, "splash emitted")
	ok(got.v_mil < -1.5, "impact low")
	ok(actor_menu.msgs[#actor_menu.msgs]:find("low", 1, true), "calls low")
	done()
end)

test("f11 weapon resting activates when zoomed near support surface", function()
	setup({ zoomed = true, ray_dist = 0.45 })
	ok(zm_f11_ballistics.check_weapon_rest(), "braced on surface")
	ok(zm_f11_ballistics.is_rested(), "is_rested true")
	-- a wall in front, its top 0.3 m under the barrel; nothing under the eye
	ray_pick = function(pos) return { query = function() return true end, get_distance = function() return pos.z and pos.z > 0.4 and 0.3 or 1.6 end } end
	ok(zm_f11_ballistics.check_weapon_rest(), "on cover")
	ray_pick = function(pos) return { query = function() return true end, get_distance = function() return pos.z and pos.z > 0.4 and 0.8 or 1.6 end } end
	eq(zm_f11_ballistics.check_weapon_rest(), false, "too far below")
	done()
end)

test("f11 weapon auto-detect, manual truing, programmed solver & LRF sync", function()
	setup({ inv = { zm_kestrel = true, zm_ballistic_calc = true, zm_f06_lrf_pro = true } })
	-- Simulate sniper rifle in slot 3 while player holds a non-weapon in hand
	local rifle = {
		id = function() return 404 end,
		section = function() return "wpn_sv98_338" end,
		get_ammo_type = function() return 0 end,
		IsSilencerAttached = function() return true end,
		IsScopeAttached = function() return true end,
		condition = function() return 0.95 end,
	}
	db.actor.active_item = function() return { section = function() return "zm_f06_lrf_pro" end } end
	db.actor.item_in_slot = function(_, s) return s == 3 and rifle or nil end
	ini_sys.r_float_ex = function(_, sec, k, def)
		if k == "bullet_speed" then return 900 end
		if k == "bullet_speed_k" then return 1.02 end
		return def
	end
	ini_sys.r_string_ex = function(_, sec, k)
		if k == "ammo_class" then return "ammo_338_lapua" end
		if k == "inv_name_short" then return sec == "wpn_sv98_338" and "SV-98 .338" or ".338 Lapua" end
		if k == "silencer_name" then return "wpn_sil" end
		return nil
	end

	local prof = zm_f11_ballistics.detect_weapon_profile()
	eq(prof.wpn_id, 404)
	eq(prof.caliber, ".338 Lapua")
	ok(prof.suppressed, "suppressor detected")
	ok(prof.scoped and prof.bore_cm > 5.0, "scoped bore height")
	eq(prof.mv, 918, "suppressor factor from the config")

	-- Manual truing persists and updates solver
	zm_f11_ballistics.set_weapon_truing(404, { mv = 935, bc_g1 = 0.69, zero_m = 200 })
	local prof2 = zm_f11_ballistics.detect_weapon_profile()
	eq(prof2.mv, 935)
	eq(prof2.zero_m, 200)
	ok(prof2.trued, "marked trued")

	-- Vector 21 range event auto-syncs into programmed target state
	zm_core.emit("f06_range_called", { dist_m = 750, slant_m = 760, incl_deg = 8, azim_deg = 120, source = "rangefinder_pro" })
	local ds = zm_f11_ballistics.get_device_state()
	eq(ds.prog_range_m, 750)
	eq(ds.prog_azim_deg, 120)
	ok(ds.lrf_synced, "LRF auto-linked")

	local pt = zm_f11_ballistics.solve_programmed_target()
	ok(pt and pt.elev_mil > 0 and pt.tof > 0.5, "programmed target solved with trued .338 profile")

	-- Save/load preserves truing & Kestrel backlight mode
	zm_f11_ballistics.set_device_state({ kestrel_backlight = 2 })
	local blob = {}
	zm_f11_ballistics.zm_feature.save(blob)
	zm_f11_ballistics.zm_feature.load(blob)
	eq(zm_f11_ballistics.get_device_state().kestrel_backlight, 2)
	eq(zm_f11_ballistics.detect_weapon_profile().mv, 935)
	done()
end)

-- Engine flight as measured in GAMMA (drag factor 1.0, gravity 9.81): the launch
-- direction after F05 + F11, flown by that law, must land where the device said.
local function fly(dir, v0, k, dist)
	local h = math.sqrt(dir.x * dir.x + dir.z * dir.z)
	local t = (1 - math.sqrt(1 - 2 * k * dist / v0)) / k
	return dir.x / h * dist, dir.y / h * dist - 9.81 * t * t / 2
end

test("f11 bullets land where the device says, at every range and wind", function()
	for _, c in ipairs({ { 200, 5, 90 }, { 350, 11, 250 }, { 500, 8, 20 }, { 600, 13, 130 } }) do
		local dist, wind, from = c[1], c[2], c[3]
		setup({ inv = { zm_ballistic_calc = true, zm_kestrel = true }, ray_dist = dist })
		local F = H.load_script("zm_f05_zeroing")
		ray_pick = function() return { set_position = function() end, set_direction = function() end, set_flags = function() end,
			set_range = function() end, set_ignore_object = function() end, query = function() return true end, get_distance = function() return dist end } end
		ini_sys.r_float_ex = function(_, sec, k, def)
			if k == "bullet_speed" then return 1350 elseif k == "air_resistance_k" then return 1 elseif k == "gravity_const" then return 9.81 end
			return def
		end
		local B = zm_f11_ballistics
		B.set_environment({ wind_speed = wind, wind_dir_deg = from, temp_c = 2, pressure_hpa = 1025, humidity = 0.4 })
		B.capture_weather()
		B.set_device_state({ prog_range_m = dist })
		local pt, prof = B.solve_programmed_target()
		eq(prof.mv, 1350) ; eq(prof.air_k, 1) ; ok(not pt.oor)
		-- dial the device's answer, aim straight at the target, fire
		local up = F.solve_zero_pitch(prof.zero_m, 1350, 9.81, 1) + pt.elev_mil / 1000
		local d, v, k = B.adjust_shot(F.pitch_dir({ x = 0, y = 0, z = 1 }, up), 1350, 1, prof.zero_m, 9.81, pt.wind1_mil, { x = 0, y = 0, z = 0 })
		local x, y = fly(d, v, k, dist)
		ok(math.abs(x) < 0.02 * dist / 100, "side miss " .. x .. " m at " .. dist)
		ok(math.abs(y) < 0.02 * dist / 100, "height miss " .. y .. " m at " .. dist)
	end
	done()
end)

test("f11 wind is the game's own wind; grass leans away from where it comes from", function()
	setup({ inv = { zm_kestrel = true }, held = "zm_kestrel" })
	weather = { get_value_numric = function(k) return k == "wind_velocity" and 500 or math.rad(90) end }
	for _ = 1, 25 do H.clock = H.clock + 1000 ; H.fire("actor_on_update") end
	local e = zm_f11_ballistics.get_environment()
	eq(math.floor(e.wind_avg * 10 + 0.5), 70) ; eq(math.floor(e.wind_dir_deg + 0.5), 270)
	ok(e.wind_speed >= e.wind_avg * 0.79 and e.wind_speed <= e.wind_gust * 1.001, "live wind between lull and gust")
	local ds = zm_f11_ballistics.get_device_state()
	zm_f11_ballistics.solve_programmed_target()
	eq(ds.prog_wind_speed, 7) ; eq(ds.prog_wind_clock, 9, "from the left when looking north")
	weather = nil
	done()
end)

test("f11 auto setup: live until edited, manual values stay, capture returns to auto; survives a save", function()
	setup({ inv = { zm_kestrel = true }, held = "zm_kestrel" })
	H.load_script("zm_f11_lcd") ; H.load_script("zm_f11_interactive_ui")
	local B = zm_f11_ballistics
	local ds = B.get_device_state()
	B.set_environment({ wind_speed = 6, wind_dir_deg = 90 }) ; B.capture_weather()
	local K = zm_f11_interactive_ui.model("kestrel")
	eq(ds.prog_wind_speed, 6) ; eq(ds.prog_wind_clock, 3) ; ok(K.lcd_body.text:find("Wind.", 1, true))
	K.sel_row = 3 ; K:OnRight() ; eq(ds.prog_wind_speed, 6.5) ; eq(ds.wind_auto, false) ; ok(K.lcd_body.text:find("Wind*", 1, true))
	B.set_environment({ wind_speed = 2 }) ; K:Refresh() ; eq(ds.prog_wind_speed, 6.5, "own value stays")
	local blob = {} ; B.zm_feature.save(blob) ; B.zm_feature.load({}) ; eq(ds.wind_auto, true, "new game starts on auto")
	B.zm_feature.load(blob) ; eq(ds.wind_auto, false) ; eq(ds.prog_wind_speed, 6.5)
	K:OnCapture() ; eq(ds.prog_wind_speed, 2) ; eq(ds.wind_auto, true)
	-- Nomad air values never touch the weather
	local N = zm_f11_interactive_ui.model("nomad")
	ds.nomad_tab, N.sel_row = 2, 1
	local t0 = B.get_environment().temp_c ; B.capture_weather()
	N:OnRight() ; eq(B.get_environment().temp_c, t0) ; eq(B.get_device_atmos().temp_c, t0 + 1)
	N:OnSyncKestrel() ; eq(B.get_device_atmos().temp_c, t0)
	-- range card row = main screen at the same range
	local a = B.solve_programmed_target() ; local b = B.solve_programmed_target(nil, nil, ds.prog_range_m)
	eq(a.elev_mil, b.elev_mil)
	done()
end)

test("f11 weapon stays recognised after it is put away for programming", function()
	setup()
	local function gun(id, sec) return { id = function() return id end, section = function() return sec end } end
	local slots = { [2] = gun(11, "wpn_svd"), [3] = gun(12, "wpn_m24") }
	local hand = slots[3]
	db.actor.active_item = function() return hand end
	db.actor.item_in_slot = function(_, n) return slots[n] end
	local B = zm_f11_ballistics
	eq(B.detect_weapon_profile().section, "wpn_m24") ; hand = nil
	eq(B.detect_weapon_profile().section, "wpn_m24", "not the first slot")
	eq(B.apply_solution_to_turrets(B.solve_programmed_target()), false, "nothing to dial, not reported as dialed")
	slots[3] = nil ; eq(B.detect_weapon_profile().section, "wpn_svd", "sold or dropped")
	done()
end)

test("f05 re-fired bullet leaves at the weapon's real speed; measured speed reaches the device", function()
	setup()
	local F = H.load_script("zm_f05_zeroing") ; F.on_game_start()
	local w = { id = function() return 5 end, section = function() return "wpn_m24" end, GetFireDistance = function(s) return s.d or 1500 end,
		SetFireDistance = function(s, d) s.d = d end, GetScopeStatus = function() return 1 end, IsZoomed = function() return true end }
	db.actor.active_item = function() return w end
	H.objects[5] = w ; local old = level.object_by_id ; level.object_by_id = function(id) return H.objects[id] end
	ini_sys.r_float_ex = function(_, sec, k, def)
		if sec == "ammo_x" and k == "k_bullet_speed" then return 1.5 elseif k == "bullet_speed" then return 845 elseif k == "air_resistance_k" then return 1 end
		return def
	end
	ini_sys.r_string_ex = function(_, sec, k) return k == "ammo_class" and "ammo_x" or nil end
	local real
	level.add_bullet = function(t) real = t.speed * 1.5
		H.fire("bullet_on_init", { parent_id = 0, weapon_id = 5, bullet_id = 2, section = "ammo_x", speed = real, position = t.pos, direction = t.dir }) end
	H.fire("actor_on_weapon_zoom_in", w)
	H.fire("bullet_on_init", { parent_id = 0, weapon_id = 5, bullet_id = 1, section = "ammo_x", speed = 1290, position = { x = 0, y = 0, z = 0 }, direction = { x = 0, y = 0, z = 1 } })
	ok(math.abs(real - 1290) < 60, "about 1290, was 1935: " .. real)
	eq(F.get_chrono(5, "ammo_x"), 1290) ; eq(zm_f11_ballistics.detect_weapon_profile().mv, 1290)
	local blob = {} ; F.zm_feature.save(blob) ; F.zm_feature.load({}) ; eq(F.get_chrono(5, "ammo_x"), nil)
	F.zm_feature.load(blob) ; eq(F.get_chrono(5, "ammo_x"), 1290, "measured speed is saved")
	-- drag check from an impact 255 m away
	H.fire("bullet_on_impact", { parent_id = 0, bullet_id = 2, section = "ammo_x", speed = real - 255 * 1, distance = 255 * (1 - 255 / real / 2), position = { x = 0, y = 0, z = 255 } })
	ok(math.abs(F.get_air_k("ammo_x") - 1) < 0.06)
	level.add_bullet, level.object_by_id = nil, old
	done()
end)

-- A scoped rifle whose shots are flown like the engine does; returns fire(dist) -> height and side miss in m.
local function range_day(o)
	o = o or {}
	setup({ inv = o.inv or { zm_kestrel = true, zm_ballistic_calc = true }, held = o.held, zoomed = true })
	local F = H.load_script("zm_f05_zeroing") ; F.on_game_start()
	local w = { id = function() return o.id or 5 end, section = function() return "wpn_m24" end, GetFireDistance = function(s) return s.d or 1500 end,
		SetFireDistance = function(s, d) s.d = d end, GetScopeStatus = function() return 1 end, IsScopeAttached = function() return true end,
		IsZoomed = function() return true end, condition = function() return o.cond or 1 end }
	db.actor.active_item = function() return w end
	H.objects[o.id or 5] = w ; local old = level.object_by_id ; level.object_by_id = function(id) return H.objects[id] end
	ini_sys.r_float_ex = function(_, sec, k, def)
		if k == "bullet_speed" then return 830 elseif k == "air_resistance_k" then return 0.3 elseif k == "gravity_const" then return 9.81 end
		return def
	end
	ini_sys.r_string_ex = function(_, sec, k) return k == "ammo_class" and "ammo_x" or nil end
	F.can_dial = function() return true end
	local B, dist, out = zm_f11_ballistics, 300, nil
	ray_pick = function() return { set_position = function() end, set_direction = function() end, set_flags = function() end,
		set_range = function() end, set_ignore_object = function() end, query = function() return true end, get_distance = function() return dist end } end
	level.add_bullet = function(t) out = { dir = t.dir, v = t.speed } end
	local n = 0
	local function fire(m)
		dist, n = m, n + 1
		H.fire("actor_on_weapon_zoom_in", w)
		H.fire("bullet_on_init", { parent_id = 0, weapon_id = o.id or 5, bullet_id = n, section = "ammo_x", speed = 830, position = { x = 0, y = 1.6, z = 0 }, direction = { x = 0, y = 0, z = 1 } })
		local h = math.sqrt(out.dir.x ^ 2 + out.dir.z ^ 2) ; local v = out.v
		local t = (v - math.sqrt(v * v - 2 * v * 0.3 * m)) / (v * 0.3)
		local x, y = out.dir.x / h * m, out.dir.y / h * m - 9.81 * t * t / 2
		H.fire("bullet_on_impact", { parent_id = 0, bullet_id = 100 + n, position = { x = x, y = 1.6 + y, z = m } })
		return y, x
	end
	return B, F, fire, w, function() level.add_bullet, level.object_by_id = nil, old ; done() end
end

test("f11 no device knows the weather by itself: a reading needs the Kestrel in your hand and gets old", function()
	setup({ inv = { zm_kestrel = true, zm_ballistic_calc = true } })
	local B = zm_f11_ballistics
	B.set_environment({ wind_speed = 7, wind_dir_deg = 90, temp_c = -5 })
	for _ = 1, 25 do H.clock = H.clock + 100 ; H.fire("actor_on_update") end
	eq(B.get_reading(), nil) ; eq(B.read_kestrel(), nil) ; eq(B.solve_programmed_target().wind_mil, 0) ; eq(B.get_device_atmos().temp_c, 15)
	db.actor.active_detector = function() return { section = function() return "zm_kestrel" end } end
	B.set_environment({ wind_speed = 7, wind_dir_deg = 90 }) ; ok(B.capture_weather()) ; eq(B.reading_age(), "now")
	ok(B.solve_programmed_target().wind_mil > 0.1)
	db.actor.active_detector = nil
	B.set_environment({ wind_speed = 1, wind_dir_deg = 0 }) ; H.clock = H.clock + 125000
	eq(B.reading_age(), "2m") ; eq(B.get_device_atmos().wind_avg, 7, "old reading stays")
	local blob = {} ; B.zm_feature.save(blob) ; B.zm_feature.load({}) ; eq(B.get_reading(), nil)
	H.clock = H.clock + 5000 ; B.zm_feature.load(blob) ; eq(B.get_reading().wind_avg, 7) ; eq(B.reading_age(), "2m")
	B.zm_feature.load({ device = { kestrel_mode = 6 } }) ; eq(B.get_device_state().kestrel_mode, 1, "page that is gone")
	done()
end)

test("f11 Nomad learns a worn rifle from one seen impact and then hits; without it the shot is low", function()
	local B, F, fire, w, finish = range_day({ id = 11, cond = 0.3 })
	B.set_environment({ wind_speed = 0, wind_dir_deg = 0, temp_c = 15, pressure_hpa = 1013, humidity = 0.55 }) ; B.capture_weather()
	local f = B.rifle_factor(11, 0.3) ; ok(f < 0.96, "slow: " .. f)
	ok(math.abs(fire(100)) < 0.01, "100 m zero is exact")
	local function aim(m, book)
		B.set_device_state({ prog_range_m = m }) ; local pt = B.solve_programmed_target(nil, nil, nil, book)
		local e, x = F.get_turret(11) ; F.dial_turret(w, pt.elev_mil - e, pt.wind1_mil - x, true)
		return fire(m)
	end
	local before = aim(400) ; ok(before < -0.08, "low without truing: " .. before)
	local ds = B.get_device_state() ; ok(ds.true_splash) ; eq(ds.true_obs_range_m, 400)
	local obs = ds.true_obs_elev_mil ; H.fire("bullet_on_impact", { parent_id = 0, bullet_id = 900, position = { x = 0, y = -3, z = 480 } })
	eq(ds.true_obs_elev_mil, obs, "a ricochet teaches nothing")
	local mv = B.calibrate_mv(ds.true_obs_range_m, ds.true_obs_elev_mil)
	ok(math.abs(mv / (830 * f) - 1) < 0.01, "learned " .. mv .. " real " .. 830 * f)
	B.set_weapon_truing(11, { mv = mv })
	for _, m in ipairs({ 200, 300, 400, 500 }) do ok(math.abs(aim(m)) < 0.05, "trued at " .. m .. ": " .. aim(m)) end
	ok(aim(400, true) < -0.08, "the Kestrel's book solution still misses low")
	F.set_zero(11, 300) ; ok(math.abs(aim(400)) < 0.05, "also with the zero at 300: " .. aim(400))
	finish()
end)

test("f11 rifles differ, wear slows them, the option turns it off", function()
	setup()
	local B, lo, hi = zm_f11_ballistics, 9, 0
	for id = 1, 400 do local f = B.rifle_factor(id, 1) ; lo, hi = math.min(lo, f), math.max(hi, f) end
	ok(lo >= 0.96 and lo < 0.965 and hi <= 1.04 and hi > 1.035) ; ok(math.abs(B.rifle_factor(7, 1) - B.rifle_factor(7, 0) - 0.12) < 1e-9)
	setup({ mcm = { ["zm/f11/rifle_speed"] = false } }) ; eq(zm_f11_ballistics.rifle_factor(7, 0), 1)
	done()
end)

test("f11 two pings of a walking target give its speed and the lead", function()
	setup({ inv = { zm_ballistic_calc = true } })
	local B = zm_f11_ballistics ; local ds = B.get_device_state()
	local function ping(az, d, src) zm_core.emit("f06_range_called", { dist_m = d, azim_deg = az, incl_deg = 0, source = src or "rangefinder_pro" }) end
	ping(359.8, 300) ; eq(ds.prog_target_ms, 0)
	H.clock = H.clock + 2000 ; ping(0.4, 302)        -- 0.6 degrees in 2 s at 300 m, over north
	ok(ds.prog_target_ms > 1.4 and ds.prog_target_ms < 1.8, ds.prog_target_ms) ; ok(B.get_last_solution().lead_mil > 1)
	H.clock = H.clock + 2000 ; ping(0.4, 302) ; eq(ds.prog_target_ms, 0, "stands still")
	H.clock = H.clock + 2000 ; ping(40, 180) ; eq(ds.prog_target_ms, 0, "another target")
	H.clock = H.clock + 2000 ; ping(39, 180, "spotter") ; eq(ds.prog_target_ms, 0, "no speed from an estimate")
	done()
end)

test("f11 the dial asks for what the devices work out; they turn nothing themselves", function()
	local B, F, fire, w, finish = range_day()
	eq(B.get_needed(5), nil, "no target yet")
	zm_core.emit("f06_range_called", { dist_m = 400, azim_deg = 0, incl_deg = 0, source = "rangefinder_pro" })
	local e = B.get_needed(5) ; ok(e > 1.5 and e < 3.5, e) ; eq(B.get_needed(9), nil, "another rifle")
	eq(B.apply_solution_to_turrets(B.solve_programmed_target()), false) ; eq((F.get_turret(5)), 0)
	db.actor.object = function() return nil end ; eq(B.get_needed(5), nil, "no device")
	finish()
end)

-- In the engine these are luabind classes/instances: type() is "userdata", so a check
-- for "table"/"function" silently switches the code behind it off (stubs here are tables).
test("scripts never check engine classes for a plain Lua type", function()
	for _, f in ipairs({ "zm_core", "zm_f01_downed", "zm_f02_triage", "zm_f02_ui", "zm_f02_wounds", "zm_f03_medics", "zm_f04_drag", "zm_f05_zeroing",
		"zm_f06_rangefinding", "zm_f06_vector21_ui", "zm_f07_callouts", "zm_f08_suppression", "zm_f09_iff", "zm_f10_injuries", "zm_f11_ballistics",
		"zm_f11_interactive_ui", "zm_f11_kestrel_ui", "zm_f11_calc_ui", "zm_f11_finger", "zm_f11_program", "zm_f11_carry", "zm_f12_weapons", "zm_f13_hearing" }) do
		local h = assert(io.open("00_Core/gamedata/scripts/" .. f .. ".script", "rb"))
		local s = h:read("*a") ; h:close()
		for _, n in ipairs({ "ini_sys", "rq_target", "ray_pick", "vector", "sound_object", "game_object", "hit", "script_light", "fcolor", "DIK_keys", "ui_events", "key_bindings" }) do
			ok(not s:find("type%(" .. n .. "%) [=~]= \"[tf]"), f .. " checks type(" .. n .. ")")
		end
	end
end)

test("f11 real firmware systems: Target Card A-J, W1/W2, AeroJump, Mach, Cal MV/DSF & Vector P2P", function()
	setup({ inv = { zm_kestrel = true, zm_ballistic_calc = true } })
	-- Target Card A-J slots store independent ranges & solutions
	zm_f11_ballistics.set_active_target_slot(1)
	zm_f11_ballistics.set_device_state({ prog_range_m = 400, prog_wind_speed = 3.0, prog_wind2_speed = 5.0 })
	zm_f11_ballistics.set_active_target_slot(2)
	zm_f11_ballistics.set_device_state({ prog_range_m = 900, prog_wind_speed = 4.0, prog_wind2_speed = 6.5 })
	eq(zm_f11_ballistics.get_target_slot(1).range_m, 400)
	eq(zm_f11_ballistics.get_target_slot(2).range_m, 900)

	local pt = zm_f11_ballistics.solve_programmed_target()
	ok(pt.wind1_mil and pt.wind2_mil and math.abs(pt.wind2_mil) > math.abs(pt.wind1_mil), "W2 gust bracket > W1 base")
	ok(pt.aero_jump_mil ~= 0, "Aerodynamic jump computed for crosswind")
	ok(pt.mach and pt.mach > 0 and pt.energy_j > 0, "Mach and kinetic energy computed")

	-- Cal MV & Cal DSF truing solvers converge cleanly
	local cal_mv = zm_f11_ballistics.calibrate_mv(700, 6.0)
	ok(cal_mv > 400 and cal_mv < 1400, "Cal MV produces valid calibrated velocity")
	local cal_dsf = zm_f11_ballistics.calibrate_dsf(900, 10.5)
	ok(cal_dsf >= 0.75 and cal_dsf <= 1.35, "Cal DSF produces bounded transonic factor")

	-- Vector 21 P2P 3D distance & bearing
	local p2p = zm_f11_ballistics.compute_vector21_p2p({ x = 0, y = 10, z = 0 }, { x = 300, y = 40, z = 400 })
	eq(math.floor(p2p.horiz_m + 0.5), 500)
	eq(math.floor(p2p.delta_h + 0.5), 30)
	ok(p2p.azim_deg > 35 and p2p.azim_deg < 38, "P2P azimuth ~36.9 deg")
	done()
end)

-- ---------------------------------------------------------------------------
-- F11 device programming on the held device (zm_f11_program) + 3D LCD text
-- ---------------------------------------------------------------------------
local function prog_setup(o)
	o = o or {}
	setup()
	local keys = DIK_keys
	keys.DIK_H, keys.DIK_W, keys.DIK_S, keys.DIK_ESCAPE, keys.DIK_SPACE, keys.DIK_1 = 35, 17, 31, 1, 57, 2
	H.load_script("zm_f11_lcd")
	H.load_script("zm_f11_interactive_ui")
	local P = H.load_script("zm_f11_program")
	P.on_game_start()
	local fx = { input = false, steady = false, closed_menus = 0, drawn = 0, msgs = {} }
	local function item(id, sec) return { id = function() return id end, section = function() return sec end } end
	fx.slot = o.slot ~= false and item(70, o.sec or "zm_kestrel") or nil
	fx.held = o.held
	P.E.slot_item = function() return fx.slot end
	P.E.held_section = function() return fx.held end
	P.E.close_menus = function() fx.closed_menus = fx.closed_menus + 1 end
	P.E.draw = function() fx.drawn = fx.drawn + 1 end
	P.E.input = function(on) fx.input = on end
	P.E.steady = function(on) fx.steady = on end
	P.E.msg = function(id) fx.msgs[#fx.msgs + 1] = id end
	P.E.sound = function() end
	return P, fx, item
end

local function tickp(ms) H.clock = H.clock + (ms or 150) ; H.fire("actor_on_update") end

test("f11 lcd: lines are clipped and padded to the grid; glyph ids per ascii code", function()
	setup()
	local L = H.load_script("zm_f11_lcd")
	local f = L.fit({ "ABCDEFG", "x" }, 3, 4)
	eq(f[1], "ABCD") ; eq(f[2], "x   ") ; eq(f[3], "    ")
	eq(L.glyph("ink", "A"), "zm_lcd_ink_65")
	eq(L.glyph("lit", " "), nil)
	eq(L.glyph("ink", "\200"), "zm_lcd_ink_63")
	local s = L.split("a\\nbb\\n")
	eq(#s, 3) ; eq(s[1], "a") ; eq(s[2], "bb") ; eq(s[3], "")
	done()
end)

test("f11 program: only the item in the detector slot can be programmed", function()
	local P, fx, item = prog_setup({ held = "zm_kestrel" })
	ok(P.can_program(item(70, "zm_kestrel")), "equipped one")
	ok(not P.can_program(item(71, "zm_kestrel")), "spare in backpack")
	ok(not P.can_program(item(70, "wpn_svd")), "not a device")
	eq(zm_f11_interactive_ui.menu_kestrel_prog(item(71, "zm_kestrel")), nil, "no Program entry in backpack")
	ok(zm_f11_interactive_ui.menu_kestrel_prog(item(70, "zm_kestrel")) ~= nil, "Program entry when equipped")
	eq(zm_f11_interactive_ui.menu_nomad_prog(item(70, "zm_kestrel")), nil, "wrong device label")
	done()
end)

test("f11 program: not equipped -> refuses with a message, nothing opens", function()
	local P, fx = prog_setup({ slot = false })
	ok(not P.open(), "refused")
	ok(not P.is_open())
	eq(fx.msgs[1], "st_zm_f11_prog_equip")
	eq(fx.input, false) ; eq(fx.closed_menus, 0)
	done()
end)

test("f11 program: held device -> closes menus, takes input, steadies the HUD", function()
	local P, fx = prog_setup({ held = "zm_kestrel" })
	ok(P.open())
	ok(P.is_active())
	eq(fx.closed_menus, 1) ; eq(fx.input, true) ; eq(fx.steady, true)
	eq(fx.drawn, 0, "already in hand")
	ok(P.toggle() == true and not P.is_open(), "program key exits")
	eq(fx.input, false) ; eq(fx.steady, false)
	done()
end)

test("f11 program: holstered device is drawn first, then programming starts", function()
	local P, fx = prog_setup({ held = nil })
	ok(P.open())
	eq(fx.drawn, 1) ; eq(fx.closed_menus, 1)
	ok(not P.is_active(), "waits for the draw")
	eq(fx.input, false)
	fx.held = "zm_kestrel" ; tickp()
	ok(P.is_active()) ; eq(fx.input, true)
	done()
end)

test("f11 program: draw that never happens times out cleanly", function()
	local P, fx = prog_setup({ held = nil })
	ok(P.open())
	for _ = 1, 45 do tickp() end
	ok(not P.is_open()) ; eq(fx.input, false)
	ok(fx.drawn >= 5, "draw is retried: " .. fx.drawn)
	done()
end)

test("f11 program: holstering or unequipping ends programming", function()
	local P, fx = prog_setup({ held = "zm_kestrel" })
	ok(P.open()) ; fx.held = nil ; tickp()
	ok(not P.is_open(), "holstered") ; eq(fx.input, false) ; eq(fx.steady, false)
	fx.held = "zm_kestrel"
	ok(P.open()) ; fx.slot = nil ; tickp()
	ok(not P.is_open(), "unequipped")
	done()
end)

test("f11 program: keys drive the device model; Esc exits", function()
	local P, fx = prog_setup({ held = "zm_kestrel" })
	ok(P.open())
	local m = zm_f11_interactive_ui.model("kestrel")
	local calls = {}
	m.OnDown = function() calls[#calls + 1] = "down" end
	m.OnGear = function() calls[#calls + 1] = "gear" end
	ok(P.handle_key(31)) ; ok(P.handle_key(2))
	eq(calls[1], "down") ; eq(calls[2], "gear")
	ok(not P.handle_key(999), "unmapped key ignored")
	ok(P.handle_key(1)) ; ok(not P.is_open(), "Esc exits")
	done()
end)

test("f11 screens: Kestrel and Nomad models produce screen lines", function()
	prog_setup({ held = "zm_kestrel" })
	local k = zm_f11_interactive_ui.screen_lines("kestrel")
	ok(#k >= 5, "kestrel lines: " .. #k)
	ok(k[1]:find("E ") ~= nil, "main screen header shows elevation: " .. tostring(k[1]))
	local n = zm_f11_interactive_ui.screen_lines("nomad")
	ok(#n >= 10, "nomad lines: " .. #n)
	ok(n[1]:find("%[Tgt%]") ~= nil, "tab bar marks the open tab: " .. tostring(n[1]))
	for _, l in ipairs(n) do ok(#l <= 28, "nomad line fits 28 cols: " .. l) end
	for _, l in ipairs(k) do ok(#l <= 22, "kestrel line fits 22 cols: " .. l) end
	done()
end)

test("f11 program: close-up pose plays on the left hand only and stops on exit", function()
	setup()
	local P = H.load_script("zm_f11_program")
	local calls = {}
	game.play_hud_motion = function(...) calls[#calls + 1] = { ... } end
	game.stop_hud_motion = function() calls[#calls + 1] = "stop" end
	P.E.steady(true, "zm_ballistic_calc")
	eq(calls[1][1], 1, "left hand")
	eq(calls[1][2], "zm_ballistic_calc_prog_hud") ; eq(calls[1][3], "anm_prog")
	P.E.steady(false)
	eq(calls[2], "stop")
	-- both pose sections exist and must not carry an item_visual (it would add a second device)
	local f = io.open("00_Core/gamedata/configs/mod_system_zm_f11.ltx", "r")
	if f then
		local s = f:read("*a") ; f:close()
		for _, sec in ipairs({ "zm_kestrel", "zm_ballistic_calc" }) do
			local a = s:find("[" .. sec .. "_prog_hud]", 1, true)
			ok(a, sec .. " pose section")
			local b = s:find("\n[", a + 1, true) or #s
			ok(not s:sub(a, b):find("item_visual%s*="), sec .. " pose has no item_visual")
		end
	end
	done()
end)

-- ---------------------------------------------------------------------------
-- F11 finger control (zm_f11_finger)
-- ---------------------------------------------------------------------------
local function v3(x, y, z) return { x = x, y = y, z = z } end

local function finger_setup(o)
	o = o or {}
	local P, fx = prog_setup({ held = "zm_kestrel", sec = o.sec })
	fx.held = o.sec or "zm_kestrel"
	DIK_keys.MOUSE_1 = 337
	local F = H.load_script("zm_f11_finger")
	F.on_game_start()
	fx.weapon, fx.mouse, fx.seeks, fx.slots, fx.fired = o.weapon, { 0, 0 }, {}, {}, {}
	F.E.available = function() return o.available ~= false end
	F.E.weapon = function() return fx.weapon end
	F.E.slot = function() return 2 end
	F.E.activate_slot = function(n) fx.slots[#fx.slots + 1] = n end
	F.E.play = function(sec) fx.play = sec end
	F.E.stop = function() fx.play = nil end
	F.E.seek = function(t) fx.seek = t ; fx.seeks[#fx.seeks + 1] = t end
	F.E.ik_enabled = function() return false end
	F.E.set_ik = function(on) fx.ik = on end
	F.E.mouse_delta = function() local m = fx.mouse ; fx.mouse = { 0, 0 } ; return m[1], m[2] end
	local m = zm_f11_interactive_ui.model(o.model or "kestrel")
	for _, n in ipairs({ "OnGear", "OnDown", "OnEnter", "OnUp" }) do m[n] = function() fx.fired[#fx.fired + 1] = n end end
	return P, fx, F
end
local function run(ms) for _ = 1, math.ceil(ms / 16) do tickp(16) end end

test("f11 finger: hand rises, mouse moves it to a key, a click pushes and fires once", function()
	local P, fx, F = finger_setup()
	ok(P.open()) ; ok(P.is_active())
	eq(fx.play, "zm_kestrel") ; eq(fx.steady, false, "no left-hand-only pose") ; eq(fx.ik, true)
	eq(fx.msgs[1], "st_zm_f11_prog_hint_finger")
	run(500)
	fx.mouse = { -122, -135 } ; run(400)
	local k = F.hovered() ; ok(k and k.act == "b1", "over the gear key")
	ok(P.handle_key(337)) ; eq(#fx.fired, 0, "nothing before the key is down")
	run(200) ; eq(#fx.fired, 1) ; eq(fx.fired[1], "OnGear")
	run(500) ; eq(#fx.fired, 1, "holding does not repeat")
	P.handle_release(337) ; run(200)
	local _, _, q = F.position() ; eq(q, 0, "finger lifted")
	done()
end)

test("f11 finger: a click shorter than the press still fires; bare plastic does nothing", function()
	local P, fx, F = finger_setup()
	P.open() ; run(500)
	P.handle_key(337) ; P.handle_release(337) ; run(300)
	eq(#fx.fired, 1) ; eq(fx.fired[1], "OnEnter")
	fx.mouse = { 60, -60 } ; run(400)
	eq(F.key_at("zm_kestrel", 8.6, -9.4 + 1.6), nil)
	F.DATA.zm_kestrel.keys = {} ; P.handle_key(337) ; run(200) ; P.handle_release(337) ; run(200)
	eq(#fx.fired, 1)
	done()
end)

test("f11 finger: keyboard acts at once and the finger follows without firing again", function()
	local P, fx, F = finger_setup()
	P.open() ; run(500)
	P.handle_key(31) ; eq(fx.fired[1], "OnDown", "immediate")
	local deep = 0
	for _ = 1, 40 do tickp(16) ; local _, _, q = F.position() ; deep = math.max(deep, q) end
	eq(deep, 1, "finger taps the key") ; eq(#fx.fired, 1)
	local x, y = F.position() ; ok(math.abs(y + 25) < 0.5 and math.abs(x) < 0.5, "at the down key")
	done()
end)

test("f11 finger: every key is reachable and maps to a device action; sweep stays inside the motion", function()
	local P, fx, F = finger_setup()
	local d = F.DATA.zm_kestrel ; local n = 0
	for _, k in ipairs(d.keys) do
		n = n + 1
		ok(P.DISPATCH.kestrel[k.act], k.act)
		ok(k.x > d.min[1] and k.x < d.max[1] and k.y > d.min[2] and k.y < d.max[2], k.act .. " in reach")
		eq(F.key_at("zm_kestrel", k.x, k.y).act, k.act)
	end
	eq(n, 10)
	local last = d.intro + d.nx * d.ny * d.nq - 1
	for _, x in ipairs({ -99, 0, 99 }) do for _, y in ipairs({ -99, 0, 99 }) do for _, q in ipairs({ 0, 0.5, 1 }) do
		local f = F.sweep_time("zm_kestrel", x, y, q) * 30
		ok(f >= d.intro and f <= last, "frame " .. f)
	end end end
	-- the engine's own step (here 20 fps) must land on the wanted frame, inside the same row
	local want = F.sweep_time("zm_kestrel", 5, -15, 0)
	ok(math.abs(F.sweep_time("zm_kestrel", 5, -15, 0, 0.05) + 0.05 - want) < 1e-9, "lead compensated")
	eq(math.floor(F.sweep_time("zm_kestrel", -99, -15, 0, 0.1) * 30 + 1e-6), math.floor(F.sweep_time("zm_kestrel", -99, -15, 0) * 30 + 1e-6), "stays in its row")
	done()
end)

test("f11 finger: weapon is put away first and comes back on exit", function()
	local P, fx, F = finger_setup({ weapon = "rifle" })
	P.open() ; ok(not P.is_active(), "waits for the hand") ; eq(fx.slots[1], 0)
	fx.weapon = nil ; tickp() ; ok(P.is_active()) ; run(500)
	P.close("key") ; ok(fx.play, "hand lowers first") ; run(400)
	eq(fx.play, nil) ; eq(fx.ik, false) ; eq(fx.slots[2], 2, "rifle back")
	done()
end)

test("f11 finger: device is drawn only once the weapon is gone, then programming starts", function()
	local P, fx, F = finger_setup({ weapon = "rifle" })
	fx.held = nil
	P.open() ; tickp() ; eq(fx.drawn, 0, "hands still busy")
	fx.weapon = nil ; tickp() ; eq(fx.drawn, 1)
	tickp(600) ; eq(fx.drawn, 2, "asked again") ; fx.held = "zm_kestrel" ; tickp()
	ok(P.is_active()) ; eq(fx.play, "zm_kestrel")
	done()
end)

test("f11 finger: bare-hands item of Wearable Devices is not a weapon to restore", function()
	local P, fx, F = finger_setup({ weapon = "wd_emptyhands" })
	F.E.bare_hands = function() return fx.weapon == "wd_emptyhands" end
	P.open() ; eq(fx.slots[1], 0) ; fx.weapon = nil ; tickp() ; ok(P.is_active())
	run(500) ; P.close("key") ; run(400) ; eq(#fx.slots, 1, "nothing given back")
	done()
end)

test("f11 finger: falls back to the keyboard pose when it cannot run", function()
	local P, fx = finger_setup({ available = false })
	P.open() ; eq(fx.steady, true) ; eq(fx.play, nil) ; eq(fx.msgs[1], "st_zm_f11_prog_hint")
	P.close("key") ; eq(fx.steady, false)
	local P2, fx2 = finger_setup({ weapon = "stuck" })
	P2.open() ; for _ = 1, 20 do tickp() end
	ok(P2.is_active(), "programming still starts") ; eq(fx2.steady, true) ; eq(fx2.play, nil)
	done()
end)

test("f11 finger: Nomad keypad, every key pressed by the finger does its job", function()
	local P, fx, F = finger_setup({ sec = "zm_ballistic_calc", model = "nomad" })
	local m = zm_f11_interactive_ui.model("nomad")
	local d = F.DATA.zm_ballistic_calc
	eq(#d.keys, 22)
	for sec, g in pairs(F.DATA) do      -- device axes are unit length and square to each other
		local function dot(p, q) return p[1] * q[1] + p[2] * q[2] + p[3] * q[3] end
		ok(math.abs(dot(g.i, g.i) - 1) < 1e-4 and math.abs(dot(g.j, g.j) - 1) < 1e-4 and math.abs(dot(g.i, g.j)) < 1e-4, sec .. " frame")
		ok(#g.o == 3 and #g.tip == 3, sec .. " origin and fingertip")
	end
	P.open() ; eq(fx.play, "zm_ballistic_calc") ; run(500)
	local last = d.intro + d.nx * d.ny * d.nq - 1
	for _, k in ipairs(d.keys) do
		if k.act ~= "exit" then
			local fn = P.DISPATCH.nomad[k.act]
			ok(fn and type(m[fn]) == "function", "model has " .. k.act)
			local hits, orig = 0, rawget(m, fn)
			m[fn] = function() hits = hits + 1 end
			local x, y = F.position()
			fx.mouse = { (k.x - x) / 0.11, -(k.y - y) / 0.11 } ; run(500)
			local h = F.hovered() ; ok(h and h.x == k.x and h.y == k.y, "over " .. k.act)
			P.handle_key(337) ; run(150) ; P.handle_release(337) ; run(150)
			eq(hits, 1, k.act) ; m[fn] = orig
			local f = fx.seek * 30 ; ok(f >= d.intro - 1 and f <= last, "in motion")
		end
	end
	local x, y = F.position()
	fx.mouse = { (-23.5 - x) / 0.11, -(-24.2 - y) / 0.11 } ; run(500)
	P.handle_key(337) ; run(150)
	ok(not P.is_open(), "power key stops programming") ; ok(fx.play, "hand goes home and down")
	run(700) ; eq(fx.play, nil) ; ok(not F.is_running())
	done()
end)

test("f11 finger: Nomad quick range keys step the target range", function()
	local P, fx = finger_setup({ sec = "zm_ballistic_calc", model = "nomad" })
	P.open() ; local ds = zm_f11_ballistics.get_device_state()
	ds.prog_range_m = 500
	P.do_action("far_up") ; eq(ds.prog_range_m, 600)
	P.do_action("near_down") ; eq(ds.prog_range_m, 590)
	done()
end)

test("f11 finger: raw mouse counts move the finger and do not turn the view", function()
	local P, fx = prog_setup({ held = "zm_kestrel" })
	level_input = { on_mouse_move = function() end }
	local F = H.load_script("zm_f11_finger")
	F.on_game_start()
	local flags = { ret_value = false }
	H.fire("on_before_mouse_move", 50, 0, false, flags)
	eq(flags.ret_value, false, "view turns normally outside programming")
	F.E.available = function() return true end
	F.E.weapon = function() return nil end
	for _, n in ipairs({ "play", "stop", "seek", "set_ik", "ik_enabled", "activate_slot" }) do F.E[n] = function() end end
	P.open() ; run(500)
	local x0, y0 = F.position()
	for _ = 1, 10 do H.fire("on_before_mouse_move", 10, -8, false, flags) end
	eq(flags.ret_value, true)
	run(500)
	local x1, y1 = F.position()
	ok(math.abs((x1 - x0) - 100 * 0.4 * 0.11) < 0.05, "right") ; ok(math.abs((y1 - y0) - 80 * 0.4 * 0.11) < 0.05, "up")
	ok(P.is_active(), "still programming")
	level_input = nil
	done()
end)

-- ---------------------------------------------------------------------------
-- F11 device in the left hand, weapon in the right (zm_f11_carry)
-- ---------------------------------------------------------------------------
local KB = { kDETECTOR = 1, kWPN_FIRE = 2, kWPN_ZOOM = 3, kWPN_RELOAD = 4 }
local function carry_setup(o)
	local P, fx, F = finger_setup(o)
	key_bindings = H.enum and H.enum(KB) or KB
	local C = H.load_script("zm_f11_carry")
	C.on_game_start()
	local E = C.E
	fx.right, fx.kind, fx.ready, fx.cv = "weapon", "long", true, { ssfx_wpn_dof_1 = "(0.150000, 0.400000, 0.000000, 1.100000)", ssfx_wpn_dof_2 = "0.15" }
	fx.held, fx.lh, fx.move = nil, nil, "anm_idle"
	db.actor = db.actor or {}
	E.available = function() return true end
	E.slot_section = function() return fx.slot and fx.slot:section() end
	E.detector_section = function() return fx.held end
	E.right_hand = function() return fx.right, fx.kind end
	E.ready = function() return fx.ready end
	E.lowered = function() return false end
	E.lost = function() return fx.lost == true end
	E.play = function(sec, anm) fx.lh = anm ; fx.part = fx.taken and nil or 1 end
	E.stop = function() fx.lh, fx.part = nil, nil ; fx.stops = (fx.stops or 0) + 1 end
	E.part = function() return fx.other or fx.part end
	E.slot = function() return fx.act or 2 end
	E.switching = function() return fx.hidden == true end
	E.in_hand = function() return fx.right ~= "none" and not fx.hidden end
	-- like the engine: nothing is drawn while a hand motion plays
	E.activate_slot = function(n) if fx.part == nil then fx.slots[#fx.slots + 1] = n ; fx.right = "weapon" ; fx.weapon = "rifle" end end
	E.raise = function(v) fx.raised = v end
	E.unraise = function() fx.raised = nil end
	E.attach = function(sec) fx.att = sec ; return true end
	E.detach = function() fx.att = nil end
	E.move_anm = function() return fx.move end
	E.menu_open = function() return fx.menu == true end
	E.sound = function() end
	E.get_cvar = function(n) return fx.cv[n] end
	E.set_cvar = function(n, v) fx.cv[n] = v end
	P.E.held_section = function() return C.section() or fx.held end
	fx.key = function(b) local f = { ret_value = true } ; H.fire("on_before_key_press", 0, b, false, f) ; return f.ret_value end
	-- the finger empties the right hand and gives the weapon back
	F.E.activate_slot = function(n) if n == 0 then fx.slots[#fx.slots + 1] = n end
		if n == 0 then fx.weapon, fx.right = nil, "none" end end      -- giving it back is blocked by the motion
	return P, fx, F, C
end

test("f11 carry: detector key shows the device next to a rifle and hides it again", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	eq(fx.key(KB.kDETECTOR), false, "engine does not swap to the pistol")
	eq(fx.lh, "anm_show") ; eq(fx.att, nil) ; run(300) ; eq(fx.att, "zm_kestrel")
	eq(fx.raised, C.RAISED.long) ; eq(#fx.slots, 0, "rifle stays")
	run(1500) ; eq(fx.lh, "anm_idle") ; eq(C.held_section(), "zm_kestrel")
	fx.move = "anm_idle_sprint" ; run(50) ; eq(fx.lh, "anm_idle_sprint")
	fx.kind = "pistol" ; run(50) ; eq(fx.raised, C.RAISED.pistol, "changing weapon keeps it up")
	eq(fx.key(KB.kDETECTOR), false) ; eq(fx.lh, "anm_hide") ; eq(fx.raised, nil)
	run(1300) ; eq(fx.att, nil) ; eq(fx.lh, nil) ; eq(C.is_up(), false)
	done()
end)

test("f11 carry: empty hands, other devices and menus are left to the engine", function()
	local P, fx, F, C = carry_setup()
	fx.right = "none" ; eq(fx.key(KB.kDETECTOR), true)
	fx.right = "other" ; eq(fx.key(KB.kDETECTOR), true)
	fx.right = "weapon" ; fx.menu = true ; eq(fx.key(KB.kDETECTOR), true) ; fx.menu = nil
	fx.slot = nil ; eq(fx.key(KB.kDETECTOR), true)
	eq(fx.key(KB.kWPN_FIRE), true, "no device: fire works")
	done()
end)

test("f11 carry: aiming, reloading and two-handed items put it away; a taken-over hand drops it", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	local function up() C.show("zm_kestrel") ; run(1700) ; eq(C.is_up(), true) end
	up() ; eq(fx.key(KB.kWPN_ZOOM), true, "aim goes through") ; eq(C.is_up(), false) ; run(1300)
	up() ; eq(fx.key(KB.kWPN_RELOAD), true) ; eq(C.is_up(), false) ; run(1300)
	up() ; fx.right = "other" ; run(50) ; eq(C.is_up(), false) ; run(1300) ; fx.right = "weapon"
	up() ; fx.lost = true ; run(50) ; eq(fx.att, nil) ; eq(fx.raised, nil) ; fx.lost = nil
	up() ; fx.slot = nil ; run(1400) ; eq(fx.att, nil, "device left the slot")
	done()
end)

test("f11 carry: motion pauses for a weapon change and comes back; empty hand is out of view", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	C.show("zm_kestrel") ; run(1700) ; fx.stops = 0
	fx.hidden = true ; run(20) ; eq(fx.lh, nil, "engine may draw now")
	fx.hidden, fx.kind = false, "pistol" ; run(40) ; eq(fx.lh, "anm_idle") ; eq(fx.stops, 1) ; eq(fx.raised, C.RAISED.pistol)
	fx.right = "none" ; run(50) ; eq(fx.raised, C.RAISED.none) ; eq(C.is_up(), true)
	KB.kWPN_2 = 12 ; key_bindings.kWPN_2 = 12
	eq(fx.key(12), true, "slot key reaches the engine") ; eq(fx.lh, nil)
	fx.right = "weapon" ; run(40) ; eq(fx.lh, "anm_idle")
	fx.other = 2 ; run(20) ; eq(C.is_up(), false, "another animation wins") ; eq(fx.att, nil)
	done()
end)

test("f11 carry: waits for a busy weapon, gives up quietly", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	fx.ready = false ; eq(fx.key(KB.kDETECTOR), false) ; run(300) ; eq(C.is_up(), false)
	fx.ready = true ; run(100) ; eq(C.is_up(), true)
	C.close() ; fx.ready = false ; fx.key(KB.kDETECTOR) ; run(1200) ; fx.ready = true ; run(200) ; eq(C.is_up(), false)
	done()
end)

test("f11 carry: left click programs in place; rifle goes away and comes back, device stays", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	fx.key(KB.kDETECTOR) ; run(1700)
	eq(fx.key(KB.kWPN_FIRE), false, "no shot") ; ok(P.is_open())
	run(400) ; ok(P.is_active()) ; eq(fx.slots[1], 0) ; eq(fx.att, "zm_kestrel") ; eq(fx.raised, nil) ; eq(fx.drawn, 0, "no second device")
	run(600) ; P.handle_key(1) ; run(900)
	eq(P.is_open(), false) ; run(400) ; eq(fx.slots[2], 2, "rifle back") ; eq(C.is_up(), true) ; eq(fx.lh, "anm_idle") ; eq(fx.raised, C.RAISED.long)
	done()
end)

test("f11 carry: program key with only the rifle out brings the device up and puts it away after", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	P.open() ; run(500) ; ok(P.is_active()) ; eq(fx.att, "zm_kestrel")
	P.handle_key(1) ; run(1300) ; eq(fx.slots[2], 2) ; eq(fx.lh, "anm_hide") ; run(1200) ; eq(fx.att, nil)
	done()
end)

test("f11 carry: click also programs a device drawn as a detector; option turns it off", function()
	local P, fx, F, C = carry_setup()
	fx.right, fx.held = "none", "zm_kestrel"
	eq(fx.key(KB.kWPN_FIRE), false) ; ok(P.is_open()) ; P.close("key") ; run(1500)
	local cfg = zm_core.cfg ; zm_core.cfg = function(f, k) if k == "click_program" then return false end return cfg(f, k) end
	eq(fx.key(KB.kWPN_FIRE), true) ; eq(P.is_open(), false) ; zm_core.cfg = cfg
	done()
end)

test("f11 carry: near blur is off while the device is up and restored after", function()
	local P, fx, F, C = carry_setup({ weapon = "rifle" })
	run(200) ; eq(fx.cv.ssfx_wpn_dof_2, "0.15")
	C.show("zm_kestrel") ; run(200)
	eq(fx.cv.ssfx_wpn_dof_1, "(0,0,0,0)") ; eq(fx.cv.ssfx_wpn_dof_2, "0")
	fx.cv.ssfx_wpn_dof_1 = "(0.15,0.4,0.5,1.1)" ; run(200) ; eq(fx.cv.ssfx_wpn_dof_1, "(0,0,0,0)", "a menu fade cannot bring it back")
	C.hide() ; run(1500)
	eq(fx.cv.ssfx_wpn_dof_1, "(0.150000, 0.400000, 0.000000, 1.100000)") ; eq(fx.cv.ssfx_wpn_dof_2, "0.15")
	done()
end)

test("f11 finger: losing the device or dying drops the hand at once", function()
	local P, fx, F = finger_setup()
	P.open() ; run(500) ; fx.held = nil ; tickp()
	ok(not P.is_open()) ; eq(fx.play, nil) ; ok(not F.is_running()) ; eq(#fx.slots, 0)
	done()
end)

test("f11 finger: IK hook puts the fingertip exactly on target and keeps an older hook", function()
	local P, fx, F = finger_setup()
	local old_calls = 0
	_G.COnHudIKTarget = function() old_calls = old_calls + 1 end
	P.open() ; run(500)
	local d = F.DATA.zm_kestrel
	local X, Y = F.position()
	-- identity bones, fingertip 1 mm / -2 mm off target along the device axes
	local function at(ex, ey)
		local o = {}
		for a = 1, 3 do o[a] = d.o[a] + d.i[a] * (X + ex) / 1000 + d.j[a] * (Y + ey) / 1000 - d.tip[a] end
		return { i = v3(1, 0, 0), j = v3(0, 1, 0), k = v3(0, 0, 1), c = v3(o[1], o[2], o[3]) }
	end
	local got
	F.E.bone = function(id) return id == 29 and at(1, -2) or { c = v3(0, 0, 0) } end
	F.E.set_hand = function(m) got = m end
	_G.COnHudIKTarget()
	eq(old_calls, 1)
	for n, a in ipairs({ "x", "y", "z" }) do
		ok(math.abs(got.c[a] - (-d.i[n] + 2 * d.j[n]) / 1000) < 1e-6, a .. " shift")
	end
	_G.COnHudIKTarget = nil
	done()
end)
