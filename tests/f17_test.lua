-- Offline tests for F17 Pulse and F18 Data book.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function pulse()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local P = H.load_script("zm_f17_pulse") ; local E = P.E ; local w = { now = 1000, pace = "still", load = 0.4, fire = 0, blood = 100, plays = {}, told = 0 }
	E.now = function() return w.now end ; E.cfg = function() return w.size or 1 end ; E.pace = function() return w.pace end ; E.jumping = function() return false end ; E.crouched = function() return w.low end ; E.load = function() return w.load end
	E.fire = function() return w.fire end ; E.blood = function() return w.blood end ; E.aiming = function() return w.aim end ; E.rested = function() return w.rest end ; E.down = function() return w.down end
	E.play = function(n, id, p, s) w.plays[#w.plays + 1] = { n = n, id = id, p = p, s = s } end ; E.stop = function() w.stops = (w.stops or 0) + 1 end ; E.tell = function() w.told = w.told + 1 end
	function w.go(s) for _ = 1, s * 20 do w.now = w.now + 50 ; P.tick(w.now) end end
	return P, w
end
test("f17: sprinting drives the pulse up, rest brings it down more slowly", function()
	local P, w = pulse() ; w.go(5) ; eq(math.floor(P.rate()), 65) ; w.pace = "sprint" ; w.go(20) ; ok(P.rate() > 140 and P.rate() < 172, P.rate()) ; w.pace = "still" ; w.go(20) ; ok(P.rate() > 90 and P.rate() < 130, P.rate()) ; w.go(100) ; ok(P.rate() < 70, P.rate())
end)
test("f17: load, fire and blood loss count", function()
	local P = pulse() ; ok(P.goal("run", 1, 0, 100) > P.goal("run", 0.4, 0, 100)) ; ok(P.goal("still", 0, 1, 100) > 100) ; ok(P.goal("still", 0, 0, 50) > 80) ; eq(P.goal("still", 1, 0, 100), 65, "standing with a load") ; eq(P.goal("sprint", 5, 1, 0), 185)
end)
test("f17: the sights move only while aiming, once a heartbeat, less when low or braced", function()
	local P, w = pulse() ; w.go(5) ; eq(#w.plays, 0) ; P.set(150) ; w.fire = 1 ; w.aim = true ; w.go(10)
	local beats, breaths = 0, 0 ; for _, p in ipairs(w.plays) do if p.id == 99371 then beats = beats + 1 else breaths = breaths + 1 end end
	ok(beats >= 20 and beats <= 25, "beats " .. beats) ; ok(breaths >= 4 and breaths <= 7, "breaths " .. breaths) ; eq(w.told, 1)
	local a, b = P.sway(150, false, false) ; local c, d = P.sway(150, false, true) ; ok(c < a * 0.3 and d < b * 0.3, "braced") ; local e, f = P.sway(65, false, false) ; ok(e < 0.1 and f < 0.2, "calm")
	w.aim = false ; w.go(1) ; eq(w.stops, 2)
end)

local function book()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local B = H.load_script("zm_f18_databook") ; local E = B.E ; local w = { now = 1, have = true, gun = { 5, "M24", "ammo_a" } }
	E.now = function() return w.now end ; E.gt = function(id) return id end ; E.carried = function() return w.have end ; E.gun = function() return w.gun[1], w.gun[2], w.gun[3] end ; E.ammo_name = function(s) return s end ; E.click = function() end
	rawset(_G, "zm_bootcamp_ui", { show = function() end, reset = function() end }) ; B.on_game_start() ; H.fire("actor_on_first_update")
	return B, w
end
test("f18: a seen impact is written down for its rifle and ammo, only with the book", function()
	local B, w = book() ; w.have = false ; zm_core.emit("f11_observed", 400, 2.4) ; w.have = true ; eq(#B.rows(5, "ammo_a"), 0)
	zm_core.emit("f11_observed", 400, 2.4) ; eq(B.rows(5, "ammo_a")[1], "400 m  2.4?") ; zm_core.emit("f11_observed", 400, 2.6) ; eq(B.rows(5, "ammo_a")[1], "400 m  2.5") ; zm_core.emit("f11_observed", 296, 1.48) ; eq(B.rows(5, "ammo_a")[1], "300 m  1.5?", "near to far, for the round distance")
	eq(#B.rows(5, "ammo_b"), 0) ; w.gun = { 6, "SV-98", "ammo_a" } ; eq(#B.rows(6, "ammo_a"), 0)
end)
test("f18: the page, and what a save keeps", function()
	local B, w = book() ; B.open() ; eq(B.frame().lines[2], "empty") ; B.open() ; eq(B.frame(), nil, "again closes it")
	for d = 200, 1000, 100 do zm_core.emit("f11_observed", d, d / 100) end ; B.open() ; eq(B.frame().title, "M24") ; eq(#B.frame().lines, 4) ; ok(B.frame().lines[2]:find("200 m.*500 m.*800 m"), B.frame().lines[2])
	local t = {} ; B.zm_feature.save(t) ; B.zm_feature.load({}) ; eq(#B.rows(5, "ammo_a"), 0) ; B.zm_feature.load(t) ; eq(#B.rows(5, "ammo_a"), 9)
	for i = 10, 30 do w.now = w.now + 1 ; w.gun = { i, "x", "a" } ; zm_core.emit("f11_observed", 300, 1) end ; eq(#B.rows(5, "ammo_a"), 0, "the oldest gives up its page") ; eq(#B.rows(30, "a"), 1)
	rawset(_G, "zm_bootcamp_ui", nil)
end)
