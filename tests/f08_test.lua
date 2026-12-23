-- F08 Suppression tests (run via tests/run_tests.lua; harness is global H)
local test, eq, ok = H.test, H.eq, H.ok

local function v(x, y, z) return { x = x, y = y, z = z } end
local function near(a, b, eps) return math.abs(a - b) < (eps or 1e-6) end

-- per-test engine stubs (cleaned by stubs_off)
local S
local function stubs_on()
	S = { cam = {}, pp = {}, pstor = {}, factor = {} }
	level.add_cam_effector = function(path, id, cyc, cb, fov, hud, power)
		table.insert(S.cam, { path = path, power = power })
	end
	level.add_pp_effector = function(name, id) S.pp[id] = name end
	level.remove_pp_effector = function(id) S.pp[id] = nil end
	level.set_pp_effector_factor = function(id, f) S.factor[id] = f end
	rawset(_G, "save_var", function(obj, k, val)
		S.pstor[obj:id()] = S.pstor[obj:id()] or {}
		S.pstor[obj:id()][k] = val
	end)
	rawset(_G, "load_var", function(obj, k, def)
		local p = S.pstor[obj:id()]
		if p and p[k] ~= nil then return p[k] end
		return def
	end)
	db.OnlineStalkers = {}
end
local function stubs_off()
	level.add_cam_effector, level.add_pp_effector = nil, nil
	level.remove_pp_effector, level.set_pp_effector_factor = nil, nil
	rawset(_G, "save_var", nil) ; rawset(_G, "load_var", nil) ; rawset(_G, "nms_main", nil)
	db.OnlineStalkers = nil
end

-- weapon with Modded Exes cam dispersion API
local function make_weapon(id, cam, zoom)
	local w = H.make_npc(id)
	w._cam, w._zoom = cam, zoom
	function w:cast_Weapon() return self end
	function w:GetCamDispersion() return self._cam end
	function w:GetZoomCamDispersion() return self._zoom end
	function w:SetCamDispersion(x) self._cam = x end
	function w:SetZoomCamDispersion(x) self._zoom = x end
	return w
end

local function boot(mcm)
	stubs_on()
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core")
	core.on_game_start()
	local f = H.load_script("zm_f08_suppression")
	f.on_game_start()
	core.refresh_settings()
	local a = H.make_npc(0, { pos = v(0, 0, 0) })
	function a:active_item() return self._wpn end
	db.actor = a
	H.fire("actor_on_first_update")
	return core, f
end

-- one bullet flying from a to b (fires init + update)
local function fly(id, parent, a, b)
	H.fire("bullet_on_init", { bullet_id = id, parent_id = parent, position = a, speed = 800 })
	H.fire("bullet_on_update", { bullet_id = id, parent_id = parent, position = b, speed = 800 })
end

local function run(name, fn)
	test(name, function()
		local okk, err = pcall(fn)
		stubs_off()
		if not okk then error(err, 0) end
	end)
end

run("f08 seg_dist point to segment", function()
	local _, f = boot()
	ok(near(f.seg_dist(v(0, 1, 0), v(-5, 0, 0), v(5, 0, 0)), 1), "perpendicular")
	ok(near(f.seg_dist(v(8, 0, 0), v(-5, 0, 0), v(5, 0, 0)), 3), "past the end")
	ok(near(f.seg_dist(v(1, 0, 0), v(1, 0, 0), v(1, 0, 0)), 0), "degenerate")
end)

run("f08 fly-by near the head suppresses, emits, flinches", function()
	local core, f = boot()
	local ev = {}
	core.on("suppressed", function(p) table.insert(ev, p) end, "core")
	H.clock = 1000
	fly(1, 77, v(-50, 1.8, 0.5), v(50, 1.8, 0.5)) -- passes ~0.5 m from the head
	ok(f.power() > 0.3, "power raised: " .. f.power())
	eq(#ev, 1, "suppressed emitted")
	eq(#S.cam, 1, "camera flinch")
	ok(S.cam[1].path:find("camera_effects"), "vanilla anm")
	local p = f.power()
	fly(2, 77, v(-50, 1.8, 40), v(50, 1.8, 40)) -- far away
	eq(f.power(), p, "far bullet ignored")
end)

run("f08 own and companion bullets ignored", function()
	local _, f = boot()
	H.add_companion_squad(1, { 11 })
	fly(1, 0, v(-50, 1.8, 0), v(50, 1.8, 0))
	fly(2, 11, v(-50, 1.8, 0), v(50, 1.8, 0))
	eq(f.power(), 0)
end)

run("f08 impact nearby and being hit add power; decay after hold", function()
	local _, f = boot()
	H.clock = 1000
	H.fire("bullet_on_impact", { bullet_id = 5, parent_id = 77, position = v(1, 0, 1) })
	local p1 = f.power()
	ok(p1 > 0, "impact")
	H.fire("actor_on_hit_callback", db.actor, 0.2, nil, H.make_npc(77), 3)
	ok(f.power() > p1, "hit adds")
	local p2 = f.power()
	f.update(1500)
	eq(f.power(), p2, "hold")
	f.update(3000) -- 2 s after the last event: 1 s of decay
	ok(near(f.power(), math.max(0, p2 - 0.25), 1e-3), "decay " .. f.power())
	f.update(60000)
	eq(f.power(), 0, "decays to zero")
end)

run("f08 recoil scaled while suppressed and restored on decay, switch, disable", function()
	local core, f = boot()
	local w1, w2 = make_weapon(201, 1.0, 0.5), make_weapon(202, 2.0, 1.0)
	db.actor._wpn = w1
	H.clock = 1000
	f.add_power(1.0)
	f.update(1000)
	ok(near(w1._cam, 1.4) and near(w1._zoom, 0.7), "x1.4 at full power: " .. w1._cam)
	db.actor._wpn = w2
	f.update(1100)
	ok(near(w1._cam, 1.0) and near(w1._zoom, 0.5), "w1 restored on switch")
	ok(w2._cam > 2.0, "w2 scaled")
	core.get_feature("f08").on_disable()
	ok(near(w2._cam, 2.0) and near(w2._zoom, 1.0), "restored on disable")
	eq(f.power(), 0, "power cleared on disable")
	H.clock = 1200
	f.add_power(1.0) ; f.update(1200)
	ok(w2._cam > 2.0)
	f.update(90000)
	ok(near(w2._cam, 2.0), "restored after decay")
end)

run("f08 recoil restored before saving", function()
	local core, f = boot()
	local w = make_weapon(201, 1.0, 0.5)
	db.actor._wpn = w
	H.clock = 1000
	f.add_power(1.0) ; f.update(1000)
	local m = {} ; H.fire("save_state", m)
	ok(near(w._cam, 1.0), "restored in save")
end)

run("f08 blur only without Dynamic Suppression", function()
	local _, f = boot()
	H.clock = 1000
	f.add_power(0.8) ; f.update(1000)
	ok(next(S.pp) ~= nil, "own blur")
	f.update(90000)
	eq(next(S.pp), nil, "blur removed at zero")
	stubs_off()
	local _, f2 = boot()
	rawset(_G, "nms_main", {})
	f2.add_power(0.8) ; f2.update(1000)
	eq(next(S.pp), nil, "no blur when nms_main loaded")
end)

local function make_stalker(id, pos)
	local n = H.make_npc(id, { pos = pos })
	function n:level_vertex_id() return 1000 + id end
	table.insert(db.OnlineStalkers, id)
	return n
end

run("f08 NPC near impact fights from cover, cleared after timeout", function()
	local _, f = boot()
	local n = make_stalker(30, v(20, 0, 0))
	f.refresh_npcs(1000)
	H.clock = 1000
	H.fire("bullet_on_impact", { bullet_id = 9, parent_id = 77, position = v(21, 0, 1) })
	eq(load_var(n, "fight_from_point"), 1030, "cover point set")
	f.update(10000)
	eq(load_var(n, "fight_from_point"), 1030, "still in cover")
	f.update(17000)
	eq(load_var(n, "fight_from_point"), nil, "cleared after 15 s")
end)

run("f08 NPC cover skips companions, pre-set vars and own shots", function()
	local _, f = boot()
	local c = make_stalker(31, v(20, 0, 0))
	H.add_companion_squad(1, { 31 })
	local s = make_stalker(32, v(-20, 0, 0))
	save_var(s, "fight_from_point", 5)
	local o = make_stalker(33, v(0, 0, 20))
	f.refresh_npcs(1000)
	H.fire("bullet_on_impact", { bullet_id = 1, parent_id = 77, position = v(20, 0, 0) })
	H.fire("bullet_on_impact", { bullet_id = 2, parent_id = 77, position = v(-20, 0, 0) })
	H.fire("bullet_on_impact", { bullet_id = 3, parent_id = 33, position = v(0, 0, 20) })
	eq(load_var(c, "fight_from_point"), nil, "companion untouched")
	f.update(90000)
	eq(load_var(s, "fight_from_point"), 5, "pre-set var kept")
	eq(load_var(o, "fight_from_point"), nil, "own shot ignored")
end)

run("f08 saved cover ids are cleared after load", function()
	local core, f = boot()
	make_stalker(34, v(20, 0, 0))
	f.refresh_npcs(1000)
	H.clock = 1000
	H.fire("bullet_on_impact", { bullet_id = 1, parent_id = 77, position = v(20, 0, 0) })
	local m = {} ; H.fire("save_state", m)
	eq(m.zone_milsim.f08.npcs[34], 1034, "saved")
	-- reload: pstor still holds the var (engine saved it), our state is fresh
	local pstor = S.pstor
	H.reset() ; stubs_off()
	local core2, f2 = boot()
	S.pstor = pstor
	H.fire("load_state", m)
	local n2 = make_stalker(34, v(20, 0, 0))
	f2.update(500)
	eq(load_var(n2, "fight_from_point"), nil, "cleaned after load")
end)

run("f08 reused bullet id suppresses again after re-init", function()
	local _, f = boot()
	H.clock = 1000
	fly(1, 77, v(-50, 1.8, 0.5), v(50, 1.8, 0.5))
	local p1 = f.power()
	H.clock = 5000
	fly(1, 77, v(-50, 1.8, 0.5), v(50, 1.8, 0.5)) -- same pooled id, new bullet
	ok(f.power() > p1, "second bullet counted")
end)

run("f08 updates are throttled but segments stay continuous", function()
	local _, f = boot()
	H.clock = 1000
	H.fire("bullet_on_init", { bullet_id = 3, parent_id = 77, position = v(-50, 1.8, 0.5) })
	H.fire("bullet_on_update", { bullet_id = 3, parent_id = 77, position = v(-20, 1.8, 0.5) })
	H.clock = 1010 -- within 25 ms: skipped, prev stays at -20
	H.fire("bullet_on_update", { bullet_id = 3, parent_id = 77, position = v(-5, 1.8, 0.5) })
	eq(f.power(), 0, "throttled")
	H.clock = 1030
	H.fire("bullet_on_update", { bullet_id = 3, parent_id = 77, position = v(20, 1.8, 0.5) })
	ok(f.power() > 0, "segment -20..20 passes the head")
end)

run("f08 level change forgets blur so it is re-added next level", function()
	local _, f = boot()
	H.clock = 1000
	f.add_power(0.8) ; f.update(1000)
	ok(next(S.pp) ~= nil)
	S.pp = {} -- engine dropped the PPE on level change
	H.fire("actor_on_net_destroy")
	eq(f.power(), 0)
	H.clock = 2000
	f.add_power(0.8) ; f.update(2000)
	ok(next(S.pp) ~= nil, "blur re-added")
end)

run("f08 first update prunes cover records of despawned NPCs", function()
	local core, f = boot()
	H.fire("load_state", { zone_milsim = { v = 1, f08 = { npcs = { [40] = 1040, [41] = 1041 } } } })
	H.make_npc(40)
	H.fire("actor_on_first_update")
	local m = {} ; H.fire("save_state", m)
	eq(m.zone_milsim.f08.npcs[40], 1040, "existing kept")
	eq(m.zone_milsim.f08.npcs[41], nil, "despawned pruned")
end)

run("f08 a suppressive fire order keeps the enemies there in cover for a while", function()
	local core, f = boot()
	local e, c = make_stalker(60, v(80, 0, 0)), make_stalker(61, v(80, 0, 0))
	H.add_companion_squad(1, { 61 })
	H.clock = 1000
	core.emit("f07_suppress_order", { pos = v(80, 0, 0), count = 1, enemies = { 60, 61, 999 } })
	eq(load_var(e, "fight_from_point"), 1060) ; eq(load_var(c, "fight_from_point"), nil)
	f.update(15000) ; eq(load_var(e, "fight_from_point"), 1060)
	f.update(16100) ; eq(load_var(e, "fight_from_point"), nil)
	core.emit("f07_suppress_order", { pos = v(80, 0, 0), count = 1 })
	eq(load_var(e, "fight_from_point"), nil, "event without enemies")
end)

run("f08 a braced weapon kicks less, with and without suppression, and is restored", function()
	local core, f = boot()
	local w = make_weapon(201, 1.0, 0.5)
	local rested = true
	db.actor._wpn = w
	zm_f11_ballistics.is_rested = function() return rested end
	f.update(1000)
	ok(near(w._cam, 0.6) and near(w._zoom, 0.3), "braced: " .. w._cam)
	f.update(1100) ; ok(near(w._cam, 0.6), "not applied twice")
	H.clock = 1100
	f.add_power(1.0) ; f.update(1100)
	ok(near(w._cam, 0.84), "both: " .. w._cam)
	rested = false
	f.update(1200) ; ok(near(w._cam, 1.4), "suppressed only")
	f.update(90000) ; ok(near(w._cam, 1.0) and near(w._zoom, 0.5), "restored")
	rested = true
	f.update(90100)
	local m = {} ; H.fire("save_state", m)
	ok(near(w._cam, 1.0), "restored in save")
	f.update(90200) ; ok(near(w._cam, 0.6))
	H.mcm_values["zm/core/f11_enabled"] = false ; core.refresh_settings()
	f.update(90300) ; ok(near(w._cam, 1.0), "F11 off")
end)
