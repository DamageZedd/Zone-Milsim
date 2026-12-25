-- Offline tests for F28 Ambush.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function amb()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local A = H.load_script("zm_f28_ambush") ; local E = A.E ; local w = { now = 0, ids = { 5, 6 }, at = { [5] = { 100, 0 }, [6] = { 104, 0 } }, go = true, said = {}, low = {}, foes = {}, fires = 0 }
	E.now = function() return w.now end ; E.gt = function(id) return id == "coming" and "%d" or id end ; E.hearing = function() return w.ids end ; E.send = function(x, z) if w.no_way then return false end w.sent = { x, z } zm_core.emit("f22_move", x, z, 2) return true end ; E.on_the_way = function() return w.go end
	E.place = function(id) local p = w.at[id] if p then return p[1], p[2] end end ; E.say = function(_, t) w.said[#w.said + 1] = t end ; E.low = function(id, on) w.low[id] = on end ; E.foes = function() return w.foes end ; E.hunted = function(id) return w.hunts == id end ; E.open_fire = function() w.fires = w.fires + 1 end ; E.follow = function() w.follows = (w.follows or 0) + 1 end
	rawset(_G, "visual_memory_manager", { get_visible_value = function() return 1 end }) ; A.on_game_start() ; H.fire("actor_on_first_update")
	function w.pass(ms) for _ = 1, ms / 500 do w.now = w.now + 500 ; A.tick(w.now) end end
	return A, w
end
local function o(id) return { id = function() return id end } end
test("f28: they lie, hold their fire, count, and your shot starts it", function()
	local A, w = amb() ; ok(A.lay(100, 0)) ; ok(w.low[5] and w.low[6]) ; w.pass(2000) ; eq(#w.said, 0) ; w.go = false ; w.pass(500) ; eq(w.said[1], "ready") ; local f = {} ; H.fire("on_enemy_eval", o(5), o(9), f) ; ok(f.override and f.result == false) ; f = {} ; H.fire("on_enemy_eval", o(9), o(5), f) ; eq(f.override, nil, "the foe may see them")
	w.foes = { { id = 9, x = 140, z = 0 }, { id = 10, x = 400, z = 0 } } ; w.pass(1000) ; eq(w.said[2], "1") ; w.foes[2].x = 130 ; w.pass(1000) ; eq(w.said[3], "2") ; w.pass(5000) ; eq(#w.said, 3) ; local n ; zm_core.on("f28_sprung", function(c) n = c end, "core")
	H.fire("actor_on_weapon_fired") ; eq(n, 2) ; eq(w.fires, 1) ; ok(not A.active()) ; eq(w.low[5], false) ; zm_core.emit("f16_report", {}, {}) ; eq(w.follows, 1) ; zm_core.emit("f16_report", {}, {}) ; eq(w.follows, 1) ; rawset(_G, "visual_memory_manager", nil)
end)
test("f28: lying still they are hard to see; found, they fight at once", function()
	local A, w = amb() ; A.lay(100, 0) ; w.go = false ; w.pass(500) ; local v = visual_memory_manager.get_visible_value ; eq(v(o(9), o(5)), 1) ; w.pass(16000) ; ok(math.abs(v(o(9), o(5)) - 0.3) < 0.01) ; eq(v(o(9), o(3)), 1)
	w.foes = { { id = 9, x = 110, z = 0 } } ; w.pass(500) ; ok(A.active()) ; w.hunts = 9 ; w.pass(500) ; ok(not A.active()) ; eq(w.said[#w.said], "found") ; eq(w.fires, 1) ; rawset(_G, "visual_memory_manager", nil)
end)
test("f28: another order ends it; no way, nobody there; kept in the save", function()
	local A, w = amb() ; A.lay(1, 1) ; zm_core.emit("f22_follow") ; ok(not A.active()) ; eq(w.low[5], false) ; w.no_way = true ; ok(not A.lay(1, 1)) ; ok(not A.active()) ; w.no_way = nil ; A.lay(1, 1) ; zm_core.emit("f22_move", 1, 1, 1) ; ok(not A.active()) ; A.lay(1, 1) ; local t = {} ; A.zm_feature.save(t) ; A.zm_feature.load({}) ; ok(not A.active()) ; A.zm_feature.load(t) ; ok(A.holds(5))
	w.at = {} ; w.pass(500) ; ok(not A.active()) ; w.ids = {} ; ok(not A.lay(1, 1)) ; rawset(_G, "visual_memory_manager", nil)
end)
