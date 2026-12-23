-- F03 AI Medics tests (auto-run by run_tests.lua; harness is global H).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local saved = {}
local function set_global(k, v)
	if saved[k] == nil then saved[k] = { v = rawget(_G, k) } end
	rawset(_G, k, v)
end
local function restore_globals()
	for k, s in pairs(saved) do rawset(_G, k, s.v) end
	saved = {}
end

local FRIEND, NEUTRAL, ENEMY = 0, 1, 2

-- Vanilla xr_help_wounded stand-in: records whether the original ran.
local function make_vanilla()
	local v = { orig_calls = 0, help_calls = 0 }
	v.evaluator_wounded_exist = {}
	function v.evaluator_wounded_exist.find_valid_target(self)
		v.orig_calls = v.orig_calls + 1
		return "orig"
	end
	function v.evaluator_wounded_exist.evaluate(self) v.evals = (v.evals or 0) + 1 return false end      -- danger nearby, or helping switched off
	function v.help_wounded(npc) v.help_calls = v.help_calls + 1 end
	return v
end

local function npc(id, x, opts)
	opts = opts or {}
	local n = H.make_npc(id, { pos = { x = x, y = 0, z = 0 } })
	n._rel = opts.rel or FRIEND
	n._items = opts.items or { medkit = { id = function() return id * 100 end } }
	n._enemy = opts.enemy
	function n:relation() return self._rel end
	function n:object(sec) return self._items[sec] end
	function n:best_enemy() return self._enemy end
	function n:level_vertex_id() return id end
	return n
end

local released
local function boot(mcm)
	local vanilla = make_vanilla()
	set_global("xr_help_wounded", vanilla)
	set_global("game_object", { friend = FRIEND, neutral = NEUTRAL, enemy = ENEMY })
	set_global("actor_menu", { set_msg = function() end })
	set_global("game", { translate_string = function(s) return s end })
	released = {}
	set_global("alife_release_id", function(id) released[#released + 1] = id end)
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core") ; core.on_game_start()
	local f03 = H.load_script("zm_f03_medics") ; f03.on_game_start()
	db.actor = H.make_npc(0, { pos = { x = 0, y = 0, z = 0 } })
	function db.actor:level_vertex_id() return 7 end
	H.fire("actor_on_first_update")
	return core, f03, vanilla
end

local function evaluator(n) return { object = n, a = {} } end

local function run(ms, step)
	step = step or 250
	local t = 0
	while t < ms do H.clock = H.clock + step ; t = t + step ; H.fire("actor_on_update") end
end

local function T(name, fn)
	test("f03: " .. name, function()
		local ok_, err = pcall(fn)
		restore_globals()
		db.actor = nil
		if not ok_ then error(err, 0) end
	end)
end

T("vanilla target search runs untouched when player is up", function()
	local core, f03, v = boot()
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(21, 5))), "orig")
	eq(v.orig_calls, 1)
end)

T("companion picks the downed player as help target", function()
	local core, f03, v = boot()
	H.add_companion_squad(100, { 21 })
	core.set_actor_downed(true, {})
	local ev = evaluator(npc(21, 10))
	eq(v.evaluator_wounded_exist.find_valid_target(ev), true)
	eq(ev.a.selected_id, 0, "targets actor")
	eq(ev.a.vertex_id, 7, "actor vertex")
	eq(f03.medic_id(), 21)
end)

T("only one medic claims the player; companion beats a friendly", function()
	local core, f03, v = boot()
	H.add_companion_squad(100, { 21 })
	local comp, friendly = npc(21, 20), npc(30, 5)
	core.set_actor_downed(true, {})
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(friendly)), "orig", "friendly waits while a companion is available")
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(comp)), true)
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(22, 3))), "orig", "second medic not claimed")
end)

T("friendly NPC helps when no companion; never enemies or out of range", function()
	local core, f03, v = boot()
	core.set_actor_downed(true, {})
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(40, 5, { rel = ENEMY }))), "orig", "enemy")
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(41, 500))), "orig", "out of range")
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(30, 5))), true, "friendly")
end)

T("companions-only mode ignores friendlies", function()
	local core, f03, v = boot({ ["zm/f03/friendlies_help"] = false })
	core.set_actor_downed(true, {})
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(30, 5))), "orig")
end)

T("medic next to the player revives after revive_s and uses a medkit", function()
	local core, f03, v = boot({ ["zm/f03/revive_s"] = 4 })
	H.add_companion_squad(100, { 21 })
	local revived_by
	core.on("f03_revived", function(mid) revived_by = mid end, "core")
	core.set_actor_downed(true, {})
	v.evaluator_wounded_exist.find_valid_target(evaluator(npc(21, 1)))
	run(3000)
	ok(core.is_actor_downed(), "still down at 3 s")
	run(1500)
	ok(not core.is_actor_downed(), "revived")
	eq(revived_by, 21)
	eq(released[1], 2100, "medkit consumed")
	eq(f03.medic_id(), nil, "claim released")
end)

T("far medic does not revive; dead medic is replaced", function()
	local core, f03, v = boot({ ["zm/f03/revive_s"] = 2 })
	H.add_companion_squad(100, { 21, 22 })
	local m1 = npc(21, 15)
	core.set_actor_downed(true, {})
	v.evaluator_wounded_exist.find_valid_target(evaluator(m1))
	run(3000)
	ok(core.is_actor_downed(), "too far to treat")
	m1._alive = false
	run(250)
	eq(f03.medic_id(), nil, "dead medic released")
	v.evaluator_wounded_exist.find_valid_target(evaluator(npc(22, 1)))
	run(2500)
	ok(not core.is_actor_downed(), "second medic revived")
end)

T("medic without medkit cannot revive when required", function()
	local core, f03, v = boot({ ["zm/f03/revive_s"] = 1 })
	H.add_companion_squad(100, { 21 })
	local medic = npc(21, 1, { items = {} })
	core.set_actor_downed(true, {})
	v.evaluator_wounded_exist.find_valid_target(evaluator(medic))
	run(2000)
	ok(core.is_actor_downed(), "no medkit, no revive")
	eq(f03.medic_id(), nil, "released")
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(medic)), "orig", "blacklisted for a while")
end)

T("medkit not required: revive without one", function()
	local core, f03, v = boot({ ["zm/f03/revive_s"] = 1, ["zm/f03/need_medkit"] = false })
	H.add_companion_squad(100, { 21 })
	core.set_actor_downed(true, {})
	v.evaluator_wounded_exist.find_valid_target(evaluator(npc(21, 1, { items = {} })))
	run(1500)
	ok(not core.is_actor_downed())
end)

T("vanilla help_wounded callback skips the actor target", function()
	local core, f03, v = boot()
	local medic = npc(21, 1)
	db.storage[21] = { help_wounded = { selected_id = 0 } }
	v.help_wounded(medic)
	eq(v.help_calls, 0, "vanilla skipped for actor")
	db.storage[21] = { help_wounded = { selected_id = 55 } }
	v.help_wounded(medic)
	eq(v.help_calls, 1, "vanilla runs for NPC targets")
	db.storage[21] = nil
end)

T("companion medic treats an injured patient out of combat", function()
	local core, f03 = boot({ ["zm/f03/treat_s"] = 3 })
	H.add_companion_squad(100, { 21 })
	local medic = npc(21, 1)
	local treated
	core.on("f03_medic_treated", function(pid, mid) treated = pid .. ":" .. mid end, "core")
	core.emit("f10_injured", 0)
	run(29000)
	eq(treated, nil, "30 s grace after the injury")
	medic._enemy = { id = function() return 99 end }
	run(4000)
	eq(treated, nil, "not while fighting")
	medic._enemy = nil
	run(3500)
	eq(treated, "0:21")
	eq(released[1], 2100, "treatment used a medkit")
	treated = nil
	core.emit("f10_healed", 0)
	run(4000)
	eq(treated, nil, "healed patients are dropped")
end)

T("disable releases claim and leaves vanilla alone", function()
	local core, f03, v = boot()
	H.add_companion_squad(100, { 21 })
	core.set_actor_downed(true, {})
	v.evaluator_wounded_exist.find_valid_target(evaluator(npc(21, 5)))
	H.mcm_values["zm/core/f03_enabled"] = false
	H.fire("on_option_change")
	eq(f03.medic_id(), nil)
	eq(v.evaluator_wounded_exist.find_valid_target(evaluator(npc(21, 5))), "orig")
end)

T("medic without medkit does not treat when required", function()
	local core, f03 = boot({ ["zm/f03/treat_s"] = 2 })
	H.add_companion_squad(100, { 21 })
	npc(21, 1, { items = {} })
	local treated
	core.on("f03_medic_treated", function(pid) treated = pid end, "core")
	core.emit("f10_injured", 0)
	run(40000)
	eq(treated, nil)
end)

T("a medic comes even when the vanilla check says no (danger, helping off); nobody else does", function()
	local core, f03, v = boot()
	H.add_companion_squad(100, { 21 })
	local ev = evaluator(npc(21, 10))
	eq(v.evaluator_wounded_exist.evaluate(ev), false, "player is up: vanilla rules")
	core.set_actor_downed(true, {})
	eq(v.evaluator_wounded_exist.evaluate(ev), true) ; eq(ev.a.selected_id, 0) ; eq(f03.medic_id(), 21)
	eq(v.evaluator_wounded_exist.evaluate(evaluator(npc(40, 5, { rel = ENEMY }))), false, "enemy")
	core.set_actor_downed(false) ; eq(v.evaluator_wounded_exist.evaluate(ev), false)
end)
