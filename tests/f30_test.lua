-- Offline tests for F30 Hold the point.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function hold()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local P = H.load_script("zm_f30_hold") ; local E = P.E ; local w = { now = 0, h = 10, me = { 0, 0, 0 }, level = "a", said = {}, paid = 0, heads = {}, made = {}, free = {}, out = true, hidden = true }
	E.now = function() return w.now end ; E.gt = function(id) return ({ bearing = "bearing %d", beaten = "beaten %d %d", relief = "relief %d", later = "later %d", comes_in = "%d:%02d", wave = "%d/%d" })[id] or id end ; E.random = function(a) return a or 0 end ; E.clock = function() return "14:20" end ; E.hours = function() return w.h end ; E.level = function() return w.level end ; E.outdoors = function() return w.out end
	E.me = function() return unpack(w.me) end ; E.say = function(t) w.said[#w.said + 1] = t end ; E.hostile = function(c) return c == "bandit" end ; E.peaceful = function() return w.camp end ; E.start = function(x, z) if w.no_ground then return nil end return 100, x, z, w.hidden end
	E.squad = function(s) w.made[#w.made + 1] = s ; w.heads[#w.made] = w.size or 4 return #w.made end ; E.left = function(id) return w.heads[id] or 0 end ; E.place = function(id) return w.stands and 100 or w.now / 1000, 0 end ; E.put = function(id) w.put = id end ; E.urge = function(id) w.urged = (w.urged or 0) + 1 return { 100 + id } end ; E.dismiss = function(id) w.free[id] = true end ; E.watcher = function() return "Mate" end ; E.pay = function(n) w.paid = w.paid + n end
	P.on_game_start() ; H.fire("actor_on_first_update")
	function w.pass(s) for _ = 1, s do w.now = w.now + 1000 ; P.tick(w.now) end end
	function w.kill(n) for i in ipairs(w.made) do w.heads[i] = n end end
	return P, w
end
test("f30: five minutes, then three waves, each harder and from another side, then relief", function()
	local P, w = hold() ; ok(P.take(0, 0)) ; w.pass(290) ; eq(#w.made, 0) ; w.pass(15) ; eq(w.made[1], "bandit_sim_squad_novice") ; local first = w.said[#w.said] ; ok(first:find("Mate: bearing")) ; w.pass(20) ; ok(P.is_attacker(101) and w.urged >= 2) ; eq(w.paid, 0) ; w.kill(1) ; w.pass(1) ; eq(w.paid, 3000) ; w.pass(55) ; eq(#w.made, 1) ; w.pass(10) ; eq(#w.made, 3) ; eq(w.made[2], "bandit_sim_squad_advanced") ; ok(w.said[#w.said] ~= first, "another side")
	w.pass(245) ; eq(#w.made, 5, "the third comes although the second still stands") ; w.kill(0) ; w.pass(1) ; eq(P.current(), nil) ; eq(P.outcome(), "done") ; eq(w.paid, 11000) ; ok(not P.take(0, 0), "not twice in a row") ; eq(w.said[#w.said], "later 12") ; w.h = 23 ; ok(P.take(0, 0))
end)
test("f30: leaving it for a minute, or the level, loses it", function()
	local P, w = hold() ; P.take(0, 0) ; w.me = { 200, 0, 0 } ; w.pass(299) ; ok(P.current(), "you may walk while you prepare") ; w.pass(5) ; w.pass(30) ; w.me = { 0, 0, 0 } ; w.pass(5) ; w.me = { 200, 0, 0 } ; w.pass(50) ; ok(P.current()) ; w.pass(12) ; eq(P.current(), nil) ; eq(P.outcome(), "failed") ; ok(w.free[1])
	P, w = hold() ; P.take(0, 0) ; P.begin_now() ; w.pass(7) ; eq(#w.made, 1) ; w.level = "b" ; w.pass(1) ; eq(P.outcome(), "failed") ; P, w = hold() ; P.take(0, 0) ; P.give_up() ; eq(P.outcome(), nil)
end)
test("f30: not in a camp, underground or far away; no ground; kept in the save", function()
	local P, w = hold() ; w.camp = true ; ok(not P.take(0, 0)) ; w.camp = nil ; w.out = false ; ok(not P.take(0, 0)) ; w.out = true ; ok(not P.take(400, 0)) ; ok(P.take(0, 0)) ; ok(not P.take(0, 0)) ; local t = {} ; P.zm_feature.save(t) ; P.zm_feature.load({}) ; eq(P.current(), nil) ; P.zm_feature.load(t) ; eq(P.job().more, "5:00")
	w.no_ground = true ; w.pass(302) ; eq(#w.made, 0) ; eq(P.current(), nil) ; eq(w.paid, 0, "nobody came, nobody pays") ; eq(P.outcome(), nil)
	P, w = hold() ; w.size = 1 ; P.take(0, 0) ; P.begin_now() ; w.pass(7) ; eq(#w.made, 3, "small squads: more of them")
end)
test("f30: whoever cannot get on starts again from somewhere else", function()
	local P, w = hold() ; P.take(0, 0) ; P.begin_now() ; w.pass(80) ; eq(w.put, nil, "he walks") ; w.stands = true ; w.pass(35) ; eq(w.put, nil) ; w.pass(30) ; eq(w.put, 101)
end)
