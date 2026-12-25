-- Offline tests for F27 Fire and movement.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function bounds()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; H.load_script("zm_f22_orders") ; H.load_script("zm_f07_callouts")
	local B = H.load_script("zm_f27_bounds") ; local E = B.E ; local w = { now = 0, me = { 0, 0 }, at = { [5] = { 0, -3 } }, ids = { 5, 6 }, look = { 0, 0, 100 }, foes = { { id = 9, x = 5, y = 1, z = 90 } }, said = {}, fire = {}, stay = {}, sent = {} }
	E.now = function() return w.now end ; E.gt = function(id) return id end ; E.me = function() return w.me[1], 0, w.me[2] end ; E.looking = function() return unpack(w.look) end ; E.hearing = function() return w.ids end ; E.place = function(id) local p = w.at[id] if p then return p[1], p[2] end end
	E.say = function(_, t) w.said[#w.said + 1] = t end ; E.stay = function(id) w.stay[id] = true end ; E.foes = function() return w.foes end ; E.engaged = function() return w.engaged end ; E.suppress = function(x, _, z) w.fire[#w.fire + 1] = { x, z } end ; E.pinned = function() return w.pinned end
	E.send = function(x, z) if w.no_way then return false end w.sent = { x, z } w.go = true zm_core.emit("f22_move", x, z, 2) return true end ; E.on_the_way = function() return w.go end ; E.follow = function() w.follows = (w.follows or 0) + 1 end
	B.on_game_start() ; H.fire("actor_on_first_update")
	function w.pass(ms) for _ = 1, ms / 500 do w.now = w.now + 500 ; B.tick(w.now) end end
	return B, w
end
test("f27: they cover, then they pass you, then they cover again by themselves", function()
	local B, w = bounds() ; ok(B.switch()) ; eq(B.current(), "base") ; ok(w.stay[5] and w.stay[6]) ; eq(w.fire[1][2], 90, "at the foe near where you look") ; eq(w.said[1], "covering")
	w.me = { 0, 20 } ; ok(B.switch()) ; eq(B.current(), "move") ; ok(w.sent[2] > 32 and w.sent[2] < 35, "past you, towards the foe") ; w.go = false ; w.pass(500) ; eq(B.current(), "base") ; eq(w.said[#w.said], "your_turn") ; eq(#w.fire, 2)
end)
test("f27: the order to fire is renewed while they fight; near the foe they do not run into him", function()
	local B, w = bounds() ; B.switch() ; w.pass(30000) ; eq(#w.fire, 1, "nobody to fight") ; w.engaged = true ; w.pass(20000) ; eq(#w.fire, 3) ; w.me = { 5, 70 } ; B.switch() ; ok(math.abs(w.sent[2] - 70) < 0.1, "20 m from him: beside you")
end)
test("f27: without covering fire they ask for it", function()
	local B, w = bounds() ; B.switch() ; B.switch() ; w.pass(11000) ; eq(w.said[#w.said], "covering") ; w.pass(1500) ; eq(w.said[#w.said], "need_fire") ; local n = #w.said ; w.pinned = true ; w.pass(20000) ; eq(#w.said, n) ; w.pinned = nil ; w.foes = {} ; w.pass(20000) ; eq(#w.said, n)
end)
test("f27: over with the fight, with another order, or when you are gone", function()
	local B, w = bounds() ; B.switch() ; zm_core.emit("f16_report", {}, {}) ; eq(B.current(), nil) ; eq(w.follows, 1) ; B.switch() ; zm_core.emit("f22_move", 1, 2, 2) ; eq(B.current(), nil) ; B.switch() ; w.me = { 0, 100 } ; w.pass(500) ; eq(w.follows, 2) ; eq(B.current(), nil)
	w.ids = {} ; ok(not B.switch()) ; w.ids = { 5 } ; w.me = { 0, 0 } ; B.switch() ; w.no_way = true ; B.switch() ; eq(B.current(), "base", "no way: they stay and cover")
end)
test("f27: a tap of the order key suppresses, holding it switches", function()
	bounds() ; local F, n, s = zm_f07_callouts, 0, 0 ; F.order_suppressive_fire = function() n = n + 1 end ; zm_f27_bounds.switch = function() s = s + 1 end ; F.on_game_start() ; H.set_mcm({ ["zm/core/f14_enabled"] = false }) ; zm_core.refresh_settings()
	local key = zm_core.cfg("f07", "key_suppress") ; H.fire("on_key_press", key) ; H.clock = H.clock + 200 ; H.fire("actor_on_update") ; eq(n, 0) ; H.fire("on_key_release", key) ; eq(n, 1) ; eq(s, 0)
	H.fire("on_key_press", key) ; H.clock = H.clock + 500 ; H.fire("actor_on_update") ; eq(s, 1) ; H.fire("on_key_release", key) ; eq(n, 1)
end)
test("f27: an enemy under fire notices less, for a few seconds", function()
	bounds() ; rawset(_G, "visual_memory_manager", { get_visible_value = function() return 1 end }) ; local S = H.load_script("zm_f08_suppression") ; local real = S.pinned ; S.zm_feature.on_enable() ; local n = { id = function() return 9 end } ; eq(visual_memory_manager.get_visible_value(n, nil), 1) ; ok(not real(9)) ; rawset(_G, "visual_memory_manager", nil)
end)
