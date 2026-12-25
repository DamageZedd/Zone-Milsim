-- Offline tests for F24 Mission orders.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function orders()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; H.load_script("zm_f19_map")
	local O = H.load_script("zm_f24_orders") ; local E = O.E
	local w = { now = 100000, h = 10, level = "a", radio = true, me = { 0, 0 }, tasks = { { id = "t1", title = "%c[255,1,2,3]Kill  them\\nall", target = 7 }, { id = "t2", title = "Fetch", target = nil } }, at = { x = 100, z = 0, level = "a", who = { bandit = 5 } }, pages = {}, sent = {}, fight = true }
	E.now = function() return w.now end ; E.gt = function(id) return ({ heads = "%s %d-%d", enemy = "E %s", reported = "%s %d", own = "own %d", target = "T %s %s", way = "%d m %03d", signal = "smoke %s", d_time = "%d:%02d", d_fights = "%d %d %d", d_kills = "%d %d", d_downs = "%d" })[id] or id end
	E.tr = function(s) return s end ; E.hours = function() return w.h end ; E.clock = function() return "14:20" end ; E.random = function() return 0.5 end ; E.level = function() return w.level end ; E.radio = function() return w.radio end ; E.squad = function() return 2 end
	E.me = function() return w.me[1], w.me[2] end ; E.mortar = function() return "ready" end ; E.evac = function() return true end ; E.fighting = function() return w.fight end ; E.casualty = function() return w.cas end ; E.send = function(x, z) w.sent[#w.sent + 1] = { x, z } return true end
	E.page = function(t, l) w.pages[#w.pages + 1] = { t, l } end ; E.rally = function() if w.rally then return w.rally[1], w.rally[2] end end ; E.tasks = function() return w.tasks end ; E.outcome = function() return "done" end ; E.look = function() return w.at end ; E.who = function(c) return c end
	return O, w
end
test("f24: five paragraphs with target, strength as a range and a clean title", function()
	local O, w = orders() ; eq(O.turn(), "list") ; ok(O.listing()) ; eq(O.sheet(), nil) ; eq(O.pick("t1"), "t1") ; local b = O.sheet() ; eq(b.title, "Kill them all") ; local p = O.paragraphs(b) ; eq(#p, 5) ; ok(p[1][2]:find("E bandit 3%-7"), p[1][2]) ; ok(p[2][2]:find("T 210 200 a"), p[2][2]) ; eq(p[3][2], "no_rally") ; eq(p[5][2], "no_signal")
	w.rally = { 0, 0 } ; p = O.paragraphs(b) ; eq(p[3][2], "100 m 090") ; eq(p[5][2], "smoke 200 200") ; w.level = "b" ; eq(O.paragraphs(b)[3][2], "elsewhere") ; eq(O.target(), nil) ; w.level = "a" ; eq(O.target(), 100)
	eq(O.turn(), "list") ; O.pick("t2") ; ok(O.paragraphs(O.sheet())[2][2]:find("target_unknown")) ; eq(O.turn(), "list") ; eq(O.turn(), nil) ; eq(O.pick("no"), nil) ; w.tasks = { w.tasks[1] } ; eq(O.turn(), "t1") ; eq(O.turn(), nil)
end)
test("f24: a report gets old; the radio brings a new one after two hours", function()
	local O, w = orders() ; O.list() ; O.pick("t1") ; w.at = { x = 300, z = 50, level = "a", who = {} } ; eq(O.target(), 100, "still where he was reported") ; ok(not O.ask()) ; w.h = 12 ; w.radio = false ; ok(not O.can_ask()) ; w.radio = true ; ok(O.ask()) ; eq(O.target(), 300) ; ok(O.paragraphs(O.sheet())[1][2]:find("enemy_unknown"))
	w.at = nil ; w.h = 15 ; ok(O.ask()) ; eq(O.target(), nil)
end)
test("f24: smoke at your feet in a fight sends the squad to the rally point, once", function()
	local O, w = orders() ; ok(not O.smoke({ x = 2, z = 2 }), "no rally point") ; w.rally = { 50, 60 } ; ok(not O.smoke({ x = 40, z = 0 }), "too far") ; w.fight = false ; ok(not O.smoke({ x = 2, z = 2 })) ; w.fight = true ; w.cas = true ; ok(not O.smoke({ x = 2, z = 2 }), "that smoke is for the bearers") ; w.cas = nil
	ok(O.smoke({ x = 2, z = 2 })) ; eq(w.sent[1][2], 60) ; ok(not O.smoke({ x = 2, z = 2 })) ; w.now = w.now + 61000 ; ok(O.smoke({ x = 2, z = 2 }))
end)
test("f24: a debrief when the job is over; kept in the save", function()
	local O, w = orders() ; O.on_game_start() ; H.fire("actor_on_first_update") ; O.watch() ; zm_core.emit("f16_report", { shots = 30, hits = 9, kills = 3, squad = 1, downs = 1 }) ; local t = {} ; O.zm_feature.save(t) ; O.zm_feature.load(t) ; w.tasks = { w.tasks[2] } ; w.h = 12.5 ; O.watch() ; eq(#w.pages, 0, "looked for twice") ; O.watch()
	eq(w.pages[1][1], "t_done") ; eq(w.pages[1][2][2], "2:30") ; eq(w.pages[1][2][3], "1 30 9") ; eq(w.pages[1][2][5], "1") ; O.watch() ; eq(#w.pages, 1)
end)
test("f24: the map keeps one rally point; marks of others do not disturb it", function()
	orders() ; local M = zm_f19_map ; M.E.level = function() return "zaton" end ; M.set_tool("rally") ; M.click(1, 2, 5) ; eq((M.state()), "line", "back to the bearing tool") ; M.set_tool("rally") ; M.click(3, 4, 5) ; eq(#M.list(), 1) ; eq(M.rally(), 3) ; M.info_mark(9, 9, "bandits", "zaton") ; M.info_mark(9, 9, "x", "k00_marsh") ; eq(#M.list(), 2)
	M.set_tool("rub") ; M.click(9, 9, 2) ; eq(#M.list(), 1) ; eq(M.rally(), 3)
end)
