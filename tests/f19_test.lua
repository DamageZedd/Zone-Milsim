-- Offline tests for F19 Map and compass.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function tick() H.clock = H.clock + 4000 ; H.fire("actor_on_update") end
local function map()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start()
	local M = H.load_script("zm_f19_map") ; local E = M.E ; local w = { now = 1000, have = true, level = "l01_escape", az = 90, free = true, given = 0, msg = {}, fired = {} }
	E.now = function() return w.now end ; E.gt = function(id) return id end ; E.cfg = function(k) return w[k] end ; E.random = function() return 0.5 end ; E.carried = function() return w.have end
	E.level = function() return w.level end ; E.heading = function() return w.az end ; E.free = function() return w.free end ; E.window = function(on) w.win = on end
	E.msg = function(id) w.msg[#w.msg + 1] = id end ; E.sound = function() end ; E.give = function() w.given = w.given + 1 ; w.have = true end ; E.spot = function(on) w.spot = on end
	E.fire = function(x, z) return w.radio and function() w.fired[#w.fired + 1] = { x, z } end or nil end
	rawset(_G, "zm_f19_map_ui", { reset = function() end, show = function() end }) ; M.on_game_start() ; H.fire("actor_on_first_update")
	return M, w
end

test("f19: a line from the landmark leads back to where you stand", function()
	local M, w = map() ; M.open() ; ok(w.win) ; eq(M.sight_list()[1].az, 90)
	eq(M.click(100, 50, 5), "line") ; local x, z = M.line_end(M.list()[1]) ; ok(x < -1000 and math.abs(z - 50) < 0.01, "landmark in the east: you are west of it")
	M.close() ; ok(not w.win) ; w.az = 0 ; M.open() ; M.click(-100, 300, 5) ; local a, b = M.line_end(M.list()[2]) ; ok(math.abs(a + 100) < 0.01 and b < 0, "landmark in the north: you are south of it")
	eq(#M.sight_list(), 1, "an old compass bearing is gone")
end)
test("f19: a lased place comes with its distance", function()
	local M, w = map() ; zm_core.emit("vector21_lased", { azim_deg = 180.2, range = 300 }) ; M.open() ; eq(#M.sight_list(), 2) ; M.choose(2) ; M.click(10, 20, 5)
	local x, z = M.line_end(M.list()[1]) ; ok(math.abs(x - 10) < 0.01 and math.abs(z - 320) < 0.01, "300 m north of it") ; w.now = w.now + 700000 ; M.close() ; M.open() ; eq(#M.sight_list(), 1, "forgotten after ten minutes")
end)
test("f19: cross, distance, rubber; every level has its own sheet", function()
	local M, w = map() ; M.open() ; M.set_tool("cross") ; M.click(0, 0, 5) ; M.set_tool("way") ; eq(M.click(0, 100, 5), "first") ; M.click(30, 140, 5) ; eq(#M.list(), 2)
	local d, az = M.way(0, 100, 30, 140) ; eq(d, 50) ; eq(math.floor(az + 0.5), 37) ; M.set_tool("rub") ; eq(M.click(200, 200, 5), nil) ; M.click(16, 119, 5) ; eq(#M.list(), 1) ; eq(M.list()[1].k, "cross")
	w.level = "zaton" ; eq(#M.list(), 0) ; w.level = "l01_escape" ; for i = 1, 40 do M.set_tool("cross") ; M.click(i, i, 1) end ; eq(#M.list(), 30, "the oldest are rubbed out") ; M.wipe() ; eq(#M.list(), 0)
	eq(M.grid(-135, 127), "186 212") ; eq(M.square(-135), "18")
end)
test("f19: nothing without the paper, a sheet or free hands", function()
	local M, w = map() ; w.have = false ; M.open() ; eq(w.msg[#w.msg], "none") ; w.have = true ; w.level = "l10u_bunker" ; M.open() ; eq(w.msg[#w.msg], "no_sheet") ; w.level = "zaton" ; w.free = false ; M.open() ; ok(not M.is_open())
	w.free = true ; M.open() ; zm_core.emit("actor_downed", {}) ; ok(not M.is_open(), "going down drops the map")
end)
test("f19: the arrow leaves the PDA; the option and switching off bring it back; the first map is free", function()
	local M, w = map() ; tick() ; eq(w.spot, false) ; eq(w.given, 0, "has one already") ; w.pda_position = true ; tick() ; eq(w.spot, true) ; w.pda_position = false ; tick() ; eq(w.spot, false) ; M.zm_feature.on_disable() ; eq(w.spot, true)
	w.have = false ; M.zm_feature.load({}) ; tick() ; eq(w.given, 1) ; w.have = false ; tick() ; eq(w.given, 1, "only once")
end)
test("f19: a mortar target from the map needs the radio; marks are kept in the save", function()
	local M, w = map() ; M.open() ; M.set_tool("fire") ; eq(M.click(5, 6, 1), nil) ; w.radio = true ; M.click(5, 6, 1) ; eq(w.fired[1][2], 6) ; ok(not M.is_open())
	M.open() ; M.click(1, 2, 1) ; local t = {} ; M.zm_feature.save(t) ; M.zm_feature.load({}) ; eq(#M.list(), 0) ; M.zm_feature.load(t) ; eq(#M.list(), 1) ; rawset(_G, "zm_f19_map_ui", nil)
end)
test("f19: squad orders from the map leave one mark", function()
	local M, w = map() ; local sent = {} ; M.open() ; M.set_tool("squad") ; eq(M.click(5, 6, 1), nil) ; M.E.squad = function() return { send = function(x, z) sent[#sent + 1] = { x, z } M.squad_mark(x, z) end, follow = function() M.squad_mark(nil) end } end
	M.click(5, 6, 1) ; ok(not M.is_open()) ; M.open() ; M.set_tool("squad") ; M.click(50, 60, 1) ; eq(#sent, 2) ; eq(#M.list(), 1) ; eq(M.list()[1].x, 50) ; M.open() ; M.call_back() ; eq(#M.list(), 0) ; ok(not M.is_open()) ; rawset(_G, "zm_f19_map_ui", nil)
end)
test("f19: every sheet lies the right way round", function()
	local M = map() ; local n = 0 ; for k, s in pairs(M.SHEETS) do n = n + 1 ; ok(s[4] > s[2] and s[5] > s[3], k) end ; eq(n, 26) ; rawset(_G, "zm_f19_map_ui", nil)
end)
