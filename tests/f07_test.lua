-- F07 Contact Callouts tests (run via tests/run_tests.lua; harness is global H)
local test, eq, ok = H.test, H.eq, H.ok

local function v(x, y, z) return { x = x, y = y, z = z } end

-- actor with the engine methods F07 uses
local function make_actor(opts)
	opts = opts or {}
	local a = H.make_npc(0, { pos = opts.pos or v(0, 0, 0) })
	a._news, a._items = {}, opts.items or {}
	function a:direction() return opts.dir or v(0, 0, 1) end
	function a:object(sec) return self._items[sec] and {} or nil end
	function a:give_game_news(cap, text) table.insert(self._news, cap .. "|" .. text) end
	return a
end

local function make_mate(id, pos, enemy, opts)
	opts = opts or {}
	local n = H.make_npc(id, { pos = pos })
	n._enemy, n._sees = enemy, opts.sees ~= false
	function n:best_enemy() return self._enemy end
	function n:see() return self._sees end
	function n:character_name() return "Mate" .. id end
	function n:character_icon() return "ico" end
	return n
end

local function boot(mcm)
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core")
	core.on_game_start()
	local f = H.load_script("zm_f07_callouts")
	f.on_game_start()
	core.refresh_settings()
	return core, f
end

local function spotted(core)
	local got = {}
	core.on("contact_spotted", function(info) table.insert(got, info) end, "core")
	return got
end

local function start(mcm, actor_opts)
	local core, f = boot(mcm)
	local got = spotted(core)
	db.actor = make_actor(actor_opts)
	H.fire("actor_on_first_update")
	return core, f, got
end

test("f07 bearing cardinals and diagonals (+z north, +x east)", function()
	local _, f = boot()
	eq(f.bearing(0, 1), 0, "north")
	eq(f.bearing(1, 0), 90, "east")
	eq(f.bearing(0, -1), 180, "south")
	eq(f.bearing(-1, 0), 270, "west")
	eq(f.compass(f.bearing(1, 1)), "ne")
	eq(f.compass(f.bearing(-1, -1)), "sw")
	eq(f.compass(359), "n") ; eq(f.compass(23), "ne") ; eq(f.compass(22), "n")
end)

test("f07 clock positions", function()
	local _, f = boot()
	eq(f.clock(0), 12) ; eq(f.clock(90), 3) ; eq(f.clock(-90), 9)
	eq(f.clock(180), 6) ; eq(f.clock(14), 12) ; eq(f.clock(16), 1) ; eq(f.clock(375), 1)
end)

test("f07 distance rounding", function()
	local _, f = boot()
	eq(f.round_dist(8), nil, "close")
	eq(f.round_dist(47), 50) ; eq(f.round_dist(212), 200) ; eq(f.round_dist(238), 250)
	eq(f.round_dist(340), 350)
end)

test("f07 companion calls out a new contact once per cooldown", function()
	local core, f, got = start()
	make_mate(11, v(5, 0, 0), H.make_npc(50, { pos = v(100, 0, 100) }))
	H.add_companion_squad(1, { 11 })
	H.clock = 10000 ; f.scan(H.clock)
	eq(#got, 1, "one callout")
	eq(got[1].npc_id, 50) ; eq(got[1].by_id, 11) ; eq(got[1].dir_deg, 45)
	ok(math.abs(got[1].dist_m - 141.42) < 0.1, "distance")
	eq(#db.actor._news, 1, "news sent")
	ok(db.actor._news[1]:find("Mate11"), "caller named")
	H.clock = 20000 ; f.scan(H.clock)
	eq(#got, 1, "per-contact cooldown")
	H.clock = 41000 ; f.scan(H.clock)
	eq(#got, 2, "after cooldown")
end)

test("f07 global cooldown spaces callouts; skipped contact is called later", function()
	local core, f, got = start()
	make_mate(11, v(5, 0, 0), H.make_npc(50, { pos = v(0, 0, 50) }))
	make_mate(12, v(-5, 0, 0), H.make_npc(51, { pos = v(50, 0, 0) }))
	H.add_companion_squad(1, { 11, 12 })
	H.clock = 10000 ; f.scan(H.clock)
	eq(#got, 1, "only one per scan")
	H.clock = 12000 ; f.scan(H.clock)
	eq(#got, 1, "global cooldown")
	H.clock = 14500 ; f.scan(H.clock)
	eq(#got, 2, "second contact after gap")
	ok(got[1].npc_id ~= got[2].npc_id, "different contacts")
end)

test("f07 range: voice only nearby, radio extends", function()
	local core, f, got = start()
	make_mate(11, v(200, 0, 0), H.make_npc(50, { pos = v(250, 0, 0) }))
	H.add_companion_squad(1, { 11 })
	H.clock = 10000 ; f.scan(H.clock)
	eq(#got, 0, "out of voice range")
	db.actor._items.zm_f07_radio = true
	H.clock = 20000 ; f.scan(H.clock)
	eq(#got, 1, "radio")
end)

test("f07 ignores dead, unseen and too-far enemies", function()
	local core, f, got = start()
	make_mate(11, v(5, 0, 0), H.make_npc(50, { pos = v(0, 0, 50), alive = false }))
	make_mate(12, v(5, 0, 0), H.make_npc(51, { pos = v(0, 0, 50) }), { sees = false })
	make_mate(13, v(5, 0, 0), H.make_npc(52, { pos = v(0, 0, 900) }))
	H.add_companion_squad(1, { 11, 12, 13 })
	H.clock = 10000 ; f.scan(H.clock)
	eq(#got, 0)
end)

test("f07 clock mode uses player facing", function()
	local core, f, got = start({ ["zm/f07/use_clock"] = true }, { dir = v(1, 0, 0) }) -- facing east
	make_mate(11, v(5, 0, 0), H.make_npc(50, { pos = v(0, 0, 60) })) -- contact north
	H.add_companion_squad(1, { 11 })
	rawset(_G, "game", { translate_string = function(s)
		if s == "ui_st_zm_f07_clock" then return "%s o'clock" end
		return s
	end })
	H.clock = 10000
	local okk, err = pcall(f.scan, H.clock)
	rawset(_G, "game", nil)
	ok(okk, tostring(err))
	eq(#got, 1)
	ok(db.actor._news[1]:find("9 o'clock"), "north while facing east = 9 o'clock: " .. db.actor._news[1])
end)

test("f07 disabled feature does not call out (tick gated)", function()
	local core, f, got = start({ ["zm/core/f07_enabled"] = false })
	make_mate(11, v(5, 0, 0), H.make_npc(50, { pos = v(0, 0, 50) }))
	H.add_companion_squad(1, { 11 })
	H.clock = 10000 ; H.fire("actor_on_update")
	eq(#got, 0)
end)

-- ------------------------------------------------------------ order, dot, hearing
-- NPC with relations by id (2 = enemy) that records what it was told.
local function make_soldier(id, pos, foes, opts)
	local n = make_mate(id, pos, nil, opts)
	n._alive = not (opts and opts.dead)
	n.told, n.gw = {}, {}
	function n:relation(o) return foes[o:id()] and 2 or 0 end
	function n:make_object_visible_somewhen(o) self.told[o:id()] = "seen" end
	function n:enable_memory_object(o, on) if on and self.told[o:id()] then self.told[o:id()] = "known" end end
	function n:force_set_goodwill(v, o) self.gw[o:id()] = v end
	return n
end

local function online(...)
	db.OnlineStalkers = { ... }
	rawset(_G, "IsStalker", function() return true end)
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) table.insert(actor_menu.msgs, s) end })
end

local function engine_off()
	for _, k in ipairs({ "IsStalker", "actor_menu", "device", "ray_pick", "zm_f07_dot_ui" }) do rawset(_G, k, nil) end
	db.OnlineStalkers = nil
end

local function clean(name, fn)
	test(name, function()
		local okk, err = pcall(fn)
		engine_off()
		if not okk then error(err, 0) end
	end)
end

clean("f07 suppressive fire: every responding companion learns the enemies near the mark only", function()
	local core, f = start()
	H.add_companion_squad(1, { 11, 12, 13 })
	local a = make_soldier(11, v(5, 0, 0), { [50] = true, [51] = true, [52] = true })
	local b = make_soldier(12, v(-5, 0, 0), {})
	local far = make_soldier(13, v(500, 0, 0), { [50] = true })
	local e = make_soldier(50, v(0, 0, 105), { [0] = true })
	make_soldier(51, v(0, 0, 140), { [0] = true })              -- too far from the mark
	make_soldier(52, v(0, 0, 100), { [0] = true }, { dead = true })
	make_soldier(53, v(0, 0, 100), {})                          -- neutral to everybody
	online(11, 12, 13, 50, 51, 52, 53)
	local ev
	core.on("f07_suppress_order", function(x) ev = x end, "core")
	eq(f.order_suppressive_fire(v(0, 0, 100)), 2)
	eq(a.told[50], "known") ; eq(b.told[50], "known") ; eq(far.told[50], nil, "out of voice range")
	eq(a.told[51], nil) ; eq(a.told[52], nil) ; eq(a.told[53], nil)
	eq(a.gw[50], nil, "already hostile") ; eq(b.gw[50], -3000, "made hostile") ; eq(e.gw[12], -3000)
	eq(#ev.enemies, 1) ; eq(ev.enemies[1], 50)
	local with = actor_menu.msgs[1]
	-- marked enemies count as enemies at any distance, for companions only and for a while
	local first = ev.enemies[1] ; local foe = H.objects[first]
	local function eval(who) local fl = { override = false, result = false } ; H.fire("on_enemy_eval", who, foe, fl) ; return fl.result end
	local mate = H.objects[core.get_companions()[1]]
	eq(eval(mate), true) ; eq(eval(H.make_npc(900)), false)
	H.clock = H.clock + 15000 ; eq(eval(mate), false)
	eq(f.order_suppressive_fire(v(0, 0, 300)), 2, "answered with nobody there")
	eq(#ev.enemies, 0)
	eq(actor_menu.msgs[2], with, "the answer does not give enemies away")
end)

clean("f07 suppressive fire: the mark comes from a ray up to 1000 m, set up through setters", function()
	local core, f = start()
	H.add_companion_squad(1, { 11 })
	make_soldier(11, v(5, 0, 0), {})
	online(11)
	local ray, dist
	rawset(_G, "device", function() return { cam_pos = v(0, 2, 0), cam_dir = v(0, 0, 1) } end)
	rawset(_G, "ray_pick", function(...)
		eq(select("#", ...), 0, "no constructor arguments")
		ray = {}
		for _, k in ipairs({ "position", "direction", "flags", "range", "ignore_object" }) do
			ray["set_" .. k] = function(self, x) self[k] = x end
		end
		function ray:query() return dist ~= nil end
		function ray:get_distance() return dist end
		return ray
	end)
	local ev
	core.on("f07_suppress_order", function(x) ev = x end, "core")
	eq(f.order_suppressive_fire(), 0, "sky") ; eq(ev, nil)
	dist = 420
	eq(f.order_suppressive_fire(), 1)
	eq(ev.pos.z, 420) ; eq(ev.pos.y, 2)
	eq(ray.range, 1000) ; eq(ray.flags, 3) ; eq(ray.ignore_object, db.actor)
end)

clean("f07 suppressive fire: an unseen enemy is not reported because of the order", function()
	local core, f, got = start({ ["zm/f07/need_sight"] = false })
	H.add_companion_squad(1, { 11 })
	local a = make_soldier(11, v(5, 0, 0), { [50] = true }, { sees = false })
	local e = make_soldier(50, v(0, 0, 100), { [0] = true })
	online(11, 50)
	H.clock = 10000
	f.order_suppressive_fire(v(0, 0, 100))
	a._enemy = e
	f.scan(H.clock) ; eq(#got, 0, "known from the order only")
	a._sees = true
	f.scan(H.clock) ; eq(#got, 1, "seen now")
end)

clean("f07 a radio report leaves a dot where the enemy was; a shout does not", function()
	local shown
	local _, f, got = start(nil, { items = { zm_f07_radio = true } })
	rawset(_G, "zm_f07_dot_ui", { show = function(on) shown = on end })
	local pos = v(250, 0, 0)
	local e = H.make_npc(50, { pos = pos })
	make_mate(11, v(200, 0, 0), e)
	H.add_companion_squad(1, { 11 })
	H.clock = 10000 ; f.scan(H.clock)
	eq(#got, 1) ; eq(#f.contact_dots(), 1) ; eq(shown, true)
	pos.x = 280
	eq(f.contact_dots()[1].x, 250, "does not follow")
	H.clock = 17900 ; eq(#f.contact_dots(), 1)
	H.clock = 18100 ; H.fire("actor_on_update")
	eq(#f.contact_dots(), 0) ; eq(shown, false)

	_, f, got = start()
	make_mate(12, v(5, 0, 0), H.make_npc(51, { pos = v(50, 0, 0) }))
	H.add_companion_squad(1, { 12 })
	H.clock = 60000 ; f.scan(H.clock)
	eq(#got, 1) ; eq(#f.contact_dots(), 0, "voice: words only")
end)

clean("f07 contact_dot off: no dot", function()
	local _, f, got = start({ ["zm/f07/contact_dot"] = false }, { items = { zm_f07_radio = true } })
	make_mate(11, v(200, 0, 0), H.make_npc(50, { pos = v(250, 0, 0) }))
	H.add_companion_squad(1, { 11 })
	H.clock = 10000 ; f.scan(H.clock)
	eq(#got, 1) ; eq(#f.contact_dots(), 0)
end)

clean("f07 ringing ears: shouts are lost, noticed every 30 s, and cost no cooldown", function()
	local core, f, got = start()
	online()
	make_mate(11, v(5, 0, 0), H.make_npc(50, { pos = v(0, 0, 50) }))
	H.add_companion_squad(1, { 11 })
	zm_f13_hearing.add_blast(1.0, false)
	H.clock = 10000 ; f.scan(H.clock)
	H.clock = 12000 ; f.scan(H.clock)
	eq(#got, 0) ; eq(#actor_menu.msgs, 2, "ringing message and one notice")
	H.clock = 41000 ; f.scan(H.clock)
	eq(#actor_menu.msgs, 3, "again after 30 s")
	zm_f13_hearing.zm_feature.on_disable()          -- ears are fine again
	H.clock = 41100 ; f.scan(H.clock)
	eq(#got, 1, "heard at once")
end)

clean("f07 ringing ears: radio only with the ComTac; F13 off hears everything", function()
	local core, f, got = start(nil, { items = { zm_f07_radio = true } })
	online()
	make_mate(11, v(200, 0, 0), H.make_npc(50, { pos = v(250, 0, 0) }))
	H.add_companion_squad(1, { 11 })
	zm_f13_hearing.add_blast(1.0, false)
	H.clock = 10000 ; f.scan(H.clock) ; eq(#got, 0)
	db.actor._items.zm_comtac = true
	H.clock = 11000 ; f.scan(H.clock) ; eq(#got, 1)
	eq(f.can_hear(false), false, "a shout is still lost")
	H.mcm_values["zm/core/f13_enabled"] = false
	core.refresh_settings()
	eq(f.can_hear(false), true)
end)

clean("f07 suppressive fire: an enemy reported long ago is not given away either", function()
	local core, f, got = start({ ["zm/f07/need_sight"] = false })
	H.add_companion_squad(1, { 11 })
	local a = make_soldier(11, v(5, 0, 0), { [50] = true }, { sees = false })
	local e = make_soldier(50, v(0, 0, 100), { [0] = true })
	online(11, 50)
	a._enemy = e
	H.clock = 10000 ; f.scan(H.clock) ; eq(#got, 1)
	H.clock = 600000
	f.order_suppressive_fire(v(0, 0, 100))
	f.scan(H.clock) ; eq(#got, 1)
end)

clean("f07 ringing ears: the radio answer to a laser ping is lost without the ComTac", function()
	local _, f = start(nil, { items = { zm_f07_radio = true } })
	online()
	make_mate(11, v(5, 0, 0))
	H.add_companion_squad(1, { 11 })
	zm_f13_hearing.add_blast(1.0, false)
	eq(f.on_vector21_lased({ range = 300, azimuth = 10, now = 10000 }), false)
	db.actor._items.zm_comtac = true
	eq(f.on_vector21_lased({ range = 300, azimuth = 10, now = 10100 }), true, "no cooldown from the lost one")
end)

test("f07 the spotter calls a kill and a hit that did not kill, once, and not up close", function()
	local core, f = start({}, { items = {} })
	IsStalker, IsMonster = function(o) return o._foe == true or o._mate == true end, function() return false end
	local mate = make_mate(41, v(3, 0, 0)) ; mate._mate = true ; H.objects[41] = mate ; H.add_companion_squad(1, { 41 })
	H.load_script("zm_f06_rangefinding").on_game_start()
	local calls = {}
	core.on("f07_kill_called", function(id) calls[#calls + 1] = "down " .. id end, "core") ; core.on("f07_hit_called", function(id) calls[#calls + 1] = "up " .. id end, "core")
	local function foe(id, d) local n = H.make_npc(id, { pos = v(0, 0, d) }) ; n._foe, n._up = true, true ; function n:alive() return self._up end ; H.objects[id] = n ; return n end
	local function run(ms) for _ = 1, ms / 100 do H.clock = H.clock + 100 ; H.fire("actor_on_update") end end
	local a, b, c = foe(61, 300), foe(62, 200), foe(63, 15)
	H.fire("bullet_on_impact", { parent_id = 0, target_id = 61 }) ; a._up = false ; run(300) ; eq(calls[1], "down 61") ; ok(db.actor._news[#db.actor._news]:find("Mate41", 1, true))
	H.fire("bullet_on_impact", { parent_id = 0, target_id = 62 }) ; ok(f.calls_hit(62)) ; run(1000) ; eq(calls[2], "up 62") ; run(500) ; eq(#calls, 2, "once")
	b._up = false ; run(300) ; eq(calls[3], "down 62", "bled out a moment later")
	H.fire("bullet_on_impact", { parent_id = 0, target_id = 63 }) ; c._up = false ; run(1000) ; eq(#calls, 3, "too near to need it")
	H.fire("bullet_on_impact", { parent_id = 7, target_id = 62 }) ; run(1000) ; eq(#calls, 3, "not your bullet")
	IsStalker, IsMonster = nil, nil
end)
