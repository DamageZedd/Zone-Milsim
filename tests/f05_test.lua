-- Offline tests for F05 Scope Zeroing (loaded by tests/run_tests.lua).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "AC_ID", "IsWeapon", "hit", "actor_menu", "game", "DIK_keys", "vector", "ini_sys" }

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
	level.gravity = nil
	level.add_bullet = nil
	level.fired = nil
end

local function make_weapon(id, opts)
	opts = opts or {}
	local w = {
		_id = id,
		_sec = opts.section or "wpn_svd",
		_fire_dist = opts.fire_dist or 1000,
		_scope_status = opts.scope_status ~= nil and opts.scope_status or 1,
		_scope_attached = opts.scope_attached == true,
		_zoomed = opts.zoomed == true,
		_power = opts.power or 0.9,
		_impulse = opts.impulse or 1.5,
		_cam_written = false,
	}
	function w:id() return self._id end
	function w:section() return self._sec end
	function w:GetFireDistance() return self._fire_dist end
	function w:SetFireDistance(v) self._fire_dist = v end
	function w:GetScopeStatus() return self._scope_status end
	function w:IsScopeAttached() return self._scope_attached end
	function w:IsZoomed() return self._zoomed end
	function w:GetHitPower() return self._power end
	function w:GetHitImpulse() return self._impulse end
	function w:SetCamDispersion() self._cam_written = true end
	function w:SetZoomCamDispersion() self._cam_written = true end
	return w
end

local function setup(wpn, mcm)
	H.reset()
	mcm = mcm or {}
	if mcm["zm/f05/own_bullets"] == nil then mcm["zm/f05/own_bullets"] = false end      -- most tests: scoped shots only
	H.set_mcm(mcm)
	rawset(_G, "AC_ID", 0)
	rawset(_G, "IsWeapon", function(o) return type(o) == "table" and (o.GetFireDistance or o.cast_Weapon) ~= nil end)
	rawset(_G, "hit", { fire_wound = 6 })
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	rawset(_G, "game", { translate_string = function(id) return id == "ui_st_zm_f05_zero_msg" and "Zero: %d m" or id end })
	rawset(_G, "DIK_keys", H.enum({ DIK_PRIOR = 201, DIK_NEXT = 209 }))
	rawset(_G, "vector", function()
		return { set = function(_, x, y, z) return { x = x, y = y, z = z } end }
	end)
	rawset(_G, "ini_sys", { r_float_ex = function(_, sec, key, def) return def end })
	if wpn then H.objects[wpn:id()] = wpn end
	db.actor = {
		active_item = function() return wpn end,
		position = function() return { x = 0, y = 0, z = 0 } end,
	}
	level.gravity = function() return 19.62 end
	level.fired = {}
	level.add_bullet = function(t) level.fired[#level.fired + 1] = t end

	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f05_zeroing").on_game_start()
	H.fire("actor_on_first_update")
end

local function advance(ms)
	H.clock = H.clock + ms
	H.fire("actor_on_update")
end

test("f05 ballistics: pitch increases with range and lifts direction", function()
	setup()
	local a100 = zm_f05_zeroing.solve_zero_pitch(100, 800, 19.62, 0.3)
	local a300 = zm_f05_zeroing.solve_zero_pitch(300, 800, 19.62, 0.3)
	local a600 = zm_f05_zeroing.solve_zero_pitch(600, 800, 19.62, 0.3)
	ok(a100 > 0, "100 m pitch should be positive")
	ok(a300 > a100, "300 m pitch > 100 m pitch")
	ok(a600 > a300, "600 m pitch > 300 m pitch")
	local d = zm_f05_zeroing.pitch_dir({ x = 0, y = 0, z = 1 }, a300)
	ok(d.y > 0 and d.z > 0, "pitched dir points up and forward")
	local len = math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
	ok(math.abs(len - 1) < 1e-5, "pitched dir stays unit length")
	done()
end)

test("f05 keys step zero, clamp bounds, show HUD msg and emit event", function()
	local w = make_weapon(101)
	setup(w)
	local events = {}
	zm_core.on("f05_zero_changed", function(id, r) events[#events + 1] = { id, r } end, "core")

	eq(zm_f05_zeroing.get_zero(101), 100)
	H.fire("on_key_press", 201) -- PgUp
	eq(zm_f05_zeroing.get_zero(101), 200)
	eq(events[#events][1], 101)
	eq(events[#events][2], 200)
	eq(actor_menu.msgs[#actor_menu.msgs], "Zero: 200 m")

	for _ = 1, 10 do H.fire("on_key_press", 201) end
	eq(zm_f05_zeroing.get_zero(101), 600)
	H.fire("on_key_press", 209) -- PgDn
	eq(zm_f05_zeroing.get_zero(101), 500)
	for _ = 1, 10 do H.fire("on_key_press", 209) end
	eq(zm_f05_zeroing.get_zero(101), 100)
	done()
end)

test("f05 iron sights gated by MCM option", function()
	local w = make_weapon(102, { scope_status = 0, scope_attached = false })
	setup(w)
	H.fire("on_key_press", 201)
	eq(zm_f05_zeroing.get_zero(102), 100)
	H.fire("actor_on_weapon_zoom_in", w)
	eq(w._fire_dist, 1000)

	setup(w, { ["zm/f05/iron_sights"] = true })
	H.fire("on_key_press", 201)
	eq(zm_f05_zeroing.get_zero(102), 200)
	H.fire("actor_on_weapon_zoom_in", w)
	ok(w._fire_dist < 0.1, "swap armed with iron_sights=true")
	done()
end)

test("f05 bullet swap re-fires pitched bullet without touching recoil", function()
	local w = make_weapon(201, { zoomed = true, fire_dist = 900, power = 1.2, impulse = 2.5 })
	setup(w)
	zm_f05_zeroing.set_zero(201, 400)

	H.fire("actor_on_weapon_zoom_in", w)
	ok(w._fire_dist < 0.1, "fire distance shortened on zoom-in")

	H.fire("bullet_on_init", {
		parent_id = 0,
		weapon_id = 201,
		position = { x = 1, y = 2, z = 3 },
		direction = { x = 0, y = 0, z = 1 },
		speed = 850,
		section = "ammo_7.62x54_7h14",
	})
	eq(#level.fired, 1)
	local b = level.fired[1]
	eq(b.senderweapon, 201)
	eq(b.ammo_sect, "ammo_7.62x54_7h14")
	eq(b.max_dist, 900)
	eq(b.power, 1.2)
	eq(b.impulse, 2.5)
	ok(b.dir.y > 0, "replacement bullet is pitched upward")
	eq(w._cam_written, false)

	H.fire("actor_on_weapon_zoom_out")
	eq(w._fire_dist, 900)
	done()
end)

test("f05 works with engine weapons, whose functions are on cast_Weapon()", function()
	local flat = make_weapon(301, { zoomed = true, fire_dist = 900 })
	local w = { id = function() return 301 end, section = function() return "wpn_m98b" end, cast_Weapon = function() return flat end }
	H.objects[301] = w
	setup(flat)
	db.actor.active_item = function() return w end
	H.objects[301] = w
	eq(zm_f05_zeroing.dial_turret(w, 0.5, -0.2), 0.5)
	H.fire("actor_on_weapon_zoom_in", w)
	ok(flat._fire_dist < 0.1, "armed")
	H.fire("bullet_on_init", { parent_id = 0, weapon_id = 301, position = { x = 0, y = 0, z = 0 }, direction = { x = 0, y = 0, z = 1 }, speed = 850, section = "ammo_magnum_300" })
	eq(#level.fired, 1)
	H.fire("actor_on_weapon_zoom_out") ; eq(flat._fire_dist, 900)
	done()
end)

test("f05 restores fire distance on switch, death, and disable", function()
	local w = make_weapon(301, { zoomed = true, fire_dist = 800 })
	setup(w)

	H.fire("actor_on_weapon_zoom_in", w)
	ok(w._fire_dist < 0.1, "swapped")
	w._zoomed = false
	advance(300)
	eq(w._fire_dist, 800)

	w._zoomed = true
	H.fire("actor_on_weapon_zoom_in", w)
	H.fire("actor_on_before_death")
	eq(w._fire_dist, 800)

	H.fire("actor_on_weapon_zoom_in", w)
	zm_f05_zeroing.zm_feature.on_disable()
	eq(w._fire_dist, 800)
	done()
end)

test("f05 save/load round trip preserves zeros and prunes missing weapons", function()
	local w = make_weapon(401)
	setup(w)
	zm_f05_zeroing.set_zero(401, 300)
	zm_f05_zeroing.set_zero(999, 500)

	local m = {}
	zm_core.save_state(m)
	eq(zm_f05_zeroing.get_zero(401), 300)

	zm_core.load_state(m)
	eq(zm_f05_zeroing.get_zero(401), 300)
	zm_f05_zeroing.zm_feature.on_enable()
	eq(zm_f05_zeroing.get_zero(999), 100)
	done()
end)

test("f05 MCM rows have localized strings", function()
	setup()
	local xml = io.open(H.TEXT_DIR .. "ui_st_zm_f05.xml", "r"):read("*a")
	local has = function(id) return xml:find('id="' .. id .. '"', 1, true) ~= nil end
	ok(has("ui_mcm_menu_zm_f05"), "menu string exists")
	for _, row in ipairs(zm_f05_zeroing.zm_feature.mcm_options()) do
		if row.type == "desc" then
			ok(has(row.text), "desc string " .. tostring(row.text))
		elseif row.id then
			ok(has("ui_mcm_zm_f05_" .. row.id), "row string " .. row.id)
		end
	end
	done()
end)

test("f05 every gun fires our bullet only: from the hip, without a scope, not a knife", function()
	rawset(_G, "zm_f11_ballistics", nil)
	local w = make_weapon(301, { fire_dist = 700, scope_status = 0 })
	setup(w, { ["zm/f05/own_bullets"] = true })
	local function tick(n) for _ = 1, n or 2 do H.clock = H.clock + 100 ; H.fire("actor_on_update") end end
	tick() ; ok(w._fire_dist < 0.1, "engine bullet ends at the muzzle")
	local b = { parent_id = 0, weapon_id = 301, position = { x = 0, y = 0, z = 0 }, direction = { x = 0, y = 0, z = 1 }, speed = 700, section = "ammo_x" }
	H.fire("bullet_on_init", b) ; eq(#level.fired, 1, "one of ours for one of theirs") ; eq(level.fired[1].max_dist, 700) ; ok(math.abs(level.fired[1].dir.y) < 5e-4, "no zero without a scope: " .. level.fired[1].dir.y)
	for _ = 1, 8 do H.fire("bullet_on_init", b) end ; eq(#level.fired, 9, "every pellet")
	H.fire("bullet_on_init", { parent_id = 9, weapon_id = 77, position = b.position, direction = b.direction, speed = 700, section = "ammo_x" }) ; eq(#level.fired, 9, "stalkers keep theirs")
	H.fire("actor_on_weapon_zoom_in", w) ; H.fire("actor_on_weapon_zoom_out") ; tick() ; ok(w._fire_dist < 0.1, "still ours after aiming")
	w._fire_dist = 900 ; tick() ; ok(w._fire_dist < 0.1) ; local knife = make_weapon(302, { fire_dist = 2 }) ; function knife:section() return "wpn_knife" end
	db.actor.active_item = function() return knife end ; tick(3) ; eq(w._fire_dist, 900, "given back, upgrade kept") ; eq(knife._fire_dist, 2)
	done()
end)

test("f05 impacts: hole and effect by material at any distance, larger farther away, never for people", function()
	setup(nil) ; local I = H.load_script("zm_f05_impacts") ; I.on_game_start() ; local scoped = true ; I.through_scope = function() return scoped end
	local played, holes = {}, {} ; I.play = function(n) played[#played + 1] = n end ; I.hole = function(s, _, _, z) holes[#holes + 1] = { s, z } end
	rawset(_G, "device", function() return { cam_pos = { x = 0, y = 0, z = 0 } } end) ; rawset(_G, "IsStalker", function() return true end) ; rawset(_G, "IsMonster", function() return false end)
	local function hit(m, d, target) H.clock = H.clock + 3000 ; I.tick(H.clock) ; played, holes = {}, {} ; H.fire("bullet_on_impact", { parent_id = 0, bullet_id = 5, target_id = target or 65535, material = "materials\\" .. m, position = { x = 0, y = 0, z = d }, direction = { x = 0, y = 0, z = 1 } }) ; return #played, holes[1] end
	eq(hit("earth", 10), 0, "the engine's own is enough") ; local _, close = hit("bricks", 5) ; eq(#played, 0) ; local n, h = hit("earth", 60) ; ok(n >= 1) ; eq((h[1]:gsub("_x%d+$", "")), "zm_hole_ground")
	n, h = hit("bricks", 150) ; ok(n >= 1) ; eq(h[1], "zm_hole_brick_x4") ; ok(h[2] > close[2] * 5.5 and h[2] < close[2] * 6.1, "half as large again, in a wider sheet") ; local _, far = hit("bricks", 700) ; eq(far[1], "zm_hole_brick_x16") ; ok(math.abs(far[2] / 700 / (close[2] / 5) - 32 * 5 / 700 ) < 0.01, "looks far smaller than up close")
	for m, s in pairs({ concrete = "concrete", wooden_board = "wood", metal_plate = "metal", asphalt = "asphalt", tree_trunk = "wood", sand = "ground" }) do local _, x = hit(m, 300) ; eq((x[1]:gsub("_x%d+$", "")), "zm_hole_" .. s) ; ok(#played >= 1, m) end
	local near_n, far_n = (hit("sand", 80)), (hit("sand", 400)) ; eq(near_n, 4, "laid over each other") ; eq(far_n, 17, "a taller one and a dense heap")
	hit("sand", 80) ; local first = #played ; for _ = 1, 40 do H.clock = H.clock + 100 ; I.tick(H.clock) end ; eq(#played, first + 18, "hangs until the recoil is over, then ends")
	H.clock = H.clock + 2000 ; I.tick(H.clock) ; played = {} ; for i = 1, 40 do H.fire("bullet_on_impact", { parent_id = 0, bullet_id = 100 + i, target_id = 65535, material = "materials\\sand", position = { x = i, y = 0, z = 80 }, direction = { x = 0, y = 0, z = 1 } }) end ; ok(#played <= 2 * 7 + 12 * 3, "long bursts stay cheap: " .. #played)
	n, h = hit("bush", 300) ; ok(n >= 1) ; eq(h, nil) ; eq(hit("bush", 302), 0, "leaves once per bullet")
	H.objects[8] = {} ; eq(hit("human", 200, 8), 0) ; eq(hit("unknown", 200), 0)
	hit("bricks", 200) ; local before = #played ; local function again(d) H.fire("bullet_on_impact", { parent_id = 0, bullet_id = 5, target_id = 65535, material = "materials\\bricks", position = { x = 0, y = 0, z = d }, direction = { x = 0, y = 0, z = 1 } }) end
	again(200.1) ; eq(#played, before, "the engine's second report of the same impact") ; again(204) ; ok(#played > before, "the next wall counts")
	local function kinds(m, d) hit(m, d) ; return table.concat(played, " ") end
	ok(kinds("metal_plate", 200):find("sparks") and kinds("water", 200):find("water") and kinds("tree_trunk", 200):find("wood"), "each material its own")
	ok(kinds("earth", 200) ~= kinds("concrete", 200) and kinds("concrete", 200) ~= kinds("bricks", 200)) ; ok(kinds("earth", 40) ~= kinds("earth", 200), "small up close")
	scoped = false ; for _, m in ipairs({ "earth", "bricks", "metal_plate", "concrete", "tree_trunk" }) do
		eq(hit(m, 40), 0, "over irons only the engine's own: " .. m) ; for _, d in ipairs({ 80, 200, 400 }) do local n1, h1 = hit(m, d) ; ok(h1, "still a hole") ; eq(n1, m == "metal_plate" and 0 or 1, m .. d) ; for _ = 1, 40 do H.clock = H.clock + 100 ; I.tick(H.clock) end ; eq(#played, n1, "nothing hangs") end
	end
	for _, k in ipairs({ "device", "IsStalker", "IsMonster" }) do rawset(_G, k, nil) end ; done()
end)

test("f05 impacts: every hole texture named in the config is in the mod", function()
	local f = assert(io.open("00_Core/gamedata/configs/mod_system_zm_f05.ltx")) ; local x = f:read("*a") ; f:close() ; local n = 0
	for name in x:gmatch("wm\\(zm_hole_[%w_]+)") do n = n + 1 ; local t = io.open("00_Core/gamedata/textures/wm/" .. name .. ".dds", "rb") ; ok(t, name) ; t:close() end
	eq(n, 36)
end)

test("f05 reticle: real magnification and a mil on the glass", function()
	local R = H.load_script("zm_f05_reticle")
	local k = 1 / 1.2
	local z10 = R.zoom_for(10, 80, k) ; local deg = R.view_deg(z10, k)
	ok(math.abs(math.tan(math.rad(30)) / math.tan(math.rad(deg) / 2) * 0.934 - 10) < 0.001, "ten times the naked eye")
	ok(R.zoom_for(3, 80, k) > z10) ; ok(R.zoom_for(10, 60, k) < z10, "from a narrower view")
	-- the picture grows with the zoom exactly as the view does: the size sent is for the widest view
	local z3 = R.zoom_for(3, 80, k)
	local a = R.size_for(100, 440, z10, z3, deg) * (z3 / z10) ; local b = R.size_for(100, 440, z10, z10, deg)
	ok(math.abs(a - b) < 1e-9) ; ok(math.abs(R.size_for(200, 440, z10, z3, deg) / R.size_for(100, 440, z10, z3, deg) - 2) < 1e-9, "twice the mils, twice the size")
	local real, t, n = R.R["1p59"], 3, 0
	repeat local q = R.next_times(real, t, 1) ; local more = q > t + 1e-6 ; t = q ; n = n + (more and 1 or 0) until not more
	ok(math.abs(t - 10) < 1e-6, "ends at the real maximum") ; eq(n, 7)
	for _ = 1, 9 do t = R.next_times(real, t, -1) end ; ok(math.abs(t - 3) < 1e-6) ; eq(R.next_times(R.R["acog_lum"], 4, 1), 4)
	for name, q in pairs(R.R) do
		local f = io.open("00_Core/gamedata/textures/wpn/zm_ret_" .. q.pic .. ".dds", "rb") ; ok(f, name) ; f:close() ; ok(q.hi >= q.lo and q.mil > 0, name)
	end
end)

test("f05 reticle: the pictures are as wide as the script says", function()
	local R = H.load_script("zm_f05_reticle") ; local f = assert(io.open("tools/make_reticle.py")) ; local x = f:read("*a") ; f:close()
	for name, q in pairs(R.R) do
		local fn = x:match('"' .. q.pic .. '": ([%w_]+)') ; ok(fn, q.pic)
		eq(tonumber(x:match("Pic%((%d+)%)", x:find("def " .. fn .. "():", 1, true))), q.mil, name)
	end
end)
