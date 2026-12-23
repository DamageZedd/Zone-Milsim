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
