-- F04 Drag Wounded tests (auto-run by run_tests.lua; harness is global H).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local saved = {}
local function set_global(k, v)
	if saved[k] == nil then saved[k] = { v = rawget(_G, k) } end
	rawset(_G, k, v)
end
local function restore_globals()
	for k, s in pairs(saved) do rawset(_G, k, s.v) end
	saved = {}
end

local function vec(x, y, z) return { x = x or 0, y = y or 0, z = z or 0 } end

-- Engine adapter recorder: every effect is tracked per npc id.
local fx
local function fake_engine(f04, opts)
	opts = opts or {}
	fx = { hidden = {}, nocollide = {}, hold = {}, placed = {}, proxies = 0, actor = false,
		anim_ok = opts.anim_ok ~= false, hand = vec(1, 0, 0), grip = vec(1, 0, 1) }
	local E = f04.E
	E.anim_ok = function() return fx.anim_ok end
	E.hide = function(npc, b) fx.hidden[npc:id()] = b or nil end
	E.collide = function(npc, b) fx.nocollide[npc:id()] = (not b) or nil end
	E.hold = function(npc, b) fx.hold[npc:id()] = b or nil end
	E.proxy_create = function(npc) fx.proxies = fx.proxies + 1 ; return { npc = npc:id() } end
	E.proxy_remove = function(att) if att then fx.proxies = fx.proxies - 1 end end
	E.proxy_grip_pos = function() return fx.grip end
	E.place = function(npc, pos) fx.placed[npc:id()] = pos end
	E.actor_effects = function(b) fx.actor = b end
	E.hand_pos = function() return fx.hand end
	E.is_enemy = function(npc) return npc._enemy == true end
	E.msg = function() end
end

local function boot(mcm, opts)
	H.set_mcm(mcm or {})
	set_global("DIK_keys", { DIK_J = 36 })
	local core = H.load_script("zm_core") ; core.on_game_start()
	local f04 = H.load_script("zm_f04_drag") ; f04.on_game_start()
	fake_engine(f04, opts)
	db.actor = H.make_npc(0)
	db.actor.health = 1
	H.fire("actor_on_first_update")
	return core, f04
end

local function npc(id, o)
	o = o or {}
	local n = H.make_npc(id, { pos = o.pos or vec(1, 0, 0), wounded = o.wounded, alive = o.alive })
	n._enemy = o.enemy
	return n
end

local function target(obj)
	local lvl = {}
	for k, v in pairs(level) do lvl[k] = v end
	lvl.get_target_obj = function() return obj end
	set_global("level", lvl)
end

local function tick(n) for _ = 1, (n or 1) do H.clock = H.clock + 50 ; H.fire("actor_on_update") end end

local function T(name, fn)
	test("f04: " .. name, function()
		local ok_, err = pcall(fn)
		restore_globals()
		db.actor = nil
		if not ok_ then error(err, 0) end
	end)
end

local function assert_restored(id)
	ok(not fx.hidden[id], "npc visible again")
	ok(not fx.nocollide[id], "collision back on")
	ok(not fx.hold[id], "movement hold cleared")
	eq(fx.proxies, 0, "proxy removed")
	eq(fx.actor, false, "actor effects off")
end

T("can_drag: downed or wounded yes, healthy/dead/far/actor no", function()
	local core, f04 = boot()
	local a = npc(5) ; core.mark_npc_downed(5, true, {})
	ok(f04.can_drag(a), "downed")
	ok(f04.can_drag(npc(6, { wounded = true })), "vanilla wounded")
	ok(not f04.can_drag(npc(7)), "healthy")
	ok(not f04.can_drag(npc(8, { wounded = true, alive = false })), "dead")
	ok(not f04.can_drag(npc(9, { wounded = true, pos = vec(10, 0, 0) })), "too far")
	ok(not f04.can_drag(db.actor), "actor")
end)

T("friendly_only blocks enemies", function()
	local _, f04 = boot({ ["zm/f04/friendly_only"] = true })
	ok(not f04.can_drag(npc(5, { wounded = true, enemy = true })), "enemy blocked")
	ok(f04.can_drag(npc(6, { wounded = true })), "neutral ok")
end)

T("key grabs crosshair target, applies effects; second press releases", function()
	local core, f04 = boot()
	local a = npc(5, { wounded = true })
	target(a)
	local started, ended
	core.on("f04_drag_start", function(id) started = id end, "core")
	core.on("f04_drag_end", function(id, why) ended = why end, "core")
	H.fire("on_key_press", 36)
	ok(f04.is_dragging(), "dragging")
	eq(f04.target_id(), 5)
	eq(started, 5)
	ok(fx.hidden[5] and fx.nocollide[5] and fx.hold[5], "npc hidden, no collision, held")
	eq(fx.proxies, 1, "proxy created")
	eq(fx.actor, true, "actor effects on")
	tick(2)
	ok(fx.placed[5] == fx.grip, "npc kept at proxy grip")
	H.fire("on_key_press", 36)
	ok(not f04.is_dragging(), "released")
	eq(ended, "key")
	assert_restored(5)
	ok(fx.placed[5] == fx.grip, "released at proxy position")
end)

T("no target under crosshair: nothing happens", function()
	local _, f04 = boot()
	target(npc(5))
	H.fire("on_key_press", 36)
	ok(not f04.is_dragging())
	eq(fx.proxies, 0)
end)

T("release on target death restores npc", function()
	local _, f04 = boot()
	local a = npc(5, { wounded = true })
	ok(f04.grab(a))
	a._alive = false
	tick()
	ok(not f04.is_dragging())
	assert_restored(5)
end)

T("release when target despawns", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	H.objects[5] = nil
	tick()
	ok(not f04.is_dragging())
	eq(fx.proxies, 0)
	eq(fx.actor, false)
end)

T("release when target is revived (no longer wounded)", function()
	local core, f04 = boot()
	local a = npc(5) ; core.mark_npc_downed(5, true, {})
	ok(f04.grab(a))
	core.mark_npc_downed(5, false)
	tick()
	ok(not f04.is_dragging())
	assert_restored(5)
end)

T("save releases first", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	local t = {}
	f04.zm_feature.save(t)
	ok(not f04.is_dragging())
	assert_restored(5)
	eq(t.v, 1)
end)

T("disable releases", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	f04.zm_feature.on_disable()
	ok(not f04.is_dragging())
	assert_restored(5)
end)

T("actor downed releases", function()
	local core, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	core.set_actor_downed(true, {})
	ok(not f04.is_dragging())
	assert_restored(5)
end)

T("hit above threshold releases, small hit does not", function()
	local _, f04 = boot({ ["zm/f04/release_on_hit"] = 0.15 })
	ok(f04.grab(npc(5, { wounded = true })))
	db.actor.health = 0.9 ; tick()
	ok(f04.is_dragging(), "0.1 lost keeps drag")
	db.actor.health = 0.7 ; tick()
	ok(not f04.is_dragging(), "0.3 lost releases")
end)

T("snag: npc far from the hand releases", function()
	local _, f04 = boot()
	local a = npc(5, { wounded = true })
	ok(f04.grab(a))
	fx.grip = vec(9, 0, 0) -- placement can't follow (e.g. no navmesh)
	fx.hand = vec(1, 0, 0)
	tick()
	ok(not f04.is_dragging())
	assert_restored(5)
end)

T("fallback without animations: no proxy, never hidden, follows hand", function()
	local _, f04 = boot(nil, { anim_ok = false })
	ok(f04.grab(npc(5, { wounded = true })))
	eq(fx.proxies, 0, "no proxy")
	ok(not fx.hidden[5], "visible")
	tick()
	ok(fx.placed[5] ~= nil, "placed behind hand")
	f04.release("key")
	assert_restored(5)
end)

T("level change (net destroy) releases", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	H.fire("actor_on_net_destroy")
	ok(not f04.is_dragging())
	assert_restored(5)
end)
