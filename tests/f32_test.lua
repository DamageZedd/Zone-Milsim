-- Offline tests for F32 Forward base.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function world()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local B = H.load_script("zm_f32_base") ; local E = B.E
	local w = { now = 0, h = 10, me = { 0, 0, 0 }, level = "a", said = {}, money = 100000, out = true, ground = 0, id = 500, things = {}, gave = {}, squads = {}, foes = {}, mates = {}, health = 1, radio = true, heads = {}, free = {}, made = {}, used = 0 }
	E.now = function() return w.now end ; E.hours = function() return w.h end ; E.gt = function(id) return id end ; E.level = function() return w.level end ; E.me = function() return unpack(w.me) end
	E.view = function() return w.me[1], w.me[2], w.me[3], 0, 1 end ; E.ground = function() return w.ground end ; E.outdoors = function() return w.out end ; E.peaceful = function() return w.camp end ; E.say = function(t) w.said[#w.said + 1] = t end
	E.put = function(s, x, y, z, h) w.id = w.id + 1 ; w.things[w.id] = { s = s, x = x, y = y, z = z, h = h } return w.id end ; E.is = function(id, s) return w.things[id] ~= nil and w.things[id].s == s end ; E.remove = function(id) w.things[id] = nil end
	E.spend_item = function() w.used = w.used + 1 end ; E.carried = function() return not w.dropped end ; E.give = function(s) w.gave[#w.gave + 1] = s end ; E.pay = function(n) if w.money < n then return false end w.money = w.money - n return true end ; E.radio = function() return w.radio end ; E.health = function() return w.health end ; E.fit = function() return true end ; E.hands = function(on) w.hands = on end ; E.bind = function(id) w.bound = id end
	E.squads = function() return w.squads end ; E.foes = function() return w.foes end ; E.mates = function(x, z, r) local n = 0 for _, m in ipairs(w.mates) do if (m[1] - x) ^ 2 + (m[2] - z) ^ 2 < r * r then n = n + 1 end end return n end ; E.held = function() return w.f30 end ; E.random = function(a) return a or 0 end
	E.rounds = function() w.rounds = (w.rounds or 0) + 1 return not w.no_gun end ; E.start = function(x, z) if w.no_way then return nil end return 9, x, z, true end ; E.squad = function(s) w.made[#w.made + 1] = s ; w.heads[#w.made] = w.size or 3 return #w.made end ; E.left = function(id) return w.heads[id] or 0 end ; E.urge = function(id) return { 100 + id } end ; E.dismiss = function(id) w.free[id] = true end
	B.on_game_start() ; H.fire("actor_on_first_update")
	function w.pass(s) for _ = 1, s do w.now = w.now + 1000 ; B.tick(w.now) end end
	function w.last() return w.said[#w.said] end
	return B, w
end
local function based() local B, w = world() ; B.use_radio({}) ; return B, w, B.current() end

test("f32: the radio stands in front of you, one base only, on open quiet ground", function()
	local B, w = world() ; w.out = false ; B.use_radio({}) ; eq(w.last(), "not_here") ; w.out = true ; w.camp = true ; B.use_radio({}) ; w.camp = nil ; w.ground = nil ; B.use_radio({}) ; eq(w.last(), "no_ground") ; w.ground = 0 ; w.foes = { { x = 20, z = 0 } } ; B.use_radio({}) ; eq(w.last(), "foes") ; eq(B.current(), nil) ; eq(w.used, 0, "nothing used up")
	w.foes = {} ; B.use_radio({}) ; local b = B.current() ; eq(b.z, 1.2) ; eq(w.things[b.id].s, "zm_f32_set") ; eq(w.used, 1) ; B.use_radio({}) ; eq(w.last(), "one_only") ; eq(w.used, 1)
end)
test("f32: sandbags take twenty seconds, less with help, and not when you leave or are hit", function()
	local B, w, b = based() ; B.use_bags({}) ; ok(w.hands) ; w.pass(18) ; eq(#b.walls, 0) ; w.pass(4) ; eq(#b.walls, 1) ; eq(w.used, 2) ; ok(not w.hands) ; w.mates = { { 1, 1 }, { 2, 2 }, { 3, 3 }, { 4, 4 }, { 5, 5 } } ; B.use_bags({}) ; w.pass(7) ; eq(#b.walls, 1) ; w.pass(3) ; eq(#b.walls, 2, "eight at least")
	w.mates = {} ; B.use_bags({}) ; w.pass(5) ; w.me = { 4, 0, 0 } ; w.pass(20) ; eq(#b.walls, 2) ; eq(w.last(), "stopped") ; eq(w.used, 3) ; w.me = { 0, 0, 0 } ; B.use_bags({}) ; w.pass(3) ; w.health = 0.8 ; w.pass(20) ; eq(#b.walls, 2) ; B.use_bags({}) ; w.dropped = true ; w.pass(30) ; eq(#b.walls, 2, "the bundle is gone") ; w.dropped = nil
	w.me = { 40, 0, 0 } ; B.use_bags({}) ; eq(w.last(), "too_far") ; w.me = { 0, 0, 0 } ; for _ = 1, 8 do B.use_bags({}) ; w.pass(22) end ; eq(#b.walls, 8) ; eq(w.last(), "enough")
end)
test("f32: supplies are paid, come by the clock, not past foes, and are shared out", function()
	local B, w, b = based() ; B.take() ; eq(w.last(), "empty") ; eq(w.rounds, nil) ; ok(B.can_order()) ; B.order() ; eq(w.money, 97500) ; ok(not B.can_order()) ; B.order() ; eq(w.money, 97500) ; w.pass(5) ; eq(b.stock, 0) ; w.h = 10.8 ; w.foes = { { x = 30, z = 0 } } ; w.pass(5) ; eq(b.stock, 0, "too hot") ; w.foes = {} ; w.pass(2) ; eq(b.stock, 4)
	B.take() ; eq(b.stock, 3) ; eq(w.rounds, 1) ; eq(#w.gave, 2) ; w.no_gun = true ; B.take() ; eq(b.stock, 3, "no gun, nothing taken") ; w.no_gun = nil ; B.order() ; w.h = 12 ; w.pass(2) ; eq(b.stock, 7) ; ok(not B.can_order(), "no room") ; w.money = 0 ; b.stock = 0 ; B.order() ; eq(w.last(), "no_money") ; eq(b.order, nil)
	w.money = 9999 ; w.me = { 100, 0, 0 } ; w.radio = false ; ok(not B.can_order(), "no radio, too far to use the base's own") ; w.me = { 0, 0, 0 } ; ok(B.can_order())
end)
test("f32: near means found soon, far means hardly ever", function()
	local function minutes(d) local B, w = based() ; w.squads = d and { { comm = "bandit", x = d, z = 0 } } or {} ; for m = 1, 200 do w.pass(60) ; if B.current().attack then return m end end return 999 end
	local near, mid, far = minutes(50), minutes(130), minutes(240) ; ok(near >= 10 and near <= 25, near) ; ok(mid > near and mid < 90, mid) ; eq(far, 999) ; eq(minutes(nil), 999)
	local B, w, b = based() ; w.squads = { { comm = "bandit", x = 50, z = 0 } } ; eq(B.state_text(), "quiet") ; B.order() ; ok(b.exposure >= 0.15, "a call gives it away") ; w.pass(600) ; eq(B.state_text(), "noticed") ; local n = 0 ; for _, s in ipairs(w.said) do if s == "scouted" then n = n + 1 end end ; eq(n, 1, "said once")
	w.f30 = true ; w.pass(1200) ; eq(b.attack, nil, "not while a point is held") ; w.f30 = nil ; w.pass(61) ; ok(b.attack)
end)
local function attacked(me) local B, w, b = based() ; b.exposure, b.foe = 1, "bandit" ; w.me = me or w.me ; w.pass(61) ; return B, w, b end
test("f32: held against them: they come from outside, and it is quiet afterwards", function()
	local B, w, b = attacked() ; ok(b.attack.on) ; eq(#w.made, 2, "two small squads") ; eq(w.made[1], "bandit_sim_squad_advanced") ; w.pass(12) ; ok(B.is_attacker(101)) ; w.heads = { 1, 0 } ; w.pass(2) ; eq(b.attack, nil) ; eq(b.exposure, 0) ; eq(w.last(), "held") ; ok(w.free[1]) ; ok(not B.is_attacker(101)) ; b.exposure, b.foe = 1, "bandit" ; w.pass(61) ; eq(b.attack, nil, "not again so soon") ; w.h = 17 ; w.pass(61) ; ok(b.attack)
	B, w, b = based() ; w.no_way = true ; b.exposure, b.foe = 1, "bandit" ; w.pass(61) ; eq(b.attack, nil, "no ground to come from: nobody comes") ; ok(B.current())
end)
test("f32: a foe alone at the radio smashes it", function()
	local B, w, b = attacked() ; local id = b.id ; w.foes = { { x = 3, z = 0 } } ; w.pass(30) ; ok(B.current(), "you are there") ; w.me = { 60, 0, 0 } ; w.mates = { { 5, 5 } } ; w.pass(30) ; ok(B.current(), "a companion is there") ; w.mates = {} ; w.pass(12) ; ok(B.current()) ; w.pass(5) ; eq(B.current(), nil) ; eq(w.things[id], nil) ; eq(w.last(), "lost") ; ok(w.free[1])
end)
test("f32: attacked while you are away: five minutes to come back", function()
	local B, w, b = attacked({ 400, 0, 0 }) ; ok(b.attack and not b.attack.on) ; eq(#w.made, 0) ; eq(w.last(), "attacked") ; w.pass(100) ; w.me = { 60, 0, 0 } ; w.pass(2) ; ok(b.attack.on) ; eq(#w.made, 2)
	B, w, b = attacked({ 400, 0, 0 }) ; w.level = "b" ; w.pass(290) ; ok(B.current()) ; w.pass(15) ; eq(B.current(), nil) ; eq(w.last(), "lost") ; B, w, b = attacked() ; w.level = "b" ; w.pass(310) ; eq(B.current(), nil, "walking out of the fight loses it")
end)
test("f32: packing up gives it back; another level, saving, and ids used again", function()
	local B, w, b = based() ; B.use_bags({}) ; w.pass(22) ; w.me = { 30, 0, 0 } ; ok(not B.can_pack()) ; w.me = { 0, 0, 0 } ; ok(B.can_pack()) ; local t = {} ; B.zm_feature.save(t) ; B.zm_feature.load({}) ; eq(B.current(), nil) ; B.zm_feature.load(t) ; eq(#B.current().walls, 1)
	w.level = "b" ; w.pass(5) ; ok(B.current(), "stays when you travel") ; ok(not B.can_pack()) ; w.level = "a" ; B.pack() ; eq(B.current(), nil) ; eq(table.concat(w.gave, " "), "zm_f32_radio zm_f32_bags") ; eq(next(w.things), nil)
	B, w, b = based() ; w.things[b.id].s = "wpn_pm" ; w.pass(3) ; eq(B.current(), nil, "that is something else now") ; eq(w.things[b.id].s, "wpn_pm", "and it is left alone")
	B, w, b = attacked() ; ok(not B.can_pack(), "not in the middle of a fight") ; B.zm_feature.on_disable() ; ok(w.free[1] and not B.is_attacker(101))
end)
test("f32: bearers come to a base that is near", function()
	local B, w = based() ; local x = B.pickup(100, 0) ; eq(x, 0) ; eq(B.pickup(300, 0), nil) ; w.level = "b" ; eq(B.pickup(0, 0), nil)
end)
