-- F10 Lasting Injuries tests (auto-run by run_tests.lua; harness is global H).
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

local speeds, cams, moving
local function env()
	speeds, cams, moving = {}, {}, false
	set_global("speed", {
		add_speed = function(k, v) speeds[k] = v end,
		remove_speed = function(k) speeds[k] = nil end,
	})
	local lvl = {}
	for k, v in pairs(level) do lvl[k] = v end
	lvl.add_cam_effector = function(f, id, cyclic) cams[id] = { f = f, cyclic = cyclic } ; return 1 end
	lvl.remove_cam_effector = function(id) cams[id] = nil end
	set_global("level", lvl)
	set_global("IsMoveState", function(s) return moving and s == "mcFwd" end)
	set_global("get_console_cmd", function(t, name) if name == "ai_aim_min_angle" then return 0.2 end end)
	set_global("actor_menu", { set_msg = function() end })
	set_global("game", { translate_string = function(s) return s end })
end

local function boot(mcm)
	env()
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core") ; core.on_game_start()
	local f10 = H.load_script("zm_f10_injuries") ; f10.on_game_start()
	db.actor = H.make_npc(0)
	db.actor._slot = 2
	function db.actor:active_slot() return self._slot end
	H.fire("actor_on_first_update")
	return core, f10
end

local function comp(id)
	local n = H.make_npc(id)
	n._aim = nil
	function n:set_aim_params(a, b, c, d) self._aim = { a, b, c, d } end
	return n
end

local function run(ms, step)
	step = step or 1000
	local t = 0
	while t < ms do H.clock = H.clock + step ; t = t + step ; H.fire("actor_on_update") end
end

local function item(sec) return { section = function() return sec end } end

local function T(name, fn)
	test("f10: " .. name, function()
		local ok_, err = pcall(fn)
		restore_globals()
		db.actor = nil
		if not ok_ then error(err, 0) end
	end)
end

T("revived player gets limp and aim shake; event emitted", function()
	local core, f10 = boot()
	local inj
	core.on("f10_injured", function(id) inj = id end, "core")
	core.set_actor_downed(true, {})
	core.set_actor_downed(false)
	eq(inj, 0, "f10_injured(0)")
	ok(f10.is_injured(0))
	run(1000)
	ok(speeds.zm_f10_run and speeds.zm_f10_run < 1, "run slowed")
	ok(speeds.zm_f10_sprint and speeds.zm_f10_sprint < 1, "sprint slowed")
	ok(cams[f10.AIM_CAM_ID] and cams[f10.AIM_CAM_ID].cyclic, "aim shake with weapon out")
end)

T("aim shake only while a weapon is in hand; limp only when moving", function()
	local core, f10 = boot()
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	db.actor._slot = 0
	run(1000)
	eq(cams[f10.AIM_CAM_ID], nil, "no shake without weapon")
	eq(cams[f10.LIMP_CAM_ID], nil, "no limp standing still")
	moving = true
	run(1000)
	ok(cams[f10.LIMP_CAM_ID], "limp step while moving")
end)

T("bleeding out does not injure", function()
	local core, f10 = boot()
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false, nil, true)
	ok(not f10.is_injured(0))
end)

T("medkit cures the player and removes effects", function()
	local core, f10 = boot()
	local healed
	core.on("f10_healed", function(id) healed = id end, "core")
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	run(3000) -- past the 2 s cure grace
	H.fire("actor_on_item_use", item("bandage"), "bandage")
	ok(f10.is_injured(0), "bandage does not cure")
	H.fire("actor_on_item_use", item("medkit_army"), "medkit_army")
	ok(not f10.is_injured(0), "medkit cures")
	eq(healed, 0)
	eq(speeds.zm_f10_run, nil, "speed restored")
	eq(cams[f10.AIM_CAM_ID], nil, "shake removed")
end)

T("medic treatment (F03) and surgery (F02) cure", function()
	local core, f10 = boot()
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	core.emit("f03_medic_treated", 0, 21)
	ok(not f10.is_injured(0), "medic cured")
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	core.emit("limb_treated", 0, "leftleg", "bandage")
	ok(f10.is_injured(0), "bandage via F02 does not cure")
	core.emit("limb_treated", 0, "leftleg", "surgery")
	ok(not f10.is_injured(0), "surgery cures")
end)

T("injury wears off after duration", function()
	local core, f10 = boot({ ["zm/f10/duration_min"] = 1 })
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	run(59000)
	ok(f10.is_injured(0), "still injured at 59 s")
	run(2000)
	ok(not f10.is_injured(0), "healed after 60 s")
	eq(speeds.zm_f10_run, nil)
end)

T("revived companion gets aim penalty; cured restores", function()
	local core, f10 = boot()
	H.add_companion_squad(100, { 21 })
	local c = comp(21)
	core.mark_npc_downed(21, true, {})
	core.mark_npc_downed(21, false)
	ok(f10.is_injured(21))
	run(1000)
	ok(c._aim and c._aim[2] > 0.2, "wider firing cone")
	core.emit("f03_medic_treated", 21, 22)
	ok(not f10.is_injured(21))
	eq(c._aim[2], -1, "reverted to vanilla")
end)

T("dead or non-companion NPCs are not injured", function()
	local core, f10 = boot()
	H.add_companion_squad(100, { 21 })
	local c = comp(21) ; c._alive = false
	core.mark_npc_downed(21, true, {}) ; core.mark_npc_downed(21, false)
	ok(not f10.is_injured(21), "dead")
	comp(30)
	core.mark_npc_downed(30, true, {}) ; core.mark_npc_downed(30, false)
	ok(not f10.is_injured(30), "stranger")
end)

T("injuries persist through save/load with remaining time", function()
	local core, f10 = boot({ ["zm/f10/duration_min"] = 10 })
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	run(60000)
	local m = {} ; H.fire("save_state", m)
	local ms = m.zone_milsim.f10.injured[0]
	ok(ms and ms <= 541000 and ms >= 539000, "saved " .. tostring(ms)) -- 1 s tick granularity
	H.reset() ; restore_globals()
	env()
	H.set_mcm({ ["zm/f10/duration_min"] = 10 })
	local c2 = H.load_script("zm_core") ; c2.on_game_start()
	local f2 = H.load_script("zm_f10_injuries") ; f2.on_game_start()
	H.fire("load_state", m)
	db.actor = H.make_npc(0)
	function db.actor:active_slot() return 2 end
	H.fire("actor_on_first_update")
	ok(f2.is_injured(0), "injured after load")
	run(1000)
	ok(speeds.zm_f10_run, "effects re-applied")
end)

T("disable clears effects", function()
	local core, f10 = boot()
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	run(1000)
	H.mcm_values["zm/core/f10_enabled"] = false
	H.fire("on_option_change")
	eq(speeds.zm_f10_run, nil)
	eq(cams[f10.AIM_CAM_ID], nil)
end)

T("works without the speed module", function()
	local core, f10 = boot()
	set_global("speed", nil)
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	run(2000)
	ok(f10.is_injured(0))
	ok(not H.log_has("error"), "no errors")
end)

T("the medkit that revived you does not instantly cure (2 s grace)", function()
	local core, f10 = boot()
	core.set_actor_downed(true, {}) ; core.set_actor_downed(false)
	H.fire("actor_on_item_use", item("medkit"), "medkit")
	ok(f10.is_injured(0), "still injured right after revive")
end)

T("a broken leg limps and a broken arm shakes until splinted; the option turns it off", function()
	local core = boot() ; moving = true
	core.set_limb(0, "leftleg", "fracture", true) ; run(2000)
	ok(speeds["zm_f10_run"]) ; eq(cams[99351], nil, "aim is steady")
	core.set_limb(0, "rightarm", "fracture", true) ; run(1000) ; ok(cams[99351], "arm shakes")
	core.set_limb(0, "leftleg", "splinted", true) ; run(2000) ; eq(speeds["zm_f10_run"], nil) ; ok(cams[99351])
	core.set_limb(0, "rightarm", "fracture", false) ; run(1000) ; eq(cams[99351], nil)
	core = boot({ ["zm/f10/fractures"] = false }) ; moving = true
	core.set_limb(0, "leftleg", "fracture", true) ; run(2000) ; eq(speeds["zm_f10_run"], nil)
end)
