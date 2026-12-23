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
		anim_ok = opts.anim_ok ~= false, anims = {}, crouch = false, offsets = {},
		actor_xf = { x = 0, y = 0, z = 0, h = 0 }, snap = nil }
	local E = f04.E
	E.anim_ok = function() return fx.anim_ok end
	E.hide = function(npc, b) fx.hidden[npc:id()] = b or nil end
	E.collide = function(npc, b) fx.nocollide[npc:id()] = (not b) or nil end
	E.hold = function(npc, b) fx.hold[npc:id()] = b or nil end
	E.proxy_create = function(npc) fx.proxies = fx.proxies + 1 ; return { npc = npc:id() } end
	E.proxy_remove = function(att) if att then fx.proxies = fx.proxies - 1 end end
	E.proxy_offset = function(att, x, y, z) table.insert(fx.offsets, { x = x, y = y, z = z }) end
	E.place = function(npc, pos) fx.placed[npc:id()] = pos ; npc._pos = fx.snap or pos end
	E.npc_pos = function(npc) return npc._pos or npc:position() end
	E.actor_effects = function(b) fx.actor = b end
	E.actor_xf = function() return fx.actor_xf end
	E.anim = function(phase, speed) table.insert(fx.anims, { phase = phase, speed = speed }) end
	E.crouch = function(b) fx.crouch = b end
	E.stop_moving = function() fx.stops = (fx.stops or 0) + 1 end
	E.yaw = function(obj) return obj._yaw end
	E.proxy_yaw = function(att, y) fx.yaws = fx.yaws or {} ; table.insert(fx.yaws, y) end
	E.face = function(npc, y) fx.faced = y end
	E.is_enemy = function(npc) return npc._enemy == true end
	E.msg = function() end
end

local function boot(mcm, opts)
	mcm = mcm or {}
	if mcm["zm/f04/key"] == nil then mcm["zm/f04/key"] = 66 end      -- unbound by default
	H.set_mcm(mcm)
	set_global("DIK_keys", H.enum({ DIK_F8 = 66 }))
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

local function tick(n, step) for _ = 1, (n or 1) do H.clock = H.clock + (step or 50) ; H.fire("actor_on_update") end end
local function run_ms(ms) tick(math.ceil(ms / 50)) end
local function last_anim() return fx.anims[#fx.anims] end
local function phases()
	local t = {}
	for _, a in ipairs(fx.anims) do t[#t + 1] = a.phase end
	return table.concat(t, ",")
end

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
	eq(fx.crouch, false, "crouch released")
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

T("grab plays grab, then pull loop; key plays release, then restores", function()
	local core, f04 = boot()
	target(npc(5, { wounded = true }))
	local started, ended
	core.on("f04_drag_start", function(id) started = id end, "core")
	core.on("f04_drag_end", function(id, why) ended = why end, "core")
	H.fire("on_key_press", 66)
	ok(f04.is_dragging(), "dragging")
	eq(f04.target_id(), 5) ; eq(started, 5)
	eq(f04.phase(), "grab")
	ok(fx.hidden[5] and fx.nocollide[5] and fx.hold[5], "npc hidden, no collision, held")
	eq(fx.proxies, 1, "proxy created")
	eq(fx.actor, true, "actor effects on")
	eq(last_anim().phase, "grab")
	run_ms(f04.GRAB_MS + 50)
	eq(f04.phase(), "pull")
	eq(fx.crouch, true, "crouch forced while pulling")
	eq(last_anim().phase, "pull")
	H.fire("on_key_press", 66)
	eq(f04.phase(), "release")
	eq(last_anim().phase, "release")
	ok(f04.is_dragging(), "still attached during release motion")
	run_ms(f04.RELEASE_MS + 50)
	ok(not f04.is_dragging(), "released")
	eq(ended, "key")
	assert_restored(5)
	eq(phases(), "grab,pull,release")
end)

T("grab eases the proxy from the npc spot to the paired offset", function()
	local _, f04 = boot({ ["zm/f04/grip_z"] = 0 })
	ok(f04.grab(npc(5, { wounded = true, pos = vec(0, 0, 1.8) })))
	tick()
	local first = fx.offsets[1]
	ok(first and math.abs(first.z - 1.8) < 0.05, "starts at the npc's own spot")
	run_ms(f04.EASE_MS + 100)
	local p = fx.offsets[#fx.offsets]
	ok(math.abs(p.x - f04.PAIR_X) < 1e-6 and math.abs(p.z - f04.PAIR_Z) < 1e-6, "ends at paired offset")
end)

T("pull loop speed follows backwards walking speed", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	run_ms(f04.GRAB_MS + 50)
	-- walk backwards at 0.667 m/s for a cycle (z decreasing, facing +z)
	for _ = 1, 30 do
		fx.actor_xf = { x = 0, y = 0, z = fx.actor_xf.z - 0.667 * 0.05, h = 0 }
		tick()
	end
	local a = last_anim()
	eq(a.phase, "pull")
	ok(a.speed and math.abs(a.speed - 1) < 0.1, "speed ~1 at authored pace, got " .. tostring(a.speed))
end)

T("npc kept at the paired root while pulling", function()
	local _, f04 = boot({ ["zm/f04/grip_z"] = 0 })
	local a = npc(5, { wounded = true })
	ok(f04.grab(a))
	run_ms(f04.GRAB_MS + 50)
	fx.actor_xf = { x = 2, y = 0, z = 3, h = 0 }
	tick()
	local p = fx.placed[5]
	ok(math.abs(p.x - (2 + f04.PAIR_X)) < 1e-6 and math.abs(p.z - (3 + f04.PAIR_Z)) < 1e-6, "placed at actor + pair")
end)

T("no target under crosshair: nothing happens", function()
	local _, f04 = boot()
	target(npc(5))
	H.fire("on_key_press", 66)
	ok(not f04.is_dragging())
	eq(fx.proxies, 0)
end)

T("release on target death restores npc immediately", function()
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

T("save releases first, with no release motion", function()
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

T("snag: npc can't follow (no navmesh) releases", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	run_ms(f04.GRAB_MS + 50)
	fx.snap = vec(20, 0, 20)
	tick() ; tick()
	ok(not f04.is_dragging())
	assert_restored(5)
end)

T("fallback without animations: no proxy, never hidden, no motions, follows", function()
	local _, f04 = boot(nil, { anim_ok = false })
	ok(f04.grab(npc(5, { wounded = true })))
	eq(fx.proxies, 0, "no proxy")
	ok(not fx.hidden[5], "visible")
	eq(f04.phase(), "pull", "straight to pulling")
	tick()
	ok(fx.placed[5] ~= nil, "placed in front")
	eq(#fx.anims, 0, "no custom motions")
	H.fire("on_key_press", 66)
	ok(not f04.is_dragging(), "key releases at once")
	assert_restored(5)
end)

T("ground_pos keeps exact x/z and takes only the mesh height", function()
	local _, f04 = boot()
	local g = f04.ground_pos(vec(1.23, 5, 4.56), vec(1.5, 2, 4.9))
	eq(g.x, 1.23) ; eq(g.y, 2) ; eq(g.z, 4.56)
	local h = f04.ground_pos(vec(1, 5, 2), nil)
	eq(h.y, 5)
end)

T("held movement keys are let go at grab and at release", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	eq(fx.stops, 1, "at grab")
	run_ms(f04.GRAB_MS + 50)
	f04.release("key")
	eq(fx.stops, 2, "at release")
end)

T("grab turns the body from its own heading to yours; release faces the npc", function()
	local _, f04 = boot()
	local a = npc(5, { wounded = true }) ; a._yaw = 1.0
	ok(f04.grab(a))
	tick()
	ok(math.abs(fx.yaws[1] - 1.0) < 0.05, "starts at npc heading")
	run_ms(f04.EASE_MS + 100)
	ok(math.abs(fx.yaws[#fx.yaws]) < 1e-6, "ends aligned")
	f04.release("save")
	eq(fx.faced, 0, "npc turned to the drag heading")
end)

T("fallback does not force a crouch", function()
	local _, f04 = boot(nil, { anim_ok = false })
	ok(f04.grab(npc(5, { wounded = true })))
	eq(fx.crouch, false)
end)

T("an error inside the update still restores the npc", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	f04.E.actor_xf = function() error("boom") end
	tick()
	ok(not f04.is_dragging())
	ok(not fx.hidden[5] and not fx.hold[5] and fx.proxies == 0, "restored")
end)

T("level change (net destroy) releases", function()
	local _, f04 = boot()
	ok(f04.grab(npc(5, { wounded = true })))
	H.fire("actor_on_net_destroy")
	ok(not f04.is_dragging())
	assert_restored(5)
end)
