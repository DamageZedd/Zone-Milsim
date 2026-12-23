-- Offline tests for F06 Rangefinding (loaded by tests/run_tests.lua).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "DIK_keys", "rq_target", "actor_menu", "game", "device", "ray_pick", "ranks", "key_bindings" }

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
end

local function setup(opts)
	opts = opts or {}
	H.reset()
	H.set_mcm(opts.mcm)
	rawset(_G, "DIK_keys", H.enum({ DIK_HOME = 199 }))
	rawset(_G, "rq_target", { rqtBoth = 3 })
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	local strings = {
		ui_st_zm_f06_name = "Rangefinding",
		ui_st_zm_f06_no_target = "Range: no target",
		ui_st_zm_f06_lrf = "LRF: %d m",
		ui_st_zm_f06_spotter_wait = "Spotter ranging...",
		ui_st_zm_f06_spotter = "Spotter: ~%d m",
		ui_st_zm_f06_estimate = "Estimate: ~%d m",
		ui_st_zm_f06_mildot = "(1.8 m man ~ %.1f mil)",
	}
	rawset(_G, "game", { translate_string = function(id) return strings[id] or id end })
	local inv = opts.inv or {}
	db.actor = {
		position = function() return { x = 0, y = 0, z = 0 } end,
		object = function(_, sec) return inv[sec] end,
	}
	rawset(_G, "device", function()
		return { cam_pos = { x = 0, y = 1.6, z = 0 }, cam_dir = { x = 0, y = 0, z = 1 } }
	end)
	rawset(_G, "ray_pick", function(_, _, max_m)
		local d = opts.ray_dist
		local hit ; return { query = function() hit = true ; return true end, get_distance = function() return hit and (d or (max_m + 1)) or 0 end }
	end)
	rawset(_G, "ranks", { get_obj_rank_name = function(o) return o._rank or "trainee" end })
	if opts.companions then
		H.add_companion_squad(1, opts.companions)
	end
	if opts.objs then
		for id, o in pairs(opts.objs) do H.objects[id] = o end
	end

	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f06_rangefinding").on_game_start()
	H.fire("actor_on_first_update")
end

local function advance(ms)
	H.clock = H.clock + ms
	H.fire("actor_on_update")
end

local function make_comp(id, dist_x, rank)
	return {
		_rank = rank or "novice",
		id = function() return id end,
		alive = function() return true end,
		position = function() return { x = dist_x, y = 0, z = 0 } end,
	}
end

test("f06 pure helpers: mildot, self error decay, rank error", function()
	setup()
	ok(math.abs(zm_f06_rangefinding.mildot_for(350) - 5.1428) < 0.05, "350m ~ 5.1 mil")
	eq(zm_f06_rangefinding.self_error(0), 0.25)
	ok(zm_f06_rangefinding.self_error(20) < 0.25, "practice lowers error")
	eq(zm_f06_rangefinding.self_error(100), 0.05)
	eq(zm_f06_rangefinding.rank_error("novice"), 0.15)
	eq(zm_f06_rangefinding.rank_error("master"), 0.03)
	done()
end)

test("f06 rangefinder item (zm_f06_rangefinder and wg_rangefinder) returns exact range", function()
	for _, sec in ipairs({ "zm_f06_rangefinder", "wg_rangefinder" }) do
		setup({ inv = { [sec] = true }, ray_dist = 350.4 })
		local got
		zm_core.on("f06_range_called", function(e) got = e end, "core")
		local src, d = zm_f06_rangefinding.request_range()
		eq(src, "rangefinder")
		eq(d, 350)
		eq(got.source, "rangefinder")
		eq(got.dist_m, 350)
		eq(got.by_id, 0)
		ok(actor_menu.msgs[#actor_menu.msgs]:find("LRF: 350 m", 1, true), "LRF message shown")
		ok(actor_menu.msgs[#actor_menu.msgs]:find("5.1 mil", 1, true), "mil-dot shown")
	end
	done()
end)

test("f06 spotter companion calls range after 1-2 s with rank-based error", function()
	local comp = make_comp(77, 15, "master")
	setup({ ray_dist = 400, companions = { 77 }, objs = { [77] = comp } })
	zm_f06_rangefinding.set_rng(function() return 1.0 end)

	local got
	zm_core.on("f06_range_called", function(e) got = e end, "core")
	H.fire("on_key_press", 199)
	eq(got, nil)
	eq(actor_menu.msgs[#actor_menu.msgs], "Spotter ranging...")

	advance(1500)
	eq(got, nil)
	advance(600)
	ok(got ~= nil, "spotter called after delay")
	eq(got.source, "spotter")
	eq(got.by_id, 77)
	eq(got.dist_m, 412)
	done()
end)

test("f06 self estimate improves with practice and persists on save/load", function()
	setup({ ray_dist = 200 })
	zm_f06_rangefinding.set_rng(function() return 1.0 end)

	local got
	zm_core.on("f06_range_called", function(e) got = e end, "core")
	local src, d = zm_f06_rangefinding.request_range()
	eq(src, "estimate")
	eq(d, 250)
	eq(got.source, "estimate")
	eq(zm_f06_rangefinding.get_practice(), 1)

	local m = {}
	zm_core.save_state(m)
	zm_core.load_state(m)
	eq(zm_f06_rangefinding.get_practice(), 1)
	done()
end)

test("f06 sky / no target shows message and emits nothing", function()
	setup({ ray_dist = nil })
	local got
	zm_core.on("f06_range_called", function(e) got = e end, "core")
	local src = zm_f06_rangefinding.request_range()
	eq(src, nil)
	eq(got, nil)
	eq(actor_menu.msgs[#actor_menu.msgs], "Range: no target")
	done()
end)

test("f06 MCM rows and item strings exist in localization XML", function()
	setup()
	local xml = io.open(H.TEXT_DIR .. "ui_st_zm_f06.xml", "r"):read("*a")
	local has = function(id) return xml:find('id="' .. id .. '"', 1, true) ~= nil end
	ok(has("ui_mcm_menu_zm_f06"), "menu string exists")
	ok(has("st_zm_f06_rangefinder"), "item name exists")
	ok(has("st_zm_f06_rangefinder_descr"), "item descr exists")
	for _, row in ipairs(zm_f06_rangefinding.zm_feature.mcm_options()) do
		if row.type == "desc" then
			ok(has(row.text), "desc string " .. tostring(row.text))
		elseif row.id then
			ok(has("ui_mcm_zm_f06_" .. row.id), "row string " .. row.id)
		end
	end
	done()
end)

local function through(bind_fire)
	rawset(_G, "key_bindings", { kWPN_FIRE = 1, kUSE = 2 })
	zm_f06_rangefinding.looking = function() return true end
	return function(bind, dik) local f = { ret_value = true } ; H.fire("on_before_key_press", dik or 337, bind, false, f) ; return f.ret_value end
end

test("f06 Vector 21: fire key lases, use key changes the mode, only while looking through", function()
	setup({ inv = { zm_f06_lrf_pro = true }, ray_dist = 400 })
	local n = 0 ; zm_core.on("vector21_lased", function() n = n + 1 end, "core")
	local key = through()
	eq(key(1), false, "not a shot") ; eq(n, 1) ; eq(key(2, 33), false) ; eq(key(2, 33), false, "comes in twice") ; eq(zm_f06_rangefinding.get_vector21_state().mode_name, "H / V")
	eq(key(3), true, "other keys are left alone")
	zm_f06_rangefinding.looking = function() return false end
	eq(key(1), true) ; eq(key(2), true) ; eq(n, 1)
	eq(zm_f06_rangefinding.request_range(), "estimate", "in the bag it measures nothing")
	done()
end)

test("f06 Vector 21: hold, follow and let go gives the speed; a short click does not", function()
	setup({ inv = { zm_f06_lrf_pro = true }, ray_dist = 300 })
	H.load_script("zm_f11_ballistics").on_game_start()
	local key, az = through(), 0
	device = function() return { cam_pos = { x = 0, y = 0, z = 0 }, cam_dir = { x = math.sin(az), y = 0, z = math.cos(az) } } end
	local F, B = zm_f06_rangefinding, zm_f11_ballistics
	key(1) ; H.clock = H.clock + 200 ; H.fire("on_key_release", 337) ; eq(B.get_crossing(), nil)
	H.clock = H.clock + 20000 ; key(1) ; H.clock = H.clock + 1000 ; ok(F.vector21_line():find("follow"))
	H.clock = H.clock + 1000 ; az = 3 / 300 ; H.fire("on_key_release", 337)
	eq(B.get_crossing(), 1.5) ; ok(F.vector21_line():find("right"))
	H.clock = H.clock + 20000 ; key(1) ; H.clock = H.clock + 1500 ; H.fire("on_key_release", 337) ; eq(B.get_crossing(), 0)
	done()
end)

test("f06 Vector 21 H/V mode & Point-to-Point", function()
	setup({ inv = { zm_f06_lrf_pro = true }, ray_dist = 400 }) ; through()
	eq(zm_f06_rangefinding.vector21_cycle_mode(), "H / V")
	local src, d = zm_f06_rangefinding.request_range()
	eq(src, "rangefinder_pro")
	eq(d, 400)
	eq(zm_f06_rangefinding.vector21_cycle_mode(), "P2P 1->2")
	local s1 = zm_f06_rangefinding.request_range()
	eq(s1, "vector21_p2p_p1")
	-- Aim East for Point 2 at 300m
	device = function() return { cam_pos = { x = 0, y = 0, z = 0 }, cam_dir = { x = 1, y = 0, z = 0 } } end
	ray_pick = function() local hit ; return { query = function() hit = true ; return true end, get_distance = function() return hit and (300) or 0 end } end
	local s2, d2 = zm_f06_rangefinding.request_range()
	eq(s2, "vector21_p2p")
	eq(d2, 500) -- 3-4-5 right triangle between (0,0,400) and (300,0,0) = 500m!
	done()
end)
