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
	rawset(_G, "DIK_keys", { DIK_K = 37, DIK_J = 36, DIK_U = 22 })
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
