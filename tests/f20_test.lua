-- Offline tests for F20 Casualty evacuation and F21 Keeping still.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function evac()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local C = H.load_script("zm_f20_evac") ; local E = C.E ; local w = { now = 1000, h = 10, me = { 0, 0, 0 }, him = { 0, 0, 0 }, camp = true, open = true, said = {}, back = {}, alive = true, far = 0 }
	local him = { alive = function() return w.alive end }
	E.now = function() return w.now end ; E.gt = function(id) return id == "l_pickup" and "pickup %s %d %03d" or id == "gone" and "gone %s" or id end ; E.cfg = function() return nil end ; E.hours = function() return w.h end ; E.random = function() return 0 end
	E.npc = function(id) return id == 7 and him or nil end ; E.pos = function() return w.him[1], w.him[2], w.him[3] end ; E.me = function() return w.me[1], w.me[2], w.me[3] end ; E.name = function() return "Vova" end ; E.dragged = function() return w.drag end
	E.camp = function() return w.camp end ; E.outdoors = function() return w.open end ; E.send_back = function(id) w.back[#w.back + 1] = id end ; E.ours = function() return not w.left end ; E.say = function(n, t) w.said[#w.said + 1] = t end ; E.grid = function() return "GRID" end
	E.enemy_near = function(x, z, r) return w.foe and r < 60 end ; E.spot = function(x, y, z) if not w.nospot then return x, y, z end end ; E.seen = function() return w.seen end
	C.on_game_start() ; H.fire("actor_on_first_update")
	function w.go(s) for _ = 1, s * 2 do w.now = w.now + 500 ; C.tick(w.now) end end
	function w.down() zm_core.emit("npc_downed", 7, {}) end
	return C, w, him
end
test("f20: the first time a medkit is enough, the second time soon after it is not", function()
	local C, w, him = evac() ; w.down() ; ok(not C.takes(7, him)) ; w.h = 20 ; w.down() ; ok(not C.takes(7, him), "ten hours later") ; w.h = 23 ; w.down() ; ok(C.takes(7, him)) ; ok(C.holds(7)) ; local c = C.case(7) ; eq(math.floor(c.z + 0.5), 70)
	eq(C.line(7), "pickup GRID 70 000")
end)
test("f20: no evacuation without a camp, a place or a sky", function()
	for _, k in ipairs({ "camp", "open" }) do local C, w, him = evac() ; w.down() ; w.down() ; w[k] = false ; ok(not C.takes(7, him), k) end
	local C, w, him = evac() ; w.down() ; w.down() ; w.nospot = true ; ok(not C.takes(7, him))
end)
test("f20: brought to the pickup and marked with smoke, the bearers take him", function()
	local C, w, him = evac() ; w.down() ; w.down() ; C.takes(7, him) ; w.go(10) ; ok(w.said[#w.said]:find("pickup"), "the place is named") ; w.him, w.me = { 0, 0, 68 }, { 1, 0, 68 } ; w.drag = true ; w.go(5) ; eq(C.case(7).come, nil, "still in your hands")
	w.drag = false ; w.go(1) ; eq(w.said[#w.said], "mark_it") ; zm_core.emit("f15_smoke", { x = 5, y = 0, z = 72 }) ; w.go(1) ; eq(w.said[#w.said], "see_smoke") ; w.foe = true ; w.go(30) ; eq(w.said[#w.said], "too_hot") ; eq(#w.back, 0)
	w.foe = false ; w.seen = true ; w.go(11) ; eq(w.said[#w.said], "take_him") ; eq(#w.back, 0, "not while you look") ; w.seen = false ; w.go(1) ; eq(w.back[1], 7) ; ok(not C.holds(7))
end)
test("f20: a forward base that is near is the pickup and needs no smoke", function()
	local C, w, him = evac() ; C.E.base = function() return 0, 0, 200 end ; w.down() ; w.down() ; ok(C.takes(7, him)) ; eq(C.case(7).z, 200) ; eq(w.said[#w.said], "to_base") ; w.him, w.me = { 0, 0, 199 }, { 1, 0, 199 } ; w.go(1) ; eq(w.said[#w.said], "at_base") ; w.seen = true ; w.go(26) ; eq(w.said[#w.said], "take_him")
	local t = {} ; C.zm_feature.save(t) ; ok(t.cases == nil or next(t.cases) == nil or t.cases[7].base)
end)
test("f20: without smoke they need longer; too late and he bleeds again", function()
	local C, w, him = evac() ; w.down() ; w.down() ; C.takes(7, him) ; w.him = { 0, 0, 70 } ; w.go(60) ; eq(#w.back, 0) ; w.go(20) ; eq(#w.back, 1)
	C, w, him = evac() ; w.down() ; w.down() ; C.takes(7, him) ; w.go(300) ; local t = {} ; C.zm_feature.save(t) ; C.zm_feature.load(t) ; ok(C.holds(7), "kept in the save") ; w.go(590) ; ok(C.holds(7)) ; w.go(20) ; ok(not C.holds(7)) ; eq(w.said[#w.said], "bleeds_again") ; eq(#w.back, 0)
end)

local function still()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; rawset(_G, "visual_memory_manager", { get_visible_value = function() return 10 end })
	local S = H.load_script("zm_f21_still") ; local E = S.E ; local w = { now = 1000, me = { 0, 0, 0 }, low = "flat", said = {}, foes = {}, ok = true, clear = true }
	E.now = function() return w.now end ; E.gt = function(id) return id:find("^contact") and id .. " %03d %d %d" or id end ; E.me = function() return w.me[1], w.me[2], w.me[3] end ; E.low = function() return w.low end ; E.lamp = function() return w.lamp end ; E.ok = function() return w.ok end
	E.tell = function(n, t) w.said[#w.said + 1] = t end ; E.mate = function() if w.mate then return 5, "Vova", { x = 1, y = 1, z = 0 } end end ; E.foes = function() return w.foes end ; E.clear = function() return w.clear end
	S.on_game_start() ; db.actor = H.make_npc(0) ; H.fire("actor_on_first_update")
	function w.go(s) for _ = 1, s * 2 do w.now = w.now + 500 ; S.tick(w.now) end end
	return S, w
end
test("f21: lying still for half a minute hides you, moving or a shot ends it", function()
	local S, w = still() ; w.go(3) ; eq(S.factor(), 1) ; w.go(15) ; local f = S.factor() ; ok(f < 0.9 and f > 0.4, f) ; w.go(20) ; ok(math.abs(S.factor() - 0.35) < 0.001) ; eq(w.said[1], "settled")
	local a = db.actor ; eq(math.floor(visual_memory_manager.get_visible_value({}, a) * 10 + 0.5), 35) ; eq(visual_memory_manager.get_visible_value({}, { id = function() return 9 end }), 10, "nobody else")
	w.lamp = true ; w.go(1) ; eq(S.factor(), 1) ; w.lamp = false ; w.go(1) ; w.low = "crouch" ; w.go(1) ; ok(math.abs(S.factor() - 0.6) < 0.001) ; w.me = { 2, 0, 0 } ; w.go(1) ; eq(S.factor(), 1) ; w.go(40) ; H.fire("actor_on_weapon_fired") ; eq(S.factor(), 1) ; w.go(40) ; w.low = nil ; w.go(1) ; eq(S.factor(), 1)
	rawset(_G, "visual_memory_manager", nil)
end)
test("f21: a companion beside you names each group once", function()
	local S, w = still() ; w.foes = { { id = 1, x = 100, y = 1, z = 0 }, { id = 2, x = 110, y = 1, z = 5 }, { id = 3, x = 0, y = 1, z = -200 }, { id = 4, x = 5, y = 1, z = 0 } } ; w.go(40) ; eq(#w.said, 1, "nobody beside you") ; w.mate = true ; w.go(7) ; eq(w.said[2], "contacts 090 100 2") ; w.go(7) ; eq(w.said[3], "contact 180 200 1") ; w.go(20) ; eq(#w.said, 3) ; w.go(80) ; ok(#w.said > 3, "again after a while")
	S, w = still() ; w.mate, w.clear = true, false ; w.foes = { { id = 1, x = 100, y = 1, z = 0 } } ; w.go(60) ; eq(#w.said, 1, "behind a wall") ; rawset(_G, "visual_memory_manager", nil)
end)
