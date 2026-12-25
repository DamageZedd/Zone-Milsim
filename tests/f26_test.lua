-- Offline tests for F26 Prisoners.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function pris()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; H.load_script("zm_f19_map") ; H.load_script("zm_f24_orders")
	local P = H.load_script("zm_f26_prisoners") ; local E = P.E ; local w = { now = 0, rnd = 0.1, comm = "bandit", d = 1, down = true, enemy = true, n = 2, others = { { x = 104, z = 196, n = 4 } }, said = {}, marks = {}, away = 0, rep = 0 }
	local o = { id = function() return 9 end, alive = function() return not w.dead end }
	E.now = function() return w.now end ; E.gt = function(id) return ({ tells = "T %s", place = "%s %d-%d", mark = "%s %d-%d %s" })[id] or id end ; E.random = function() return w.rnd end ; E.on = function() return true end ; E.obj = function() return not w.gone and o or nil end ; E.enemy = function() return w.enemy end ; E.down = function() return w.down end ; E.comm = function() return w.comm end ; E.name = function() return "B" end
	E.dist = function() return w.d end ; E.busy = function() return w.busy end ; E.away = function(on) w.away = w.away + (on and 1 or -1) end ; E.bandages = function() return w.n end ; E.use_bandage = function() w.n = w.n - 1 return true end ; E.say = function(_, s) w.said[#w.said + 1] = s end ; E.sound = function() end ; E.reputation = function(n) w.rep = w.rep + n end
	E.clock = function() return "14:20" end ; E.inside = function(x, z) return z < 250 end ; E.mark = function(x, z, s) w.marks[#w.marks + 1] = { x, z, s } end ; E.faction = function(c) return c end ; E.others = function() return w.others end ; E.keep_down = function() end ; E.spares = function(a) return w.comp == a:id() end ; E.exists = function() return true end
	P.on_game_start() ; H.fire("actor_on_first_update")
	function w.go(ms) for _ = 1, ms / 100 do w.now = w.now + 100 ; P.tick(w.now) end end
	return P, w, o
end
test("f26: helped first he tells the truth", function()
	local P, w, o = pris() ; local f = P.offers(o) ; eq(f.aid, 2) ; ok(f.ask) ; ok(P.start(9, "aid")) ; eq(w.away, 1) ; ok(P.line()) ; w.go(4100) ; eq(w.away, 0) ; eq(w.n, 1) ; eq(w.rep, 20) ; eq(P.offers(o).aid, nil) ; w.rnd = 0.99
	ok(P.start(9, "ask")) ; w.go(5100) ; eq(w.marks[1][1], 100) ; eq(w.marks[1][2], 200) ; ok(w.said[2]:find("T 210 220")) ; eq(P.offers(o), nil, "asked once")
end)
test("f26: not helped he may lie or say nothing", function()
	local P, w = pris() ; w.rnd = 0.6 ; P.start(9, "ask") ; w.go(5100) ; ok(((w.marks[1][1] - 104) ^ 2 + (w.marks[1][2] - 196) ^ 2) ^ 0.5 > 150 and w.marks[1][2] < 255, "wrong place, still on the sheet") ; P, w = pris() ; w.rnd = 0.9 ; P.start(9, "ask") ; w.go(5100) ; eq(#w.marks, 0) ; eq(w.said[1], "silent") ; P, w = pris() ; w.others = {} ; P.start(9, "ask") ; w.go(5100) ; eq(w.said[1], "knows_nothing")
end)
test("f26: who cannot be asked; leaving or his death ends it", function()
	local P, w, o = pris() ; w.comm = "monolith" ; eq(P.offers(o), nil) ; w.comm = "bandit" ; w.d = 5 ; eq(P.offers(o), nil) ; w.d = 1 ; w.down = false ; eq(P.offers(o), nil) ; w.down = true ; w.enemy = false ; eq(P.offers(o), nil) ; w.enemy = true ; w.busy = true ; ok(not P.start(9, "ask")) ; w.busy = nil
	for _, k in ipairs({ "gone", "dead", "busy" }) do ok(P.start(9, "ask")) ; w[k] = true ; w.go(200) ; eq(w.away, 0, k) ; w[k] = nil end ; ok(P.start(9, "ask")) ; w.d = 4 ; w.go(200) ; eq(w.away, 0) ; eq(#w.said, 0)
end)
test("f26: nobody shoots at a prisoner; killing him costs the good name", function()
	local P, w, o = pris() ; local other = { id = function() return 3 end } ; local f = {} ; H.fire("on_enemy_eval", other, o, f) ; eq(f.override, nil) ; P.start(9, "ask") ; H.fire("on_enemy_eval", other, o, f) ; ok(f.override and f.result == false) ; f = {} ; H.fire("on_enemy_eval", o, other, f) ; ok(f.override)
	local s = { power = 1, draftsman = other } ; f = {} ; H.fire("npc_on_before_hit", o, s, 1, f) ; eq(s.power, 0) ; ok(f.ret_value == false) ; s = { power = 1, draftsman = { id = function() return 0 end } } ; H.fire("npc_on_before_hit", o, s, 1, {}) ; eq(s.power, 1, "your own bullet counts")
	local free = { id = function() return 12 end } ; f = {} ; H.fire("on_enemy_eval", other, free, f) ; eq(f.override, nil) ; w.comp = 3 ; H.fire("on_enemy_eval", other, free, f) ; ok(f.override, "companions spare the wounded")
	local t = {} ; P.zm_feature.save(t) ; P.zm_feature.load(t) ; w.away = 0 ; ok(P.is_prisoner(9)) ; H.fire("npc_on_death_callback", o, { id = function() return 0 end }) ; eq(w.rep, -60) ; ok(not P.is_prisoner(9))
end)
