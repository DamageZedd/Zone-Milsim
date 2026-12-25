-- Offline tests for F25 Vest and pack.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function vest(o)
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local V = H.load_script("zm_f25_pouches") ; local E = V.E
	local w = { now = 0, n = 30, carried = 400, state = 0, size = 30, f = { group = "a" }, id = 1, pos = { 0, 0 }, outfit = true, said = {}, away = 0, reloads = 0, stops = 0 }
	for k, v in pairs(o or {}) do w[k] = v end
	E.now = function() return w.now end ; E.gt = function(id) return ({ mags = "%d mags", rounds = "%d rounds" })[id] or id end ; E.say = function(s) w.said[#w.said + 1] = s end ; E.ok = function() return w.ok ~= false end ; E.actor = function() return not w.dead end ; E.pos = function() return w.pos[1], w.pos[2] end ; E.outfit = function() return w.outfit end
	E.dragging = function() return w.drag end ; E.aiming = function() return w.aim end ; E.away = function(on) w.away = w.away + (on and 1 or -1) end ; E.sound = function() end ; E.stop_reload = function() w.state = 0 ; w.stops = w.stops + 1 end ; E.reload = function() w.reloads = w.reloads + 1 end
	E.weapon = function() return { id = function() return w.id end } end ; E.state = function() return w.state end ; E.rounds = function() return w.n end ; E.carried = function() return w.carried end ; E.grenades = function() return w.gl end ; E.jammed = function() return w.jam end ; E.facts = function() return w.f end ; E.size = function() return w.size end
	function w.go(ms) for _ = 1, math.max(1, ms / 100) do w.now = w.now + 100 ; V.tick(w.now) end end
	function w.load(k) k = k or w.size - w.n ; w.state = 7 ; w.go(100) ; if w.state ~= 7 then return false end w.n, w.carried = w.n + k, w.carried - k ; w.go(100) ; w.state = 0 ; w.go(100) return true end
	-- a fight: no lull in which the pouches fill up
	function w.fire() w.n = 0 ; H.clock = w.now ; w.busy() w.go(100) end
	V.on_game_start() ; H.fire("actor_on_first_update") ; w.busy = function() H.fire("actor_on_weapon_fired") end
	w.go(100)
	return V, w
end
test("f25: six magazines from the vest, then out of the pack", function()
	local V, w = vest() ; eq(V.content().a, 180) ; for i = 1, 6 do w.fire() ; ok(w.load(), "reload " .. i) end ; eq(w.said[1], "2 mags") ; eq(w.said[2], "last") ; eq(w.said[3], "empty") ; eq(V.content().a, 0)
	w.fire() ; ok(not w.load(), "put off") ; eq(w.stops, 1) ; eq(w.n, 0) ; eq(w.away, 1) ; ok(V.line()) ; w.go(5000) ; eq(w.away, 1) ; w.go(600) ; eq(w.away, 0) ; eq(V.content().a, 60) ; w.go(100) ; eq(w.reloads, 1, "goes on by itself") ; ok(w.load()) ; eq(V.content().a, 30)
end)
test("f25: the lull fills the pouches while you stay", function()
	local V, w = vest() ; for _ = 1, 3 do w.fire() ; w.load() end ; eq(V.content().a, 90) ; w.go(15000) ; eq(V.content().a, 90) ; w.go(9500) ; eq(V.content().a, 120) ; w.pos = { 5, 0 } ; w.go(3000) ; eq(V.content().a, 120, "walking") ; w.go(20000) ; eq(V.content().a, 180) ; eq(w.said[#w.said], "full") ; w.go(20000) ; eq(V.content().a, 180)
end)
test("f25: a jam, a magazine mod, grenades and an empty pack are left alone", function()
	local V, w = vest({ carried = 30 }) ; eq(V.content().a, 30) ; w.fire() ; ok(w.load()) ; w.fire() ; eq(w.carried, 0) ; w.state = 7 ; w.go(200) ; eq(w.stops, 0) ; eq(w.away, 0)
	V, w = vest() ; V.content().a = 0 ; w.n = 10 ; w.go(100) ; w.jam = true ; w.state = 7 ; w.go(300) ; eq(w.stops, 0) ; w.jam = nil ; w.state = 0 ; w.gl = true ; w.go(100) ; w.state = 7 ; w.go(300) ; eq(w.stops, 0) ; w.gl = nil ; w.ok = false ; w.go(100) ; w.go(100) ; eq(w.stops, 0)
end)
test("f25: breaking off gives the weapon back exactly once", function()
	for _, how in ipairs({ "drag", "dead", "down" }) do local V, w = vest() ; V.content().a = 0 ; w.busy() ; w.fire() ; w.load() ; eq(w.away, 1, how) ; if how == "down" then zm_core.emit("actor_downed", {}) else w[how] = true end w.go(300) ; eq(w.away, 0, how) ; eq(V.content().a, 0) ; w[how] = nil ; w.go(7000) ; eq(w.away, 0) ; eq(w.reloads, 0) end
end)
test("f25: shells come one by one until the pouch is empty; pistol and pockets hold less", function()
	local V, w = vest({ size = 8, n = 8, f = { group = "s", tube = true, shotgun = true } }) ; eq(V.content().s, 24) ; V.content().s = 2 ; w.fire() ; w.state = 7 ; w.go(100) ; for _ = 1, 2 do w.n, w.carried = w.n + 1, w.carried - 1 ; w.go(100) end ; eq(w.stops, 1) ; eq(w.n, 2) ; eq(w.away, 0, "he can fire what he has")
	eq(V.capacity({ pistol = true }, 8, true), 24) ; eq(V.capacity({}, 30, false), 60) ; eq(V.capacity({}, 100, true), 200) ; eq(V.capacity({}, 5, true), 40)
	local t = {} ; V.zm_feature.save(t) ; V.zm_feature.load(t) ; eq(V.content().s, t.vest.s)
end)
