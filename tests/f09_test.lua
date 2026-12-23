-- F09 Friend-or-Foe ID tests (run via tests/run_tests.lua; harness is global H)
local test, eq, ok = H.test, H.eq, H.ok

local function v(x, y, z) return { x = x, y = y, z = z } end

local S
local function stubs_on()
	S = { nv = false, lights = {}, comm = {}, removed = {}, msgs = {} }
	rawset(_G, "item_device", { is_nv_active = function() return S.nv end })
	rawset(_G, "script_light", function()
		local l = { enabled = false, updates = 0 }
		function l:set_position(p) self.pos = p end
		function l:update() self.updates = self.updates + 1 end
		table.insert(S.lights, l)
		return l
	end)
	rawset(_G, "relation_registry", { change_community_goodwill = function(comm, id, delta)
		table.insert(S.comm, comm .. ":" .. delta)
	end })
	H.companion_remove = function(npc) table.insert(S.removed, npc:id()) end
	rawset(_G, "actor_menu", { set_msg = function(t, msg) table.insert(S.msgs, msg) end })
end
local function stubs_off()
	for _, k in ipairs({ "item_device", "script_light", "relation_registry", "actor_menu" }) do
		rawset(_G, k, nil)
	end
end

local function boot(mcm)
	stubs_on()
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core")
	core.on_game_start()
	local f = H.load_script("zm_f09_iff")
	f.on_game_start()
	core.refresh_settings()
	-- vanilla axr_companions.remove_from_actor_squad (harness proxy has no such field)
	S.default_remove = f._remove_companion
	f._remove_companion = function(npc) H.companion_remove(npc) end
	local a = H.make_npc(0, { pos = v(0, 0, 0) })
	a._items = {}
	function a:object(sec) return self._items[sec] and {} or nil end
	db.actor = a
	H.fire("actor_on_first_update")
	return core, f
end

local function run(name, fn)
	test(name, function()
		local okk, err = pcall(fn)
		stubs_off()
		if not okk then error(err, 0) end
	end)
end

local ENEMY, NEUTRAL = 2, 1
local function make_npc(id, opts)
	opts = opts or {}
	local n = H.make_npc(id, { pos = opts.pos or v(5, 0, 0), alive = opts.alive })
	n._gw, n._rel, n._comm, n._items = 0, opts.rel or NEUTRAL, opts.comm or "stalker", opts.items or {}
	function n:relation() return self._rel end
	function n:character_community() return self._comm end
	function n:change_goodwill(d) self._gw = self._gw + d end
	function n:character_name() return "Npc" .. id end
	function n:object(sec) return self._items[sec] and {} or nil end
	function n:bone_position() return v(5, 1.7, 0) end
	return n
end

local function shoot(victim, shooter)
	H.fire("npc_on_hit_callback", victim, 0.3, nil, shooter or db.actor, 3)
end

local function ff_events(core)
	local got = {}
	core.on("friendly_fire", function(vid, sid) table.insert(got, vid .. ">" .. sid) end, "core")
	return got
end

run("f09 hitting a companion costs goodwill, a strike and emits friendly_fire", function()
	local core, f = boot()
	local got = ff_events(core)
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	H.clock = 1000 ; shoot(c)
	eq(c._gw, -50, "goodwill")
	eq(f.strikes(11), 1)
	eq(got[1], "11>0")
	ok(#S.msgs == 1, "warning shown")
end)

run("f09 burst within 3 s is one incident", function()
	local core, f = boot()
	local got = ff_events(core)
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	H.clock = 1000 ; shoot(c) ; H.clock = 1500 ; shoot(c) ; H.clock = 3900 ; shoot(c)
	eq(f.strikes(11), 1) ; eq(#got, 1) ; eq(c._gw, -50)
	H.clock = 7000 ; shoot(c)
	eq(f.strikes(11), 2, "new incident after the window")
end)

run("f09 companion leaves the squad at max strikes", function()
	local _, f = boot()
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	for i = 1, 3 do H.clock = i * 10000 ; shoot(c) end
	eq(#S.removed, 1, "removed") ; eq(S.removed[1], 11)
	eq(f.strikes(11), 0, "strikes cleared")
end)

run("f09 max_strikes 0 never removes", function()
	local _, f = boot({ ["zm/f09/max_strikes"] = 0 })
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	for i = 1, 5 do H.clock = i * 10000 ; shoot(c) end
	eq(#S.removed, 0)
end)

run("f09 own strobe forgives the first incident per victim", function()
	local core, f = boot()
	local got = ff_events(core)
	db.actor._items.zm_f09_ir_strobe = true
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	H.clock = 1000 ; shoot(c)
	eq(c._gw, 0, "forgiven") ; eq(f.strikes(11), 0) ; eq(#got, 1, "still reported")
	H.clock = 10000 ; shoot(c)
	eq(c._gw, -50, "second counts") ; eq(f.strikes(11), 1)
end)

run("f09 neutral faction member: community goodwill; enemies and NPC shooters ignored", function()
	local core, f = boot()
	local got = ff_events(core)
	local n = make_npc(20, { comm = "dolg" })
	local e = make_npc(21, { rel = ENEMY, comm = "bandit" })
	local other = make_npc(22)
	H.clock = 1000 ; shoot(n) ; shoot(e) ; shoot(n, other)
	eq(#S.comm, 1) ; eq(S.comm[1], "dolg:-25")
	eq(#got, 1)
	eq(f.strikes(20), 0, "no strikes for non-companions")
end)

run("f09 ff disabled in MCM does nothing", function()
	local core = boot({ ["zm/f09/ff"] = false })
	local got = ff_events(core)
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	shoot(c)
	eq(c._gw, 0) ; eq(#got, 0)
end)

run("f09 strikes decay over time", function()
	local _, f = boot()
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	H.clock = 1000 ; shoot(c) ; H.clock = 10000 ; shoot(c)
	eq(f.strikes(11), 2)
	f.decay(10000 + 10 * 60000)
	eq(f.strikes(11), 1, "one forgiven after 10 min")
	f.decay(10000 + 20 * 60000)
	eq(f.strikes(11), 0)
end)

run("f09 save/load keeps strikes and forgiven, prunes missing ids", function()
	local core, f = boot()
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	db.actor._items.zm_f09_ir_strobe = true
	H.clock = 1000 ; shoot(c) ; H.clock = 10000 ; shoot(c)
	local m = {} ; H.fire("save_state", m)
	eq(m.zone_milsim.f09.strikes[11], 1)
	ok(m.zone_milsim.f09.forgiven[11])
	m.zone_milsim.f09.strikes[99] = 2 -- gone from the world
	H.reset() ; stubs_off()
	local core2, f2 = boot()
	H.make_npc(11)
	H.fire("load_state", m)
	H.fire("actor_on_first_update")
	eq(f2.strikes(11), 1)
	eq(f2.strikes(99), 0, "pruned")
end)

run("f09 strobe lights only with NVG and a strobe in the companion's inventory", function()
	local core, f = boot()
	make_npc(11, { items = { zm_f09_ir_strobe = true } })
	make_npc(12)
	H.add_companion_squad(1, { 11, 12 })
	f.update_strobes(1000)
	eq(f.light_count(), 0, "no NVG, no lights")
	S.nv = true
	f.update_strobes(1050)
	eq(f.light_count(), 1, "one marked companion")
	local l = S.lights[1]
	ok(l.pos and l.pos.y > 1.7, "at the head")
	ok(l.updates > 0)
	local on1 = l.enabled
	f.update_strobes(1500)
	ok(l.enabled ~= on1, "blinks")
end)

run("f09 lights removed when NVG off and on disable", function()
	local core, f = boot()
	make_npc(11, { items = { zm_f09_ir_strobe = true } })
	H.add_companion_squad(1, { 11 })
	S.nv = true
	f.update_strobes(1000)
	eq(f.light_count(), 1)
	S.nv = false
	f.update_strobes(1100)
	eq(f.light_count(), 0, "NVG off")
	eq(S.lights[1].enabled, false)
	S.nv = true
	f.update_strobes(2000)
	eq(f.light_count(), 1)
	core.get_feature("f09").on_disable()
	eq(f.light_count(), 0, "disable")
	eq(S.lights[2].enabled, false)
end)

run("f09 dead companion loses its light", function()
	local core, f = boot()
	local c = make_npc(11, { items = { zm_f09_ir_strobe = true } })
	H.add_companion_squad(1, { 11 })
	S.nv = true
	f.update_strobes(1000)
	c._alive = false
	f.update_strobes(1100)
	eq(f.light_count(), 0)
end)

run("f09 strobe flashes once per period with irregular ticks", function()
	local core, f = boot()
	make_npc(11, { items = { zm_f09_ir_strobe = true } })
	H.add_companion_squad(1, { 11 })
	S.nv = true
	local flashes, was = 0, false
	local t = 1000
	while t < 11000 do
		H.clock = t
		f.update_strobes(t)
		local l = S.lights[1]
		if l.enabled and not was then flashes = flashes + 1 end
		was = l.enabled
		t = t + 108 + (t % 7) -- 108..114 ms steps
	end
	ok(flashes >= 9 and flashes <= 10, "flashes over 10 s: " .. flashes)
end)

run("f09 strike-out removes the companion's whole squad via vanilla helper", function()
	local _, f = boot()
	f._remove_companion = S.default_remove
	local called, rm = {}, function() end
	local old = rawget(_G, "axr_companions")
	rawset(_G, "utils_obj", { execute_script_on_squad = function(npc, fn) table.insert(called, { npc:id(), fn }) end })
	rawset(_G, "axr_companions", setmetatable({ remove_from_actor_squad = rm }, getmetatable(old)))
	local c = make_npc(11)
	H.add_companion_squad(1, { 11 })
	local okk, err = pcall(function()
		for i = 1, 3 do H.clock = i * 10000 ; shoot(c) end
	end)
	rawset(_G, "utils_obj", nil) ; rawset(_G, "axr_companions", old)
	ok(okk, tostring(err))
	eq(#called, 1, "squad helper called") ; eq(called[1][1], 11) ; eq(called[1][2], rm)
end)

run("f09: a hit another mod applied itself still counts, once", function()
	local core, f = boot()
	rawset(_G, "IsStalker", function() return true end)
	H.add_companion_squad(100, { 21 })
	local n = make_npc(21) ; n.health = 1
	local seen = 0 ; core.on("player_shot_npc", function() seen = seen + 1 end, "core")
	local function bullet() H.fire("bullet_on_impact", { parent_id = 0, target_id = 21 }) end
	bullet() ; bullet()                                        -- goes right through: two impacts, one hit
	H.clock = H.clock + 16 ; H.fire("actor_on_update") ; n.health = 0.7   -- worked out a frame later
	H.fire("npc_on_before_hit", n, { power = 0 }, 5, {})
	H.clock = H.clock + 16 ; H.fire("actor_on_update")
	eq(seen, 1) ; eq(f.strikes(21), 1) ; ok(core.get_limbs(21), "wound recorded")
	H.clock = H.clock + 60000 ; bullet() ; H.clock = H.clock + 500 ; H.fire("actor_on_update") ; eq(seen, 1, "no damage, no event")
	bullet() ; n.health = 0.5 ; H.fire("npc_on_hit_callback", n, 0.2, nil, db.actor, 5)
	H.clock = H.clock + 500 ; H.fire("actor_on_update") ; eq(seen, 1, "the engine reported this one") ; eq(f.strikes(21), 2)
	rawset(_G, "IsStalker", nil)
end)
