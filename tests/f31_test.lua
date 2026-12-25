-- Offline tests for F31 Compass in the hand.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function comp()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local C = H.load_script("zm_f31_compass") ; local E = C.E ; local w = { now = 0, h = 110, turn = {}, near = {} }
	E.now = function() return w.now end ; E.heading = function() return w.h % 360 end ; E.moving = function() return w.m end ; E.random = function() return 1 end ; E.anomalies = function() return w.near, 0, 0 end ; E.click = function() w.clicks = (w.clicks or 0) + 1 end ; E.fit = function() return true end ; E.turn = function(k, d) w.turn[k] = d end ; E.fold = function(k, d) w.turn[k] = d end ; E.pitch = function() return w.pitch or 0 end ; E.hiding = function() return w.hide end
	function w.go(s) for _ = 1, s * 50 do w.now = w.now + 20 ; C.drag_along() ; C.update(w.now) end end
	function w.off() return (C.reading() - w.h + 180) % 360 - 180 end
	rawset(_G, "zm_f11_carry", { busy = function() return true end, section = function() return "zm_compass" end }) ; ok(C.fitted({})) ; return C, w
end
test("f31: the number under the line is the way you look, at rest within six seconds", function()
	local C, w = comp() ; w.go(0.8) ; ok(math.abs(w.off()) > 3, "it swings first") ; w.go(6) ; ok(math.abs(w.off()) < 0.5, w.off()) ; ok(math.abs((w.turn.dial + 110 + 180) % 360 - 180) < 0.5, "the dial stands still in the world") ; w.h = 355 ; w.go(0.1) ; w.h = 10 ; w.go(7) ; ok(math.abs(w.off()) < 0.5, "over north")
end)
test("f31: running throws it about, walking a little, anomalies pull it aside", function()
	local C, w = comp() ; w.go(7) ; local function span() local a = 0 for _ = 1, 60 do w.go(0.1) a = math.max(a, math.abs(w.off())) end return a end
	w.m = "walk" ; local walk = span() ; w.m = "run" ; local run = span() ; ok(run > walk * 2 and walk > 0.2, walk .. " " .. run) ; w.m = nil ; w.go(8) ; w.near = { { x = 4, z = 0 } } ; w.go(8) ; ok(math.abs(w.off()) > 15, "pulled " .. w.off()) ; w.near = {} ; w.go(8) ; ok(math.abs(w.off()) < 0.6)
end)
test("f31: the bezel clicks by three degrees and is kept", function()
	local C, w = comp() ; for _ = 1, 10 do C.wheel(1) end ; eq(C.bezel_set(), 30) ; eq(w.turn.bezel, 30) ; eq(w.clicks, 10) ; for _ = 1, 11 do C.wheel(-1) end ; eq(C.bezel_set(), 357) ; local t = {} ; C.zm_feature.save(t) ; C.zm_feature.load(t) ; eq(C.bezel_set(), 357)
end)
test("f31: tap the map key for the map, hold it for the compass", function()
	comp() ; local M = H.load_script("zm_f19_map") ; local n, c = 0, 0 ; M.open = function() n = n + 1 end ; M.E.carried = function() return true end ; M.E.free = function() return true end ; M.E.compass = function() c = c + 1 end ; M.on_game_start() ; local key = zm_core.cfg("f19", "key")
	H.fire("on_key_press", key) ; H.clock = H.clock + 100 ; H.fire("actor_on_update") ; H.fire("on_key_release", key) ; eq(n, 1) ; eq(c, 0) ; H.fire("on_key_press", key) ; H.clock = H.clock + 400 ; H.fire("actor_on_update") ; eq(c, 1) ; H.fire("on_key_release", key) ; eq(n, 1)
end)
test("f31: it opens, goes to the eye, closes; the dial is locked while the lens is down", function()
	local C, w = comp() ; ok(w.turn.lid == 180 and w.turn.lens == 0) ; w.go(0.02) ; local was = C.reading() ; w.h = 200 ; w.go(0.04) ; ok(math.abs(C.reading() - was) < 0.01, "goes round with the case") ; w.go(8) ; eq(w.turn.lid, 0) ; eq(w.turn.lens, 125) ; eq(C.in_lens(), nil) ; eq(C.motion("anm_idle"), "anm_idle") ; C.sight() ; eq(C.motion("anm_idle"), "anm_eye_in") ; w.go(3) ; eq(w.turn.lid, 86) ; ok(math.abs(C.in_lens() - 200) < 1) ; eq(C.motion("anm_idle_moving"), "anm_eye") ; eq(C.motion("anm_idle_sprint"), "anm_eye_out", "running takes it down") ; ok(not C.sighting()) ; w.hide = true ; w.go(3) ; eq(w.turn.lid, 180) ; eq(w.turn.lens, 0)
end)
test("f31: not held level the dial drags", function()
	local C, w = comp() ; w.go(9) ; w.h = 200 ; w.go(1.2) ; local level = math.abs(w.off()) ; w.go(8) ; w.pitch = -60 ; w.h = 290 ; w.go(1.2) ; ok(math.abs(w.off()) > level + 1, "it lags") ; w.pitch = 0 ; w.go(8) ; ok(math.abs(w.off()) < 0.6)
end)
test("f31: every hand motion of the config is in the hands' file", function()
	local f = assert(io.open("00_Core/gamedata/configs/mod_system_zm_f11.ltx")) ; local x = f:read("*a") ; f:close() ; f = assert(io.open("00_Core/gamedata/meshes/anomaly_weapons/hud_hands_animation/zm_hud_hands_compass.omf", "rb")) ; local o = f:read("*a") ; f:close() ; local n = 0
	for m in x:gmatch("(zm_compass_[%w_]+)[\r\n]") do n = n + 1 ; ok(o:find(m, 1, true), m) end ; eq(n, 8) ; rawset(_G, "zm_f11_carry", nil)
end)
test("f31: in the lens a number is whole or cropped at the edge, its stroke under the line", function()
	rawset(_G, "class", function(n) rawset(_G, n, {}) ; return function() end end) ; local U = H.load_script("zm_f31_lens_ui") ; rawset(_G, "class", nil) ; local t, d = U.scale(180) ; local mid = false ; for _, s in ipairs(t) do if math.abs(s[1] - U.W / 2) < 1e-6 then mid = s[2] end end ; ok(mid, "a long stroke") ; eq(#d, 3) ; eq(U.row_of(0.92), 0) ; eq(U.row_of(0.7), 1) ; eq(U.row_of(0.15), 3) ; eq(d[1][2] .. d[2][2] .. d[3][2], "180") ; ok(#t <= 8)
	for r = 0, 359, 0.5 do local a, b = U.scale(r) ; ok(#a <= 8 and #b <= 9 and #b >= 1, r .. ": " .. #a .. " " .. #b) end
end)
test("f31: the lens is as bright as the day, or the lamp", function()
	local C = comp() ; C.E.torch = function() return false end ; C.E.sun = function() return 0.45 end ; ok(C.light() > 0.9) ; C.E.sun = function() return 0.02 end ; ok(C.light() < 0.2) ; C.E.torch = function() return true end ; eq(C.light(), 0.7) ; rawset(_G, "zm_f11_carry", nil)
end)
test("f31: real anomalies pull, not radiation, not those switched off or far away", function()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; local E = H.load_script("zm_f31_compass").E ; local n = 0
	local function P(x, z) return { x = x, y = 0, z = z } end
	local function field(s, x) n = n + 1 ; local id = n return { object = { id = function() return id end, section = function() return s end, position = function() return P(x, 0) end } } end
	local actor = rawget(db, "actor") ; db.actor = { position = function() return P(0, 0) end }
	E.fields = function() return { a = field("zone_mine_gravitational_strong", 6), b = field("zone_radioactive_weak", 3), c = field("zone_mine_electric_strong", 5), d = field("zone_mine_acidic_weak", 40), e = field("zone_field_psychic_weak", 2) }, {} end
	local t = E.anomalies() ; eq(#t, 2)
	local f = E.fields() ; local off = {} ; for _, b in pairs(f) do if b.object:section():find("electric") then off[b.object:id()] = false end end ; E.fields = function() return f, off end
	t = E.anomalies() ; eq(#t, 1) ; eq(t[1].x, 6) ; db.actor = actor
end)
