-- The in-game dry run (zm_dryrun) must be asleep unless it is asked for.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

test("dry run: loads, and its key does nothing without debug", function()
	H.reset() ; H.set_mcm({ ["zm/core/dryrun_key"] = 78 })
	H.load_script("zm_core").on_game_start()
	local D = H.load_script("zm_dryrun") ; D.on_game_start() ; H.fire("actor_on_first_update")
	local n = 0 ; D.start = function() n = n + 1 end
	H.fire("on_key_press", 78) ; eq(n, 0) ; ok(not D.is_running())
	H.reset() ; H.set_mcm({ ["zm/core/dryrun_key"] = 78, ["zm/core/debug"] = true })
	H.load_script("zm_core").on_game_start()
	D = H.load_script("zm_dryrun") ; D.on_game_start() ; H.fire("actor_on_first_update") ; D.start = function() n = n + 1 end
	H.fire("on_key_press", 78) ; eq(n, 1) ; H.fire("on_key_press", -1) ; eq(n, 1)
end)

test("core: a stalker taken on alone counts as companion", function()
	H.reset() ; H.set_mcm({})
	local C = H.load_script("zm_core") ; C.on_game_start()
	local old_db, old_level = rawget(_G, "db"), rawget(_G, "level")
	local objs = {}
	for id, mine in pairs({ [31] = true, [32] = false }) do objs[id] = { id = function() return id end, has_info = function() return mine end } end
	rawset(_G, "db", { OnlineStalkers = { 31, 32, 33 }, storage = {} }) ; rawset(_G, "level", { object_by_id = function(id) return objs[id] end })
	local l = C.get_companions() ; local one, two = C.is_companion(31), C.is_companion(32)
	rawset(_G, "db", old_db) ; rawset(_G, "level", old_level)
	eq(#l, 1) ; eq(l[1], 31) ; ok(one) ; ok(not two)
end)
