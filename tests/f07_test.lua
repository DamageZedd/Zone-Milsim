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
