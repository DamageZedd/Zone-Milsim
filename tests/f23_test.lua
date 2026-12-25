-- Offline tests for F23 Trip flare.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function flare()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local F = H.load_script("zm_f23_tripflare") ; local E = F.E ; local w = { now = 0, view = { 0, 0, 0, 0, 1 }, ground = 0, id = 100, walk = {}, lies = "ground", msg = {}, glow = {}, level = "a", near = true }
	E.now = function() return w.now end ; E.gt = function(id) return id end ; E.msg = function(id) w.msg[#w.msg + 1] = id end ; E.level = function() return w.level end ; E.view = function() return unpack(w.view) end ; E.ground = function() return w.ground end
	E.put = function() w.id = w.id + 1 return w.id end ; E.lies = function() return w.lies end ; E.remove = function(id) w.removed = id end ; E.walkers = function() return w.walk end ; E.near = function() return w.near end ; E.light = function() return {} end ; E.glow = function(_, k) w.glow[#w.glow + 1] = k end ; E.bang = function() w.bang = (w.bang or 0) + 1 end ; E.sound = function() end
	function w.look(s) for _ = 1, s * 5 do w.now = w.now + 200 ; F.watch(w.now) ; F.tick(w.now) end end
	return F, w
end
test("f23: the wire runs across the view, six metres long", function()
	local F, w = flare() ; F.use({}) ; local f = F.flares()[101] ; eq(f.z, 1.2) ; ok(F.touched(f, { x = 2.8, y = 0, z = 1.5 })) ; ok(F.touched(f, { x = -2.8, y = 0.5, z = 1 })) ; ok(not F.touched(f, { x = 3.5, y = 0, z = 1.2 })) ; ok(not F.touched(f, { x = 0, y = 0, z = 3 })) ; ok(not F.touched(f, { x = 0, y = 4, z = 1.2 }), "a floor above")
end)
test("f23: armed after a moment, burns once, fades, goes out", function()
	local F, w = flare() ; F.use({}) ; w.walk = { { x = 1, y = 0, z = 1.2 } } ; w.look(3) ; eq(w.bang, nil, "not armed yet") ; w.look(2) ; eq(w.bang, 1) ; eq(w.removed, 101) ; eq(#F.lights(), 1) ; w.look(20) ; ok(w.glow[#w.glow] > 0.7) ; w.look(28) ; ok(w.glow[#w.glow] < 0.7, "fading") ; w.look(5) ; eq(#F.lights(), 0) ; eq(w.glow[#w.glow], 0) ; eq(w.bang, 1)
end)
test("f23: taken back, other level, bad ground, six at most, save", function()
	local F, w = flare() ; w.ground = nil ; F.use({}) ; eq(w.msg[1], "no_ground") ; eq(next(F.flares()), nil) ; w.ground = 0 ; F.use({}) ; w.walk = { { x = 0, y = 0, z = 1.2 } } ; w.level = "b" ; w.look(10) ; eq(w.bang, nil) ; w.level = "a" ; w.lies = "taken" ; w.look(1) ; eq(w.msg[#w.msg], "taken") ; eq(next(F.flares()), nil) ; w.lies = "ground"
	for _ = 1, 7 do F.use({}) end ; eq(w.msg[#w.msg], "enough") ; local t = {} ; F.zm_feature.save(t) ; F.zm_feature.load({}) ; eq(next(F.flares()), nil) ; F.zm_feature.load(t) ; w.now = 10 ; w.look(1) ; eq(w.bang, 6, "armed after loading")
end)
