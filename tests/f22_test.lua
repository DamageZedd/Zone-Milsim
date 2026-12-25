-- Offline tests for F22 Squad orders by map.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function squad()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; H.load_script("zm_f22_orders")
	local S = zm_f22_orders ; local E = S.E ; local w = { now = 0, at = { [5] = { 10, 0 }, [6] = { 20, 0 } }, ids = { 5, 6 }, go = {}, stay = {}, follow = {}, said = {}, map = {} }
	E.now = function() return w.now end ; E.gt = function(id) return id end ; E.me = function() return 0, 0, 0 end ; E.radio = function() return w.radio end ; E.voice = function() return 60 end
	E.npc = function(id) return w.at[id] and { id = id, alive = function() return true end } end ; E.pos = function(o) return w.at[o.id][1], 0, w.at[o.id][2] end ; E.name = function(o) return "n" .. o.id end ; E.say = function(_, t) w.said[#w.said + 1] = t end
	E.squad = function() return w.ids end ; E.vertex = function(_, x, _, z) if not w.wall then return x * 1000 + z, x, z end end ; E.go = function(o, v) w.go[o.id] = v return true end ; E.again = function() end ; E.stay = function(o) w.stay[o.id] = true end ; E.follow = function(o) w.follow[o.id] = true end
	E.mark = function(x, z) w.map = { x, z } end ; S.on_game_start() ; H.fire("actor_on_first_update")
	return S, w
end
test("f22: they go to different places near the point and report once", function()
	local S, w = squad() ; ok(S.send(100, 50)) ; ok(w.go[5] and w.go[6] and w.go[5] ~= w.go[6]) ; eq(w.map[1], 100) ; eq(w.said[1], "moving") ; w.at[5] = { 100, 50 } ; S.tick(1000) ; ok(w.stay[5]) ; eq(#w.said, 1) ; w.at[6] = { 103, 50 } ; S.tick(2000) ; eq(w.said[2], "all_there") ; S.tick(3000) ; eq(#w.said, 2)
end)
test("f22: out of earshot only with the radio; no way; too long", function()
	local S, w = squad() ; w.at = { [5] = { 100, 0 }, [6] = { 90, 0 } } ; ok(not S.send(1, 1)) ; eq(w.said[1], "too_far") ; w.radio = true ; ok(S.send(1, 1)) ; S.tick(130000) ; eq(w.said[#w.said], "stuck") ; ok(w.stay[5]) ; w.wall = true ; ok(not S.send(1, 1)) ; eq(w.said[#w.said], "no_way") ; w.ids = {} ; ok(not S.follow()) ; eq(w.said[#w.said], "nobody")
end)
test("f22: follow me ends the order and rubs out the mark", function()
	local S, w = squad() ; S.send(100, 50) ; ok(S.follow()) ; ok(w.follow[5] and w.follow[6]) ; eq(w.map[1], nil) ; eq(next(S.current()), nil) ; S.tick(1000) ; eq(w.said[#w.said], "coming")
end)
