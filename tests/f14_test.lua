-- Offline tests for F14 Call for fire, F15 Smoke, F16 After-action report.
local H = H
local test, eq, ok = H.test, H.eq, H.ok
local function near(a, b, tol, what) ok(math.abs(a - b) <= tol, (what or "") .. " " .. tostring(a) .. " vs " .. tostring(b)) end

-- A stand-in world for the mortar crew.
local function crew(o)
	H.reset() ; H.set_mcm({})
	H.load_script("zm_core").on_game_start()
	local F = H.load_script("zm_f14_fires") ; local E = F.E
	local w = { said = {}, money = 50000, hours = 5, look = true, radio = true, bursts = {}, ev = {}, rnd = 0.25, camp = false, now = 1000 }
	E.now = function() return w.now end ; E.gt = function(id) return ({ correction = "%s, %s", left = "Left", right = "Right", add = "add", drop = "drop", request = "request %d", danger_close = "danger %d", no_rounds = "wait %d", no_money = "money %d" })[id] or id end
	E.cfg = function(k) return ({ price = 15000, wait_h = 12 })[k] end ; E.random = function() return w.rnd end ; E.me = function() return 0, 0 end ; E.looking = function() return w.look end
	E.radio = function() return w.radio end ; E.outdoors = function() return not w.under end ; E.camp = function() return w.camp end ; E.money = function() return w.money end ; E.pay = function(n) w.money = w.money - n end
	E.hours = function() return w.hours end ; E.say = function(t) w.said[#w.said + 1] = t end ; E.friends_near = function() return w.friends end ; E.ground = function() return 1 end ; E.dust = function() end
	E.ready = function() return 7 end ; E.burst = function(_, x, y, z) w.bursts[#w.bursts + 1] = { x = x, z = z } end ; E.gone = function() w.gone = (w.gone or 0) + 1 end
	F.on_game_start()
	for _, n in ipairs({ "f14_called", "f14_corrected", "f14_effect", "f14_splash", "f14_done" }) do zm_core.on(n, function(...) w.ev[n] = (w.ev[n] or 0) + 1 ; w.last = ... end, "core") end
	function w.lase(x, z) zm_core.emit("vector21_lased", { pos = { x = x, y = 0, z = z } }) end
	function w.go(ms) for _ = 1, ms / 100 do w.now = w.now + 100 ; F.tick(w.now) end end
	function w.heard() return w.said[#w.said] end
	return F, w
end

test("f14: the key belongs to F07 unless the Vector 21 is up", function()
	local F, w = crew() ; w.look = false ; eq(F.call(), false) ; eq(#w.said, 0)
	w.look = true ; w.radio = false ; eq(F.call(), true) ; eq(w.heard(), "no_radio") ; eq(F.current(), nil)
end)
test("f14: refuses without a target, underground, too close, near friends, without money", function()
	local F, w = crew() ; F.call() ; eq(w.heard(), "lase_first")
	w.lase(0, 400) ; w.under = true ; F.call() ; eq(w.heard(), "no_sky") ; w.under = false
	w.friends = true ; F.call() ; eq(w.heard(), "friends") ; w.friends = false
	w.lase(0, 40) ; F.call() ; eq(w.heard(), "too_close") ; w.lase(0, 700) ; F.call() ; eq(w.heard(), "too_far")
	w.lase(0, 400) ; w.money = 100 ; F.call() ; eq(w.heard(), "money 15000") ; eq(w.money, 100) ; eq(F.current(), nil) ; eq(F.cooldown(), 0)
	w.money = 50000 ; w.now = w.now + 61000 ; F.call() ; eq(w.heard(), "lase_first", "an old target")
end)
test("f14: danger close has to be confirmed", function()
	local F, w = crew() ; w.lase(0, 120) ; F.call() ; eq(w.heard(), "danger 120") ; eq(F.current(), nil) ; eq(w.money, 50000)
	F.call() ; ok(F.current(), "confirmed") ; eq(w.money, 35000)
end)
test("f14: first round off, correction from the observer's place, then fire for effect", function()
	local F, w = crew() ; w.rnd = 0 ; w.lase(0, 450) ; F.call() ; F.call() ; eq(w.heard(), "on_the_way")
	w.go(18200) ; eq(#w.bursts, 1) ; near(w.bursts[1].x, 40, 0.1) ; near(w.bursts[1].z, 450, 0.1, "along x, to the right")
	eq(F.hint(), "h_lase") ; w.lase(42, 448) ; eq(F.hint(), "h_correct") ; w.rnd = 0.5 ; F.call() ; eq(w.heard(), "Left 40, add 0")
	w.go(18200) ; eq(#w.bursts, 2) ; near(w.bursts[2].x, 0, 5) ; near(w.bursts[2].z, 450, 5)
	w.lase(3, 454) ; eq(F.hint(), "h_effect") ; F.call() ; eq(w.heard(), "for_effect") ; w.go(28000) ; eq(#w.bursts, 8) ; eq(F.current(), nil) ; eq(w.heard(), "complete") ; eq(w.ev.f14_done, 1)
	for i = 3, 8 do local b = w.bursts[i] ; ok((b.x ^ 2 + (b.z - 450) ^ 2) ^ 0.5 < 20, "effect round " .. i) end
	w.go(9000) ; eq(w.gone, 8, "shells cleared away")
	w.lase(0, 450) ; F.call() ; eq(w.heard(), "wait 12") ; w.hours = 17.1 ; F.call() ; ok(F.current(), "new rounds")
end)
test("f14: correction directions for a target to the east", function()
	local F = crew() ; local r, a = F.deviation(0, 0, { x = 450, z = 30 }, { x = 500, z = 0 }) ; near(r, 30, 0.1) ; near(a, 50, 0.1)
end)
test("f14: the laser returns off the dust of a strike", function()
	local F = crew() ; F.E.column = { { x = 0, y = 0, z = 400, t = 0, n = 0 } } ; local p = { x = 0, y = 2, z = 0 }
	near(F.dust_range(p, { x = 0, y = 0.01, z = 1 }), 400, 1) ; eq(F.dust_range(p, { x = 0.03, y = 0.01, z = 1 }), nil, "beside it") ; eq(F.dust_range(p, { x = 0, y = 0.06, z = 1 }), nil, "above it") ; eq(F.dust_range(p, { x = 0, y = 0, z = -1 }), nil, "behind")
end)
test("f14: in the camp it is free and always ready; the wait is saved", function()
	local F, w = crew() ; w.camp = true ; w.lase(0, 450) ; F.call() ; eq(w.money, 50000) ; eq(F.cooldown(), 0) ; F.cancel() ; w.camp = false ; F.call() ; F.cancel()
	local t = {} ; F.zm_feature.save(t) ; F.zm_feature.load({}) ; eq(F.cooldown(), 0) ; F.zm_feature.load(t) ; eq(F.cooldown(), 12)
end)

local function smoke()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; H.fire("actor_on_first_update")
	local S = H.load_script("zm_f15_smoke") ; local w = { loose = {}, puffs = 0, now = 1000 }
	S.E.now = function() return w.now end ; S.E.puff = function() w.puffs = w.puffs + 1 return {} end ; S.E.wind = function() return 1, 0, 3 end ; S.E.random = function() return 0 end ; S.E.loose = function() return w.loose end
	S.E.in_hand = function() return w.hand end ; S.E.fuse = function() return 2500 end
	function w.go(ms) for _ = 1, ms / 200 do w.now = w.now + 200 ; S.tick(w.now) end end
	return S, w
end
test("f15: smoke hides what lies behind it, once it has built up, and is gone later", function()
	local S, w = smoke() ; S.start(10, 0, 0, w.now)
	local function b(z) return S.between(12, 1.5, -30, 12, 1.1, z, w.now) end
	eq(b(30), false, "not yet") ; w.go(4000) ; eq(b(30), true) ; eq(b(-10), false, "in front of it") ; eq(S.between(-10, 1.5, -30, -10, 1, 30, w.now), false, "upwind") ; eq(S.between(16, 1.5, -30, 16, 1, 30, w.now), true, "downwind")
	eq(S.between(12, 14, -30, 12, 14, 30, w.now), false, "above") ; w.go(37000) ; eq(b(30), false) ; w.go(12000) ; eq(#S.list(), 0) ; ok(w.puffs >= 27, "puffs " .. w.puffs)
end)
test("f15: only a thrown grenade smokes, not one dropped or picked up", function()
	local S, w = smoke() ; w.loose = { [5] = { x = 1, y = 0, z = 1 } } ; w.go(1000) ; w.loose = {} ; w.go(400) ; eq(#S.list(), 0, "nobody had one in hand")
	w.hand = true ; w.go(200) ; w.loose = { [6] = { x = 1, y = 1, z = 1 } } ; w.go(400) ; w.loose = { [6] = { x = 9, y = 0, z = 1 } } ; w.go(1600) ; eq(#S.list(), 0, "fuse") ; w.go(1000) ; eq(#S.list(), 1) ; eq(S.list()[1][1].x, 9) ; w.go(3000) ; eq(#S.list(), 1, "once")
	w.loose = { [7] = { x = 1, y = 1, z = 1 } } ; w.go(400) ; w.loose = { [7] = { x = 1, y = 0, z = 1 } } ; w.go(4000) ; eq(#S.list(), 1, "dropped at the feet")
end)
test("f15: eyes ask through ours, and the function of other mods still answers", function()
	local S, w = smoke() ; rawset(_G, "visual_memory_manager", { get_visible_value = function(_, _, x) return x * 2 end })
	S.zm_feature.on_enable() ; S.zm_feature.on_enable()
	local function man(x, z) return { position = function() return { x = x, y = 0, z = z } end } end
	local ask = visual_memory_manager.get_visible_value
	eq(ask(man(10, -20), man(10, 20), 4), 8) ; S.start(10, 0, 0, w.now) ; w.go(4000) ; ok(ask(man(10, -20), man(10, 20), 4) < 0, "hidden") ; eq(ask(man(40, -20), man(40, 20), 4), 8) ; eq(ask(nil, nil, 4), 8)
	rawset(_G, "visual_memory_manager", nil)
end)

local function report()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local R = H.load_script("zm_f16_report") ; local w = { now = 100000, shown = nil }
	R.E.now = function() return w.now end ; R.E.gt = function(id) return ({ time = "t %s", shots = "s %d %d %d", far = "far %d", kills = "k %d %d", bleeding = "bled %s", helped = "by %s", friends = "f %d", wounds = "w %d", downs = "d %d", mortar = "m %d" })[id] or id end
	R.E.bleeding = function() return w.bleed end ; R.E.name = function() return "Hip" end ; R.E.enemy = function(id) return id == 50 and 212 or nil end ; R.E.show = function(_, l) w.shown = table.concat(l, " ") end
	R.on_game_start() ; H.fire("actor_on_first_update")
	function w.go(s) for _ = 1, s do w.now = w.now + 1000 ; R.tick(w.now) end end
	return R, w
end
test("f16: practice at a tin can is no fight", function()
	local R, w = report() ; for _ = 1, 9 do H.fire("actor_on_weapon_fired", nil, {}) ; H.fire("bullet_on_impact", { parent_id = 0, target_id = 65535 }) end ; w.go(60) ; eq(R.current(), nil) ; eq(w.shown, nil)
end)
test("f16: a fight is summed up when it is over", function()
	local R, w = report()
	H.fire("actor_on_weapon_fired", nil, {}) ; w.go(5) ; H.fire("actor_on_weapon_fired", nil, {}) ; H.fire("bullet_on_impact", { parent_id = 0, target_id = 50 }) ; H.fire("bullet_on_impact", { parent_id = 0, target_id = 50 })
	local function body(id) return { id = function() return id end } end ; local up = { [61] = true } ; R.E.alive = function(id) return up[id] end ; R.E.near = function() return { [61] = true } end
	H.fire("npc_on_death_callback", body(60), { id = function() return 0 end }) ; zm_core.emit("f14_splash", { x = 100, z = 0 }) ; zm_core.emit("f14_splash", { x = 100, z = 0 }) ; up[61] = nil ; H.fire("npc_on_death_callback", body(61), nil) ; H.fire("npc_on_death_callback", body(62), nil)
	w.bleed = true ; w.go(50) ; ok(R.current(), "nobody is done while bleeding") ; w.bleed = false ; zm_core.emit("f03_revived", 7, 0) ; w.go(24) ; eq(w.shown, nil) ; w.go(4)
	ok(w.shown, "shown") ; ok(w.shown:find("s 2 1 50", 1, true), w.shown) ; ok(w.shown:find("far 212", 1, true)) ; ok(w.shown:find("k 2 0", 1, true), w.shown) ; ok(w.shown:find("m 2", 1, true)) ; ok(w.shown:find("bled 0:50", 1, true), w.shown) ; ok(w.shown:find("by Hip", 1, true)) ; ok(w.shown:find("train_aid", 1, true)) ; eq(R.current(), nil)
end)
