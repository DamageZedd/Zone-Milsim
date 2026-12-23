-- F01 Downed State tests (auto-run by run_tests.lua; harness is global H).
local H = H
local test, eq, ok = H.test, H.eq, H.ok

-- ------------------------------------------------------------ local stubs
-- Every global this file touches is saved and restored after each test.
local saved = {}
local function set_global(k, v)
	if saved[k] == nil then saved[k] = { v = rawget(_G, k) } end
	rawset(_G, k, v)
end
local function restore_globals()
	for k, s in pairs(saved) do rawset(_G, k, s.v) end
	saved = {}
end

local function make_actor()
	local a = H.make_npc(0)
	a.health = 1
	a._crouch, a._accel = 1.0, 2.0
	a._weapon_hidden = false
	a._killed = false
	a._items = {}
	function a:set_health_ex(v) self.health = v end
	function a:hide_weapon() self._weapon_hidden = true end
	function a:restore_weapon() self._weapon_hidden = false end
	function a:get_actor_crouch_coef() return self._crouch end
	function a:set_actor_crouch_coef(v) self._crouch = v end
	function a:get_actor_walk_accel() return self._accel end
	function a:set_actor_walk_accel(v) self._accel = v end
	function a:kill() self._killed = true ; self._alive = false end
	function a:active_item() return nil end
	function a:object(sec) return self._items[sec] end
	return a
end

local function make_comp(id)
	local n = H.make_npc(id)
	n.health = 1
	function n:set_health_ex(v) self.health = v end
	function n:kill() self._alive = false end
	return n
end

local function env()
	local lvl = {}
	for k, v in pairs(level) do lvl[k] = v end
	lvl.pp = {}
	lvl.add_pp_effector = function(f, id) lvl.pp[id] = f end
	lvl.remove_pp_effector = function(id) lvl.pp[id] = nil end
	lvl.press_action = function() end
	lvl.release_action = function() end
	set_global("level", lvl)
	set_global("key_bindings", H.enum({ kCROUCH = 5, kACCEL = 6, kJUMP = 4, kWPN_1 = 22, kWPN_NEXT = 29 }))
	set_global("bind_to_dik", function(b) return b end)
	set_global("dik_to_bind", function(d) return d end)
	set_global("IsMoveState", function() return false end)
	set_global("actor_menu", { set_msg = function() end })
	set_global("game", { translate_string = function(s) return s end })
	return lvl
end

local function boot(mcm)
	local lvl = env()
	H.set_mcm(mcm or {})
	local core = H.load_script("zm_core")
	core.on_game_start()
	local f01 = H.load_script("zm_f01_downed")
	f01.on_game_start()
	db.actor = make_actor()
	H.fire("actor_on_first_update")
	return core, f01, lvl
end

local function death(who)
	local flags = { ret_value = true }
	H.fire("actor_on_before_death", who or 5, flags)
	return flags.ret_value
end

local function run_ticks(ms_total, step)
	step = step or 100
	local t = 0
	while t < ms_total do
		H.clock = H.clock + step
		t = t + step
		H.fire("actor_on_update")
	end
end

local function T(name, fn)
	test("f01: " .. name, function()
		local ok_, err = pcall(fn)
		restore_globals()
		db.actor = nil
		if not ok_ then error(err, 0) end
	end)
end

-- ------------------------------------------------------------ tests
T("lethal damage downs the player instead of killing", function()
	local core = boot()
	eq(death(5), false, "death cancelled")
	ok(core.is_actor_downed(), "downed")
	eq(core.actor_downed_info().by, 5)
	ok(db.actor.health > 0, "health restored above 0")
	ok(db.actor._weapon_hidden, "weapon holstered")
	ok(db.actor._crouch < 1.0, "crawl speed applied")
end)

T("feature off lets the player die", function()
	local core = boot({ ["zm/core/f01_enabled"] = false })
	eq(death(), true, "death not cancelled")
	ok(not core.is_actor_downed())
end)

T("bleeds out after bleedout_s and really dies", function()
	local core = boot({ ["zm/f01/bleedout_s"] = 10 })
	local bled = false
	core.on("actor_bled_out", function() bled = true end, "core")
	death()
	run_ticks(9000)
	ok(core.is_actor_downed(), "still down at 9 s")
	run_ticks(1500)
	ok(bled, "bled out event")
	ok(db.actor._killed, "actor killed")
	ok(not core.is_actor_downed())
	eq(death(), true, "death allowed once bled out")
end)

T("damage taken while downed shortens the bleed-out", function()
	local core, f01 = boot({ ["zm/f01/bleedout_s"] = 60, ["zm/f01/hit_drain_s"] = 100 })
	death()
	local before = f01.remaining_ms()
	db.actor.health = db.actor.health - 0.2 -- a hit (any damage pipeline)
	run_ticks(100)
	local lost = before - f01.remaining_ms()
	ok(lost >= 20000 - 200 and lost <= 20000 + 300, "0.2 hp * 100 s = ~20 s lost, got " .. lost)
	ok(math.abs(db.actor.health - f01.DOWNED_HP) < 1e-6, "health clamped back")
end)

T("a second lethal event while downed drains instead of killing", function()
	local core, f01 = boot({ ["zm/f01/bleedout_s"] = 60, ["zm/f01/hit_drain_s"] = 60 })
	death()
	db.actor.health = -0.5
	eq(death(), false, "still cancelled")
	ok(core.is_actor_downed())
	ok(f01.remaining_ms() < 60000 - 30000, "big drain")
end)

T("regen while downed is clamped (no free healing)", function()
	local core, f01 = boot()
	death()
	db.actor.health = 0.8
	run_ticks(100)
	ok(math.abs(db.actor.health - f01.DOWNED_HP) < 1e-6)
end)

T("revive restores movement, weapon and health", function()
	local core = boot({ ["zm/f01/revive_hp"] = 0.3 })
	death()
	core.set_actor_downed(false)
	ok(not db.actor._weapon_hidden, "weapon back")
	eq(db.actor._crouch, 1.0, "crouch coef restored")
	eq(db.actor._accel, 2.0, "walk accel restored")
	ok(math.abs(db.actor.health - 0.3) < 1e-6, "revive hp")
end)

T("self-revive with medkit only when MCM allows", function()
	local core = boot({ ["zm/f01/self_revive"] = false })
	death()
	local item = function(sec) return { section = function() return sec end } end
	local flags = { ret_value = true }
	H.fire("actor_on_item_before_use", item("medkit"), flags)
	eq(flags.ret_value, false, "medkit use blocked while downed")
	H.fire("actor_on_item_use", item("medkit"), "medkit")
	ok(core.is_actor_downed(), "no self revive")

	H.mcm_values["zm/f01/self_revive"] = true
	H.fire("on_option_change")
	flags = { ret_value = true }
	H.fire("actor_on_item_before_use", item("medkit_army"), flags)
	eq(flags.ret_value, true, "medkit allowed")
	H.fire("actor_on_item_use", item("medkit_army"), "medkit_army")
	ok(not core.is_actor_downed(), "self revived")
end)

T("blocks jump and weapon keys while downed", function()
	boot()
	local function press(bind)
		local flags = { ret_value = true }
		H.fire("on_before_key_press", bind, bind, false, flags)
		return flags.ret_value
	end
	eq(press(4), true, "jump allowed when up")
	death()
	eq(press(4), false, "jump blocked")
	eq(press(22), false, "weapon slot blocked")
end)

T("save/load keeps remaining bleed-out time", function()
	local core, f01 = boot({ ["zm/f01/bleedout_s"] = 60 })
	death()
	run_ticks(20000)
	local m = {}
	H.fire("save_state", m)
	local saved_ms = m.zone_milsim.f01.remaining_ms
	ok(saved_ms and saved_ms <= 40100 and saved_ms >= 39500, "saved remaining " .. tostring(saved_ms))
	-- new session: clock resets
	H.reset()
	env()
	H.set_mcm({ ["zm/f01/bleedout_s"] = 60 })
	local core2 = H.load_script("zm_core") ; core2.on_game_start()
	local f2 = H.load_script("zm_f01_downed") ; f2.on_game_start()
	H.fire("load_state", m)
	db.actor = make_actor()
	H.fire("actor_on_first_update")
	ok(core2.is_actor_downed(), "downed after load")
	ok(math.abs(f2.remaining_ms() - saved_ms) < 200, "remaining restored")
	ok(db.actor._weapon_hidden, "effects re-applied")
end)

T("disable while downed revives and undoes effects", function()
	local core = boot()
	death()
	H.mcm_values["zm/core/f01_enabled"] = false
	H.fire("on_option_change")
	ok(not core.is_actor_downed(), "not downed after disable")
	ok(not db.actor._weapon_hidden)
	eq(db.actor._crouch, 1.0)
end)

-- ------------------------------------------------------------ companions
local function npc_hit(npc, power, who)
	local shit = { power = power, draftsman = who }
	local flags = { ret_value = true }
	H.fire("npc_on_before_hit", npc, shit, 2, flags)
	return flags.ret_value, shit
end

T("lethal hit on a companion downs it instead of killing", function()
	local core = boot()
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21)
	c.health = 0.15
	local res, shit = npc_hit(c, 0.5)
	eq(res, false, "hit cancelled")
	eq(shit.power, 0)
	ok(core.downed_npcs()[21], "registered downed")
	ok(c.health > 0 and c.health <= 0.15, "low health kept")
end)

T("non-lethal hit and non-companions untouched", function()
	local core = boot()
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21)
	eq((npc_hit(c, 0.2)), true, "non-lethal passes")
	local stranger = make_comp(30)
	stranger.health = 0.1
	eq((npc_hit(stranger, 0.9)), true, "stranger can die")
	ok(not core.downed_npcs()[30])
end)

T("companion option off lets companions die", function()
	boot({ ["zm/f01/companions_downed"] = false })
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21) ; c.health = 0.1
	eq((npc_hit(c, 0.9)), true)
end)

T("downed companion bleeds out and dies; healed one is revived", function()
	local core = boot({ ["zm/f01/companion_bleedout_s"] = 10 })
	H.add_companion_squad(100, { 21, 22 })
	local a, b = make_comp(21), make_comp(22)
	a.health, b.health = 0.1, 0.1
	npc_hit(a, 1) ; npc_hit(b, 1)
	local revived, died = {}, {}
	core.on("npc_revived", function(id) revived[id] = true end, "core")
	core.on("f01_npc_bled_out", function(id) died[id] = true end, "core")
	run_ticks(3000, 500)
	b.health = 0.7 -- medkit eaten (vanilla help-wounded)
	run_ticks(1000, 500)
	ok(revived[22], "healed companion revived")
	ok(not core.downed_npcs()[22])
	run_ticks(8000, 500)
	ok(not a._alive, "bled out companion killed")
	ok(died[21], "f01_npc_bled_out emitted")
	ok(not core.downed_npcs()[21], "removed from registry")
end)

T("hits on a downed companion drain its timer, not its health", function()
	local core, f01 = boot({ ["zm/f01/companion_bleedout_s"] = 60, ["zm/f01/hit_drain_s"] = 100 })
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21) ; c.health = 0.1
	npc_hit(c, 1)
	local before = f01.companion_remaining_ms(21)
	eq((npc_hit(c, 0.3)), false)
	local lost = before - f01.companion_remaining_ms(21)
	ok(lost >= 29900 and lost <= 30100, "0.3 * 100 s, got " .. lost)
end)

T("companion timers survive save/load", function()
	local core, f01 = boot({ ["zm/f01/companion_bleedout_s"] = 60 })
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21) ; c.health = 0.1
	npc_hit(c, 1)
	run_ticks(10000, 500)
	local m = {} ; H.fire("save_state", m)
	local ms = m.zone_milsim.f01.comp[21]
	ok(ms and ms < 51000 and ms > 49000, "saved " .. tostring(ms))
end)

T("azazel/ironman/soulslike modes let the player die", function()
	set_global("alife_storage_manager", { get_state = function() return { enable_azazel_mode = true } end })
	local core = boot()
	eq(death(), true, "death allowed in azazel")
	ok(not core.is_actor_downed())
	ok(H.log_has("azazel mode active"))
end)

T("downed companion is kept from vanilla 90 s autoheal", function()
	local vars = {}
	set_global("save_var", function(o, k, v) vars[o:id() .. k] = v end)
	local core = boot()
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21) ; c.health = 0.1
	npc_hit(c, 1)
	run_ticks(1000, 500)
	eq(vars["21begin_wounded"], H.clock, "begin_wounded refreshed")
end)

-- ------------------------------------------------------------ integration F01 + F03 + F10
T("integration: down -> medic revives -> injured, not instantly cured", function()
	set_global("game_object", { friend = 0, neutral = 1, enemy = 2 })
	local released = {}
	set_global("alife_release_id", function(id) released[#released + 1] = id end)
	local speeds = {}
	set_global("speed", { add_speed = function(k, v) speeds[k] = v end, remove_speed = function(k) speeds[k] = nil end })
	local vanilla = { evaluator_wounded_exist = { find_valid_target = function() return "orig" end },
		help_wounded = function() end }
	set_global("xr_help_wounded", vanilla)
	env()
	H.set_mcm({ ["zm/f03/revive_s"] = 3 })
	local core = H.load_script("zm_core") ; core.on_game_start()
	for _, m in ipairs({ "zm_f01_downed", "zm_f03_medics", "zm_f10_injuries" }) do H.load_script(m).on_game_start() end
	db.actor = make_actor()
	function db.actor:level_vertex_id() return 7 end
	function db.actor:active_slot() return 2 end
	H.fire("actor_on_first_update")
	H.add_companion_squad(100, { 21 })
	local medic = make_comp(21)
	medic._pos = { x = 1, y = 0, z = 0 }
	function medic:position() return self._pos end
	function medic:relation() return 0 end
	function medic:best_enemy() return nil end
	function medic:object(sec) if sec == "medkit" then return { id = function() return 777 end } end end
	medic.object = medic.object

	eq(death(), false)
	ok(core.is_actor_downed(), "downed")
	eq(vanilla.evaluator_wounded_exist.find_valid_target({ object = medic, a = {} }), true, "medic claims")
	run_ticks(3500, 250)
	ok(not core.is_actor_downed(), "revived by medic")
	ok(not db.actor._weapon_hidden, "weapon back")
	ok(zm_f10_injuries.is_injured(0), "injured after revive")
	run_ticks(10000, 250)
	ok(zm_f10_injuries.is_injured(0), "reviving medic does not cure within the grace period")
	ok(speeds.zm_f10_run, "limp applied")
	ok(not H.log_has("error"), "no errors: " .. table.concat(H.log_lines, " | "))
end)

T("BHS limb HP preserved when downed (head/torso clamped >= 1), reset allowed on bleed-out", function()
	local saved = {}
	set_global("utils_obj", { save_var = function(_, k, v) saved[k] = v end })
	local bhs = {
		maxhp = { head = 11, torso = 11, leftarm = 5, rightarm = 5, leftleg = 5, rightleg = 5 },
		health = { head = 0, torso = 2, leftarm = 3, rightarm = 5, leftleg = 0, rightleg = 4 },
		timedhp = { head = 0, torso = 1, leftarm = 0, rightarm = 0, leftleg = 0, rightleg = 1 },
		hud_calls = 0,
	}
	function bhs.HUDUpdate() bhs.hud_calls = bhs.hud_calls + 1 end
	set_global("zzz_player_injuries", bhs)

	local core = boot({ ["zm/f01/bleedout_s"] = 10 })
	-- Snapshot taken on tick / before_hit while alive
	H.fire("actor_on_before_hit")
	-- Simulate going down + BHS's own actor_on_before_death resetting all limbs to maxhp
	eq(death(), false)
	ok(core.is_actor_downed(), "downed")
	for l, m in pairs(bhs.maxhp) do bhs.health[l] = m ; bhs.timedhp[l] = 0 end

	run_ticks(200, 100)
	eq(bhs.health.head, 1, "head clamped to 1 to avoid BHS 0-HP kill loop")
	eq(bhs.health.torso, 2, "torso preserved")
	eq(bhs.health.leftarm, 3, "leftarm preserved")
	eq(bhs.health.leftleg, 0, "broken leg stays 0")
	eq(bhs.timedhp.torso, 1, "timedhp preserved")
	eq(saved["health.leftleg"], 0, "persisted to pstor")
	ok(bhs.hud_calls >= 1, "HUD updated")

	-- Bleed out: real death lets BHS reset limbs without restoring
	run_ticks(11000, 500)
	ok(not core.is_actor_downed(), "bled out")
	for l, m in pairs(bhs.maxhp) do bhs.health[l] = m end
	run_ticks(200, 100)
	eq(bhs.health.leftleg, 5, "real death reset stays intact")
end)

T("force_prone blocks player kCROUCH while downed and clears toggle crouch on revive", function()
	local crouched, accel = false, false
	local core = boot()
	set_global("key_bindings", H.enum({ kCROUCH = 10, kACCEL = 11, kJUMP = 12 }))
	set_global("bind_to_dik", function(b) return b + 100 end)
	set_global("IsMoveState", function(s) return (s == "mcCrouch" and crouched) or (s == "mcAccel" and accel) end)
	set_global("get_console_cmd", function(_, name) return name == "g_crouch_toggle" end)
	level.press_action = function(dik)
		if dik == 110 then crouched = not crouched end
		if dik == 111 then accel = true end
	end
	level.release_action = function(dik)
		if dik == 111 then accel = false end
	end

	eq(death(), false)
	ok(crouched and accel, "forced into low crouch")
	local flags = { ret_value = true }
	H.fire("on_before_key_press", 110, 10, nil, flags)
	eq(flags.ret_value, false, "player crouch press blocked while downed")

	core.set_actor_downed(false)
	ok(not crouched and not accel, "toggle crouch cleanly released on revive")
end)

T("F02 lethal wound bypasses downed state", function()
	local core = boot()
	core.emit("f02_wound", 0, { lethal = true, zone = "brain", limb = "head" })
	eq(death(), true, "lethal wound lets death through")
	ok(not core.is_actor_downed(), "player not downed")
end)

T("a companion the ballistics mod would kill goes down instead", function()
	local core = boot()
	H.add_companion_squad(100, { 21 })
	local c = make_comp(21) ; c.health = 1
	function c:set_health_ex(v) self.health = v end
	-- GAMMA's grok_bo: runs after F01's check and takes the health off itself
	RegisterScriptCallback("npc_on_before_hit", function(npc, shit) npc:set_health_ex(0) ; shit.power = 0.0001 end)
	H.fire("actor_on_first_update")
	npc_hit(c, 0.3)
	ok(core.downed_npcs()[21], "registered downed") ; ok(c.health > 0, "alive")
	npc_hit(c, 0.3) ; ok(c.health > 0, "a second hit only costs time")
end)
