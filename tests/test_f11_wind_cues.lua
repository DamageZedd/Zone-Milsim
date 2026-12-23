-- Offline tests for F11 Visual Wind Cues & Scoped Mirage Drift (loaded by tests/run_tests.lua).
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
	rawset(_G, "DIK_keys", H.enum({ DIK_K = 37, DIK_J = 36, DIK_U = 22, DIK_H = 35 }))
	rawset(_G, "rq_target", { rqtBoth = 3 })
	rawset(_G, "axr_main", { weapon_is_zoomed = opts.zoomed == true })
	rawset(_G, "vector", function() return { set = function(_, x, y, z) return { x = x, y = y, z = z } end } end)
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	local strings = {
		ui_st_zm_f11_kestrel_msg = "Kestrel: %.1f m/s from %d o'clock (%d%% cross) | %.0f C | %.0f hPa",
	}
	rawset(_G, "game", { translate_string = function(id) return strings[id] or id end })

	local inv = opts.inv or {}
	local rifle = {
		id = function() return 404 end,
		section = function() return opts.wpn_sec or "wpn_svd" end,
		IsScopeAttached = function() return opts.scoped ~= false end,
		IsZoomed = function() return opts.zoomed == true end,
	}
	db.actor = {
		position = function() return { x = 0, y = 0, z = 0 } end,
		object = function(_, sec) return inv[sec] end,
		active_item = function() return opts.no_wpn and nil or rifle end,
	}
	rawset(_G, "ini_sys", { r_float_ex = function(_, sec, k, def) return k == "bullet_speed" and 830 or def end })
	rawset(_G, "device", function()
		return {
			cam_pos = { x = 0, y = 1.6, z = 0 },
			cam_dir = opts.cam_dir or { x = 0, y = 0, z = 1 },
		}
	end)
	rawset(_G, "ray_pick", function() local hit ; return { query = function() hit = true ; return true end, get_distance = function() return hit and (50) or 0 end } end)
	level.gravity = function() return 19.62 end
	level.get_weather = function() return "clear" end
	level.get_time_hours = function() return 12 end

	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f11_ballistics").on_game_start()
	H.fire("actor_on_first_update")
end

test("f11 visual wind cue Beaufort tiers across wind speeds", function()
	setup()
	local c0 = zm_f11_ballistics.get_visual_wind_cue(0.2, 90, 0)
	eq(c0.beaufort, 0)
	eq(c0.drift_dir, "none")
	eq(c0.mirage_angle_deg, 0)
	ok(c0.field_desc:lower():find("calm", 1, true), "calm desc")

	local c2 = zm_f11_ballistics.get_visual_wind_cue(2.2, 90, 0)
	eq(c2.beaufort, 2)
	ok(c2.field_desc:lower():find("leaves", 1, true), "leaves rustle desc")

	local c3 = zm_f11_ballistics.get_visual_wind_cue(4.0, 90, 0)
	eq(c3.beaufort, 3)
	ok(c3.field_desc:lower():find("grass", 1, true), "grass bends desc")

	local c4 = zm_f11_ballistics.get_visual_wind_cue(6.5, 90, 0)
	eq(c4.beaufort, 4)
	ok(c4.field_desc:lower():find("dust", 1, true), "dust lifts desc")

	local c6 = zm_f11_ballistics.get_visual_wind_cue(11.5, 90, 0)
	eq(c6.beaufort, 6)
	eq(c6.mirage_key, "ui_st_zm_f11_mirage_streak")
	ok(c6.field_desc:lower():find("strong", 1, true), "strong wind desc")
	done()
end)

test("f11 visual wind cue clock direction and left/right mirage drift relative to aim", function()
	setup()
	-- Looking North (0), wind FROM East (90) -> 3 o'clock, mirage drifts LEFT
	local right_to_left = zm_f11_ballistics.get_visual_wind_cue(4.5, 90, 0)
	eq(right_to_left.clock, 3)
	eq(right_to_left.drift_dir, "left")
	eq(right_to_left.wind_value, "full")
	ok(right_to_left.mirage_angle_deg >= 35 and right_to_left.mirage_angle_deg <= 45, "mirage angle ~40 deg")
	ok(right_to_left.mirage_desc:find("left", 1, true), "mirage drifts left")

	-- Looking North (0), wind FROM West (270) -> 9 o'clock, mirage drifts RIGHT
	local left_to_right = zm_f11_ballistics.get_visual_wind_cue(4.5, 270, 0)
	eq(left_to_right.clock, 9)
	eq(left_to_right.drift_dir, "right")
	ok(left_to_right.mirage_desc:find("right", 1, true), "mirage drifts right")

	-- Looking East (90), wind FROM North (0) -> 9 o'clock, mirage drifts RIGHT
	local facing_east = zm_f11_ballistics.get_visual_wind_cue(4.5, 0, 90)
	eq(facing_east.clock, 9)
	eq(facing_east.drift_dir, "right")

	-- Headwind: looking North (0), wind FROM North (0) -> 12 o'clock vertical boil
	local headwind = zm_f11_ballistics.get_visual_wind_cue(5.0, 0, 0)
	eq(headwind.clock, 12)
	eq(headwind.drift_dir, "none")
	eq(headwind.wind_value, "zero")
	eq(headwind.mirage_key, "ui_st_zm_f11_mirage_boil")
	done()
end)

test("f11 scoped mirage cue triggers on zoom-in with cooldown and Kestrel returns cue", function()
	setup({ zoomed = false, scoped = true, inv = { zm_kestrel = true } })
	zm_f11_ballistics.set_environment({ wind_speed = 5.0, wind_dir_deg = 270 })
	local cues = {}
	zm_core.on("f11_wind_cue", function(c) cues[#cues + 1] = c end, "core")

	-- Not zoomed -> suppressed
	eq(zm_f11_ballistics.read_scoped_wind_cue(false), nil)
	eq(#cues, 0)

	-- Zoomed in -> fires on actor_on_weapon_zoom_in
	axr_main.weapon_is_zoomed = true
	H.clock = 5000
	H.fire("actor_on_weapon_zoom_in")
	eq(#cues, 1)
	eq(cues[1].drift_dir, "right")
	ok(actor_menu.msgs[#actor_menu.msgs]:find("Mirage:", 1, true), "scoped HUD shows mirage cue")

	-- Within 12 s cooldown -> gated
	H.clock = 10000
	H.fire("actor_on_weapon_zoom_in")
	eq(#cues, 1)

	-- After cooldown -> fires again
	H.clock = 18000
	H.fire("actor_on_weapon_zoom_in")
	eq(#cues, 2)

	-- Kestrel also returns visual cue alongside wind reading
	zm_f11_ballistics.capture_weather()
	local kmsg, kcue = zm_f11_ballistics.read_kestrel()
	ok(kmsg and kmsg:find("5.0 m/s", 1, true), "Kestrel message intact")
	ok(kcue and kcue.drift_dir == "right", "Kestrel returns visual wind cue")
	done()
end)

test("f11 nextwave wind cue XML strings exist and are pure ASCII windows-1251", function()
	local f = assert(io.open(H.TEXT_DIR .. "st_zm_nextwave.xml", "r"))
	local xml = f:read("*a")
	f:close()
	ok(xml:find("windows%-1251") ~= nil, "windows-1251 header")
	ok(not xml:find("[\128-\255]"), "pure ASCII")
	for _, id in ipairs({
		"ui_st_zm_f11_wind_calm", "ui_st_zm_f11_wind_light", "ui_st_zm_f11_wind_leaves",
		"ui_st_zm_f11_wind_grass", "ui_st_zm_f11_wind_dust", "ui_st_zm_f11_wind_strong",
		"ui_st_zm_f11_mirage_calm", "ui_st_zm_f11_mirage_boil",
		"ui_st_zm_f11_mirage_drift", "ui_st_zm_f11_mirage_streak", "ui_st_zm_f11_wind_cue_msg",
	}) do
		ok(xml:find('id="' .. id .. '"', 1, true) ~= nil, "missing string " .. id)
	end
end)
