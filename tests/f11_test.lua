-- Offline tests for F11 Precision Ballistics, Devices, DOPE, Spotter Splash & Resting.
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
		ui_st_zm_f11_name = "Ballistics & DOPE",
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
	}
	rawset(_G, "ini_sys", { r_float_ex = function(_, sec, k, def) return k == "bullet_speed" and 830 or def end })
	rawset(_G, "device", function()
		return {
			cam_pos = { x = 0, y = 1.6, z = 0 },
			cam_dir = opts.cam_dir or { x = 0, y = 0, z = 1 },
		}
	end)
	rawset(_G, "ray_pick", function()
		return { get_distance = function() return opts.ray_dist or 5 end }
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

test("f11 ballistics: wind drift, Coriolis, spin drift, Eotvos and DOPE table", function()
	setup()
	zm_f11_ballistics.set_environment({ wind_speed = 8, wind_dir_deg = 270, temp_c = 15, pressure_hpa = 1013 })
	local cross, head = zm_f11_ballistics.wind_components(0, 8, 270)
	ok(cross > 7.9 and math.abs(head) < 0.1, "west wind pushes northbound shot right")
	local pt_e = zm_f11_ballistics.solve_ballistic_point(800, 830, 19.62, 0.3, { azim_deg = 90, coriolis = true, spin = true, cross_right = 8 })
	local pt_w = zm_f11_ballistics.solve_ballistic_point(800, 830, 19.62, 0.3, { azim_deg = 270, coriolis = true, spin = true, cross_right = 8 })
	ok(pt_e.wind_drift_m > 0, "wind drifts bullet right")
	ok(pt_e.coriolis_m > 0 and pt_e.spin_m > 0, "Coriolis and spin drift right in Northern Hemisphere")
	ok(pt_e.drop_m < pt_w.drop_m, "Eotvos: shooting East drops slightly less than West")

	local dope = zm_f11_ballistics.compute_dope_table(830, 19.62, 0.3, 0, 0)
	eq(#dope, 10)
	eq(dope[1].range_m, 100)
	eq(dope[10].range_m, 1000)
	ok(dope[10].elev_mil > dope[1].elev_mil, "elevation grows with range")
	done()
end)

test("f11 devices: Kestrel and Ballistic Solver readouts & adjust_shot", function()
	setup({ inv = { zm_kestrel = true, zm_ballistic_calc = true } })
	zm_f11_ballistics.set_environment({ wind_speed = 6, wind_dir_deg = 90, temp_c = 5, pressure_hpa = 1020 })
	local kmsg = zm_f11_ballistics.read_kestrel()
	ok(kmsg and kmsg:find("6.0 m/s", 1, true), "Kestrel reports wind")
	local pt, smsg = zm_f11_ballistics.run_solver(500)
	ok(pt and pt.elev_mil > 0, "solver computes elevation")
	ok(smsg and smsg:find("500m", 1, true), "solver message shows range")

	local d2, s2, k2 = zm_f11_ballistics.adjust_shot({ x = 0, y = 0, z = 1 }, 830, 0.3, 500, 19.62, 0)
	ok(d2.x ~= 0, "wind/Coriolis deflects bullet laterally")
	ok(s2 < 830, "cold 5 C lowers muzzle speed slightly")
	ok(k2 > 0.3, "cold high-pressure increases drag")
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
		return def
	end
	ini_sys.r_string_ex = function(_, sec, k)
		if k == "ammo_class" then return "ammo_338_lapua" end
		if k == "inv_name_short" then return "SV-98 .338" end
		return nil
	end

	local prof = zm_f11_ballistics.detect_weapon_profile()
	eq(prof.wpn_id, 404)
	eq(prof.caliber, ".338 Lapua")
	ok(prof.suppressed, "suppressor detected")
	ok(prof.scoped and prof.bore_cm > 5.0, "scoped bore height")
	ok(prof.mv > 905, "suppressor velocity boost applied")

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
