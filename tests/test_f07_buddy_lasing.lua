-- Offline tests for F06/F07 Squad Radio Net, Buddy Lasing & Bearing Callouts (loaded by tests/run_tests.lua).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "DIK_keys", "rq_target", "actor_menu", "game", "device", "ray_pick", "ranks" }

local function v(x, y, z) return { x = x, y = y, z = z } end

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
end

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
	local n = H.make_npc(id, { pos = pos, alive = opts.alive })
	n._enemy, n._sees, n._items = enemy, opts.sees ~= false, opts.items
	function n:best_enemy() return self._enemy end
	function n:see() return self._sees end
	function n:character_name() return "Mate" .. id end
	function n:character_icon() return "ico" end
	if n._items then
		function n:object(sec) return self._items[sec] and {} or nil end
	end
	return n
end

local function setup(opts)
	opts = opts or {}
	H.reset()
	H.set_mcm(opts.mcm or {})
	rawset(_G, "DIK_keys", H.enum({ DIK_HOME = 199, DIK_END = 207, DIK_INSERT = 210, DIK_SEMICOLON = 39 }))
	rawset(_G, "rq_target", { rqtBoth = 3 })
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	rawset(_G, "game", { translate_string = function(id) return id end })
	rawset(_G, "ranks", { get_obj_rank_name = function() return "veteran" end })
	rawset(_G, "device", function()
		return {
			cam_pos = opts.cam_pos or v(0, 1.6, 0),
			cam_dir = opts.cam_dir or v(0, 0, 1),
		}
	end)
	rawset(_G, "ray_pick", function()
		return { query = function() return true end, get_distance = function() return opts.ray_dist or 420 end }
	end)

	db.actor = make_actor({ items = opts.items or {}, dir = opts.dir })
	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f06_rangefinding").on_game_start()
	H.load_script("zm_f07_callouts").on_game_start()
	zm_core.refresh_settings()
	H.fire("actor_on_first_update")
	zm_f06_rangefinding.looking = function() return opts.items ~= nil and opts.items.zm_f06_lrf_pro == true end
end

test("f06 Vector 21 emits vector21_lased with range, azimuth, incline, and pos", function()
	-- Aim NE (45 deg) with upward incline
	local inv_sqrt2 = 0.70710678
	setup({
		items = { zm_f06_lrf_pro = true },
		cam_dir = v(inv_sqrt2 * 0.99, 0.141, inv_sqrt2 * 0.99),
		ray_dist = 500,
	})
	local lased
	zm_core.on("vector21_lased", function(e) lased = e end, "core")
	local src = zm_f06_rangefinding.request_range()
	eq(src, "rangefinder_pro")
	ok(lased ~= nil, "vector21_lased emitted")
	eq(lased.azimuth, 45)
	ok(lased.range > 480 and lased.range <= 500, "horizontal range computed")
	ok(lased.incline > 7 and lased.incline < 9, "incline degrees computed")
	ok(type(lased.pos) == "table" and lased.pos.x > 300 and lased.pos.z > 300, "world pos computed")

	-- Standard LRF does NOT emit vector21_lased
	setup({ items = { zm_f06_rangefinder = true }, ray_dist = 300 })
	local lased2
	zm_core.on("vector21_lased", function(e) lased2 = e end, "core")
	local src2 = zm_f06_rangefinding.request_range()
	eq(src2, "rangefinder")
	eq(lased2, nil)
	done()
end)

test("f07 buddy lasing: nearest alive companion on radio net acknowledges Vector 21 lase", function()
	local inv_sqrt2 = 0.70710678
	setup({
		items = { zm_f06_lrf_pro = true, zm_f07_radio = true },
		cam_dir = v(inv_sqrt2, 0, inv_sqrt2),
		ray_dist = 420,
	})
	-- Dead close companion, distant companion without radio, medium companion WITH radio
	make_mate(11, v(5, 0, 0), nil, { alive = false, items = { zm_f07_radio = true } })
	make_mate(12, v(15, 0, 0), nil, { items = {} })
	make_mate(13, v(35, 0, 0), nil, { items = { zm_f07_radio = true } })
	H.add_companion_squad(1, { 11, 12, 13 })

	local acks = {}
	zm_core.on("f07_buddy_lase_ack", function(e) acks[#acks + 1] = e end, "core")

	H.clock = 10000
	zm_f06_rangefinding.request_range()
	eq(#acks, 1, "buddy lase acknowledged")
	eq(acks[1].by_id, 13, "prefers alive companion carrying zm_f07_radio")
	eq(acks[1].azimuth, 45)
	eq(acks[1].range, 420)
	ok(#db.actor._news == 1, "radio news delivered")
	ok(db.actor._news[1]:find("BRG 045", 1, true), "news includes BRG 045")
	ok(db.actor._news[1]:find("420", 1, true), "news includes range")
	done()
end)

test("f07 buddy lasing cooldown prevents spam and requires radio", function()
	setup({
		items = { zm_f06_lrf_pro = true, zm_f07_radio = true },
		cam_dir = v(1, 0, 0),
		ray_dist = 300,
	})
	make_mate(11, v(20, 0, 0), nil)
	H.add_companion_squad(1, { 11 })

	local acks = {}
	zm_core.on("f07_buddy_lase_ack", function(e) acks[#acks + 1] = e end, "core")

	H.clock = 10000
	zm_f06_rangefinding.request_range()
	eq(#acks, 1)

	-- Rapid re-lase within 8 s cooldown -> ignored
	H.clock = 14000
	zm_f06_rangefinding.request_range()
	eq(#acks, 1, "cooldown gated")

	-- After cooldown -> fires again
	H.clock = 19000
	zm_f06_rangefinding.request_range()
	eq(#acks, 2, "fires after cooldown")

	-- Without radio -> no ack
	db.actor._items.zm_f07_radio = nil
	H.clock = 30000
	zm_f06_rangefinding.request_range()
	eq(#acks, 2, "no ack without tactical radio")
	done()
end)

test("f07 radio contact callouts include BRG 045 when actor carries Vector 21 or Kestrel", function()
	-- 1. With Vector 21 + Radio (companion at 200 m > voice_m)
	setup({ items = { zm_f07_radio = true, zm_f06_lrf_pro = true } })
	make_mate(11, v(200, 0, 0), H.make_npc(50, { pos = v(100, 0, 100) })) -- enemy NE (045)
	H.add_companion_squad(1, { 11 })
	H.clock = 10000
	zm_f07_callouts.scan(H.clock)
	eq(#db.actor._news, 1)
	ok(db.actor._news[1]:find("[Radio]", 1, true), "radio prefix present")
	ok(db.actor._news[1]:find("BRG 045", 1, true), "BRG 045 present with Vector 21: " .. db.actor._news[1])

	-- 2. With Kestrel + Radio (companion at 200 m > voice_m)
	setup({ items = { zm_f07_radio = true, zm_kestrel = true } })
	make_mate(11, v(200, 0, 0), H.make_npc(50, { pos = v(100, 0, 0) })) -- enemy E (090)
	H.add_companion_squad(1, { 11 })
	H.clock = 10000
	zm_f07_callouts.scan(H.clock)
	eq(#db.actor._news, 1)
	ok(db.actor._news[1]:find("BRG 090", 1, true), "BRG 090 present with Kestrel: " .. db.actor._news[1])

	-- 3. Radio ONLY (no Vector 21 or Kestrel) -> no BRG
	setup({ items = { zm_f07_radio = true } })
	make_mate(11, v(200, 0, 0), H.make_npc(50, { pos = v(100, 0, 100) }))
	H.add_companion_squad(1, { 11 })
	H.clock = 10000
	zm_f07_callouts.scan(H.clock)
	eq(#db.actor._news, 1)
	ok(not db.actor._news[1]:find("BRG", 1, true), "no BRG without Vector 21 or Kestrel")

	-- 4. Voice range (within 60 m) even with Vector 21 -> no [Radio], no BRG
	setup({ items = { zm_f07_radio = true, zm_f06_lrf_pro = true } })
	make_mate(11, v(10, 0, 0), H.make_npc(50, { pos = v(100, 0, 100) }))
	H.add_companion_squad(1, { 11 })
	H.clock = 10000
	zm_f07_callouts.scan(H.clock)
	eq(#db.actor._news, 1)
	ok(not db.actor._news[1]:find("BRG", 1, true), "no BRG on voice callout")
	done()
end)

test("f07 nextwave buddy lasing XML strings exist and are pure ASCII windows-1251", function()
	local f = assert(io.open(H.TEXT_DIR .. "st_zm_nextwave.xml", "r"))
	local xml = f:read("*a")
	f:close()
	ok(xml:find("windows%-1251") ~= nil, "windows-1251 header")
	ok(not xml:find("[\128-\255]"), "pure ASCII")
	ok(xml:find('id="ui_st_zm_f07_brg_fmt"', 1, true) ~= nil, "missing brg fmt string")
	ok(xml:find('id="ui_st_zm_f07_lase_ack"', 1, true) ~= nil, "missing lase ack string")
end)
