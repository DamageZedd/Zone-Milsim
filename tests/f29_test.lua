-- Offline tests for F29 Raid with a plan.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local function raid()
	H.reset() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; H.load_script("zm_f28_ambush")
	local R = H.load_script("zm_f29_raid") ; local E = R.E ; local w = { now = 0, h = 10, me = { 0, 0, 0 }, level = "a", foes = { { id = 9, x = 0, y = 1, z = 300 }, { id = 10, x = 30, y = 1, z = 300 }, { id = 11, x = 0, y = 1, z = 600 } }, said = {}, paid = 0, mortar = true, clear = true }
	E.now = function() return w.now end ; E.gt = function(id) return ({ seen = "seen %d", minus = "minus %d", taken = "taken %d", in_min = "%d:%02d", h_hour = "H %s" })[id] or id end ; E.clock = function() return "14:20" end ; E.hours = function() return w.h end ; E.level = function() return w.level end ; E.me = function() return unpack(w.me) end ; E.ok = function() return true end
	E.say = function(t) w.said[#w.said + 1] = t end ; E.foes = function() return w.foes end ; E.comm = function() return "bandit" end ; E.view = function() if w.look then return { x = w.me[1], y = 1, z = w.me[3] }, w.look end end ; E.clear = function() return w.clear end ; E.mortar = function() return w.mortar end ; E.fire_plan = function(x, z) w.shells = { x, z } end
	E.hold = function() w.held = true end ; E.go = function(p) w.went = p end ; E.free = function() w.held = false end ; E.pay = function(n) w.paid = w.paid + n end
	R.on_game_start() ; H.fire("actor_on_first_update")
	function w.pass(ms) for _ = 1, ms / 250 do w.now = w.now + 250 ; R.tick(w.now) end end
	return R, w
end
test("f29: the order knows only what was seen through glass or told by the squad", function()
	local R, w = raid() ; ok(R.plan(5, 295)) ; w.pass(1000) ; eq(#R.job().who, 0) ; w.look = { x = 0, y = 0, z = 1 } ; w.clear = false ; w.pass(500) ; eq(#R.job().who, 0, "a wall") ; w.clear = true ; w.pass(1000) ; eq(R.job().who[1].hi, 1, "the one behind is no part of it, the other is not looked at") ; eq(w.said[1], "seen 1")
	zm_core.emit("contact_spotted", { npc_id = 10 }) ; eq(R.job().who[1].hi, 2) ; zm_core.emit("contact_spotted", { npc_id = 11 }) ; eq(R.job().who[1].hi, 2)
end)
test("f29: H-hour: hold, count down, squad and mortar at once, then the place is taken", function()
	local R, w = raid() ; R.plan(0, 300) ; w.look = { x = 0, y = 0, z = 1 } ; w.pass(500) ; R.next_wait() ; ok(w.held) ; eq(R.wait_text(), "3:00") ; R.toggle_mortar() ; w.pass(121000) ; eq(w.said[#w.said], "minus 60") ; w.pass(55000) ; eq(w.said[#w.said], "minus 10") ; eq(w.went, nil) ; w.pass(5000) ; eq(w.said[#w.said], "now") ; eq(w.went.z, 300) ; eq(w.shells[2], 300)
	w.me = { 0, 0, 280 } ; w.pass(10000) ; ok(R.current(), "they still stand") ; w.foes = {} ; w.pass(5000) ; ok(R.current()) ; w.pass(2000) ; eq(R.current(), nil) ; eq(w.paid, 2000) ; eq(R.outcome(), "done")
end)
test("f29: a shot before H-hour starts it early; choices; calling off", function()
	local R, w = raid() ; R.plan(0, 300) ; R.next_wait() ; zm_core.emit("f28_sprung", 0) ; eq(w.said[#w.said], "early") ; ok(w.went and R.current().on) ; ok(not R.plan(1, 1), "one is under way") ; R.call_off() ; eq(R.current(), nil) ; eq(R.outcome(), nil, "no debrief") ; eq(w.shells, nil)
	R.plan(0, 300) ; for _ = 1, 4 do R.next_wait() end ; eq(R.current().left, 0) ; R.next_wait() ; eq(R.current().left, nil) ; eq(w.held, false) ; zm_core.emit("f28_sprung", 0) ; ok(not R.current().on) ; local t = {} ; R.zm_feature.save(t) ; R.zm_feature.load({}) ; eq(R.current(), nil) ; R.zm_feature.load(t) ; eq(R.current().z, 300) ; w.level = "b" ; R.next_wait() ; w.pass(200000) ; ok(not R.current().on, "not while you are elsewhere")
end)
test("f29: its order stands among the jobs and is summed up when taken", function()
	local R, w = raid() ; H.load_script("zm_f19_map").E.level = function() return "a" end ; local O = H.load_script("zm_f24_orders") ; rawset(_G, "task_manager", { get_task_manager = function() return { task_info = {} } end }) ; local E, pages = O.E, {} ; E.gt = function(id) return ({ enemy = "E %s", heads = "%s %d-%d", counted = "%s =%d", target = "T %s %s", d_time = "%d %d", reported = "%s %d", own = "%d", h_hour = "H %s", way = "%d %d", signal = "%s" })[id] or id end ; E.tr = function(s) return s end ; E.clock = function() return "14:20" end ; E.who = function(c) return c end ; E.hours = function() return w.h end ; E.level = function() return "a" end ; E.squad = function() return 1 end ; E.mortar = function() end ; E.evac = function() end ; E.page = function(t) pages[#pages + 1] = t end
	R.plan(0, 300) ; eq(O.turn(), "zm_raid") ; ok(O.paragraphs(O.sheet())[1][2]:find("enemy_unknown")) ; ok(O.paragraphs(O.sheet())[3][2]:find("H not_set")) ; w.look = { x = 0, y = 0, z = 1 } ; w.pass(500) ; O.list() ; ok(O.paragraphs(O.sheet())[1][2]:find("bandit =1")) ; O.watch() ; R.next_wait() ; zm_core.emit("f28_sprung", 0) ; w.foes = {} ; w.me = { 0, 0, 290 } ; w.pass(8000) ; O.watch() ; O.watch() ; eq(pages[1], "t_done") ; R.plan(1, 1) ; O.watch() ; R.call_off() ; O.watch() ; O.watch() ; eq(#pages, 1) ; rawset(_G, "task_manager", nil)
end)
