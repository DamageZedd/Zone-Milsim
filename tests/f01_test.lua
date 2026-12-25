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
	function a:active_slot() return 2 end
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

-- ------------------------------------------------------------ companions: fall back to a camp
local fx
local GV = { cordon = 1, bar = 2, garbage = 3 }                      -- game vertex = level here

local function camp_env(mcm, before)
	fx = { news = {}, vars = {}, moves = {}, offline = {}, enemies = {}, story = {}, radio = false, follow = {} }
	set_global("game_graph", function() return {
		valid_vertex_id = function(_, v) return v ~= nil and v < 100 end,
		vertex = function(_, v) return { level_id = function() return v end, game_point = function() return { x = v * 100, y = 0, z = 0 } end } end,
	} end)
	local function smart(name, gv, x) return { id = 900 + x, position = { x = x, y = 0, z = 0 }, m_game_vertex_id = gv, m_level_vertex_id = 5 } end
	fx.smarts = { esc_smart_terrain_2_12 = smart("a", GV.cordon, 300), esc_smart_terrain_3_16 = smart("b", GV.cordon, 100),
		bar_visitors = smart("c", GV.bar, 5) }
	set_global("SIMBOARD", { smarts_by_names = fx.smarts })
	set_global("game_relations", { is_factions_enemies = function(a, b) return fx.enemies[a .. b] == true end })
	set_global("get_object_story_id", function(id) return fx.story[id] end)
	set_global("get_object_squad", function(o) for _, s in pairs(H.companion_squads) do for m in s:squad_members() do if m.id == o:id() then return s end end end end)
	set_global("alife", function() return { object = function(_, id) return H.companion_squads[id] or H.objects[id] end,
		disable_info = function(_, id, i) H.objects[id]._info[i] = nil end } end)
	set_global("se_save_var", function(id, _, k, v) fx.vars[id .. k] = v end)
	set_global("se_load_var", function(id, _, k) return fx.vars[id .. k] end)
	set_global("save_var", function() end)
	set_global("TeleportSquad", function(s, pos, lv, gv)
		fx.moves[#fx.moves + 1] = s.id
		if fx.stuck then return end
		for m in s:squad_members() do local o = H.objects[m.id] ; o._pos = { x = pos.x, y = 0, z = 0 } ; o.m_game_vertex_id = gv end
	end)
	set_global("axr_companions", { companion_squads = H.companion_squads,
		set_companion_to_wait_state = function(o) o._info.npcx_beh_wait = true end,
		set_companion_to_follow_state = function(o) fx.follow[o:id()] = true ; o._info.npcx_beh_wait = nil end })
	if before then before() end
	local core, f01, lvl = boot(mcm)
	local see = lvl.object_by_id
	lvl.object_by_id = function(id) if fx.offline[id] then return nil end return see(id) end
	fx.actor_pos = { x = 0, y = 0, z = 0 }
	db.actor.position = function() return fx.actor_pos end
	db.actor.object = function(_, sec) return sec == "zm_f07_radio" and fx.radio or nil end
	db.actor.give_game_news = function(_, name, s) fx.news[#fx.news + 1] = s end
	fx.ev = {}
	for _, e in ipairs({ "npc_retreated", "npc_rejoined", "npc_revived", "npc_bled_out", "npc_died" }) do
		core.on(e, function(id, x) fx.ev[#fx.ev + 1] = e .. ":" .. id .. (type(x) == "string" and ":" .. x or "") end, "core")
	end
	return core, f01
end
local function mate(id, o)
	o = o or {}
	local n = make_comp(id)
	n._pos, n._info.npcx_is_companion, n.m_game_vertex_id = { x = 0, y = 0, z = 0 }, o.stranger == nil or nil, GV.cordon
	n.position = function(self) return self._pos end
	function n:game_vertex_id() return self.m_game_vertex_id end
	function n:character_community() return o.comm or "stalker" end
	function n:character_name() return "Mate" .. id end
	function n:section() return o.sec or "sim_default_stalker" end
	function n:name() return "npc" .. id end
	function n:give_info_portion(i) self._info[i] = true end
	function n:change_health(v) self.health = self.health + v end
	if not o.stranger then H.add_companion_squad(1000 + id, { id }) end
	return n
end
local function has(e) for _, x in ipairs(fx.ev) do if x == e then return true end end return false end
local function said(what) local n = 0 for _, s in ipairs(fx.news) do if s:find("f01_" .. what .. "_%d") then n = n + 1 end end return n end
local QUICK = { ["zm/f01/companion_bleedout_s"] = 20 }
local function with(t) local r = {} for k, v in pairs(QUICK) do r[k] = v end for k, v in pairs(t or {}) do r[k] = v end return r end

-- GAMMA's storyline script, registering before or after F01.
local function protection(sec)
	local env_ = { ads_npcs = { [sec] = 1 } }
	env_.npc_on_before_hit = function(npc, shit)
		if env_.ads_npcs[npc:section()] == 1 then shit.power = shit.draftsman and shit.draftsman:id() == 0 and shit.power * 0.01 or 0 end
	end
	set_global("grok_additional_storyline_npc_invincible", env_)
	return function() RegisterScriptCallback("npc_on_before_hit", env_.npc_on_before_hit) end
end

for _, first in ipairs({ true, false }) do
	T("story companion goes down in spite of the protection, others keep it (it registers " .. (first and "first)" or "last)"), function()
		local reg = protection("hero")
		local core = camp_env({}, first and reg or nil)
		if not first then reg() end
		eq(#H.callbacks.npc_on_before_hit >= 3, true)
		local c, s, foe = mate(21, { sec = "hero" }), mate(30, { sec = "hero", stranger = true }), make_comp(50)
		c.health = 0.2 ; s.health = 0.2
		local _, shit = npc_hit(s, 0.9, foe) ; eq(shit.power, 0, "story stranger stays protected")
		npc_hit(c, 0.9, foe) ; ok(core.downed_npcs()[21], "down") ; ok(not core.downed_npcs()[30])
		local p = mate(22, { sec = "hero" }) ; _, shit = npc_hit(p, 0.5, db.actor) ; ok(shit.power < 0.01, "the player's hits stay reduced")
	end)
end

T("time runs out: who falls back and who dies, per option", function()
	for opt, want in pairs({ story = { true, false }, all = { true, true }, none = { false, false } }) do
		H.reset()
		local core = camp_env(with({ ["zm/f01/companion_timeout"] = opt }))
		fx.story[21] = "hip"
		local s, o = mate(21), mate(22) ; s.health, o.health = 0.1, 0.1
		npc_hit(s, 1) ; npc_hit(o, 1)
		run_ticks(19000, 500) ; eq(#fx.ev, 0, opt .. " too early") ; run_ticks(2000, 500)
		for i, n in ipairs({ s, o }) do
			local id = 20 + i
			eq(n._alive, want[i], opt .. " alive " .. id)
			eq(has("npc_retreated:" .. id .. ":esc_smart_terrain_3_16"), want[i], opt .. " retreat " .. id)
			eq(has("npc_bled_out:" .. id), not want[i]) ; ok(not has("npc_revived:" .. id), "not a revive")
			ok(not core.downed_npcs()[id], "off the list")
			if want[i] then ok(n.health > 0.35, "patched up") end
		end
		restore_globals()
	end
end)

T("default option is story, and the list texts exist", function()
	local _, f01 = camp_env()
	local row
	for _, r in ipairs(f01.zm_feature.mcm_options()) do if r.id == "companion_timeout" then row = r end end
	eq(row.def, "story") ; eq(row.val, 0) ; eq(#row.content, 3)
	local fh = io.open(H.TEXT_DIR .. "ui_st_zm_f01.xml") ; local xml = fh:read("*a") ; fh:close()
	local function need(id) ok(xml:find('id="' .. id .. '"', 1, true), id) end
	for _, c in ipairs(row.content) do need("zm_f01_companion_timeout_lst_" .. c[2]) end
	for _, c in ipairs(zm_f01_camp.CAMPS) do need("ui_st_zm_f01_camp_" .. c.smart) end
	for k, n in pairs({ down = 4, half = 3, late = 3, last = 3, retreat = 3, stay = 2, rejoin = 3 }) do
		for i = 1, n do need("ui_st_zm_f01_" .. k .. "_" .. i) end
	end
end)

T("the game's own healing does not get a downed companion up, a medkit does", function()
	local core = camp_env({ ["zm/f01/companion_bleedout_s"] = 100 })
	local c = mate(21) ; c.health = 0.1 ; npc_hit(c, 1)
	for _ = 1, 6 do run_ticks(5000, 500) ; c.health = c.health + math.min(c.health + 0.1, 1)       -- axr_companions, delta setter
		run_ticks(50, 50) ; ok(c.health < 0.101, "taken back at once") end
	run_ticks(500, 500)
	ok(core.downed_npcs()[21], "still down")
	zm_f02_triage.apply_treatment(21, "torso", "medkit", "medkit") ; run_ticks(500, 500)
	ok(has("npc_revived:21")) ; ok(c.health > 0.35)
end)

T("a medkit lifts them above the point where the game keeps them lying", function()
	camp_env()
	local c = mate(21) ; c.health = 0.1 ; npc_hit(c, 1)
	db.storage[21] = { wounded = { hp_state = { { dist = 10 }, { dist = 45 } } } }
	zm_f02_triage.apply_treatment(21, "torso", "medkit", "medkit") ; run_ticks(500, 500)
	db.storage[21] = nil
	ok(c.health > 0.45) ; ok(has("npc_revived:21"))
end)

T("nearest camp that is not hostile, the same level first", function()
	camp_env()
	local C, c = zm_f01_camp, mate(21)
	eq(C.find_camp(c).smart, "esc_smart_terrain_3_16")
	fx.enemies.stalkerarmy = true ; eq(C.find_camp(c).smart, "esc_smart_terrain_2_12", "hostile one skipped")
	fx.smarts.esc_smart_terrain_2_12 = nil ; eq(C.find_camp(c).smart, "bar_visitors", "next level; missing smart is no crash")
	fx.enemies.stalkerdolg = true ; eq(C.find_camp(c), nil, "none left")
	fx.enemies = {} ; fx.smarts.bar_visitors.owning_faction = "monolith" ; fx.enemies.stalkermonolith = true
	fx.smarts.esc_smart_terrain_3_16.m_game_vertex_id = nil ; eq(C.find_camp(c), nil, "taken camp, bad vertex")
	set_global("SIMBOARD", nil) ; eq(C.find_camp(c), nil)
end)

T("no camp takes them: they get up where they are", function()
	local core = camp_env(with()) ; fx.smarts.esc_smart_terrain_2_12, fx.smarts.esc_smart_terrain_3_16, fx.smarts.bar_visitors = nil, nil, nil
	fx.story[21] = "hip" ; local c = mate(21) ; c.health = 0.1 ; npc_hit(c, 1)
	run_ticks(21000, 500)
	ok(c._alive) ; ok(has("npc_revived:21")) ; ok(not zm_f01_camp.is_away(21)) ; eq(said("stay"), 1) ; ok(not core.downed_npcs()[21])
end)

local function send_away(mcm)
	local core, f01 = camp_env(with(mcm))
	fx.story[21] = "hip" ; local c = mate(21) ; c.health = 0.1 ; npc_hit(c, 1)
	return core, c, f01
end

T("waits at the camp, rejoins within 15 m and not before arriving", function()
	local _, c = send_away()
	fx.stuck = true ; run_ticks(23000, 500)
	ok(#fx.moves >= 1, "sent") ; ok(not has("npc_rejoined:21"), "the player beside them does not count yet")
	eq(fx.vars["21companion_cannot_teleport"], true) ; ok(c._info.npcx_beh_wait)
	fx.stuck = false ; run_ticks(6000, 500) ; eq(c._pos.x, 100, "at the camp")
	c._info.npcx_beh_wait = nil ; run_ticks(1000, 500) ; ok(c._info.npcx_beh_wait, "ordered to follow from afar: stays")
	fx.actor_pos = { x = 80, y = 0, z = 0 } ; run_ticks(2000, 500) ; ok(not has("npc_rejoined:21"), "20 m")
	fx.actor_pos = { x = 86, y = 0, z = 0 } ; run_ticks(2000, 500) ; ok(has("npc_rejoined:21"), "14 m")
	ok(fx.follow[21]) ; eq(fx.vars["21companion_cannot_teleport"], nil) ; eq(said("rejoin"), 1)
	ok(not zm_f01_camp.is_away(21))
end)

T("a move that never works does not strand them", function()
	local _, c = send_away() ; fx.stuck = true
	run_ticks(55000, 500)
	eq(#fx.moves, 5) ; ok(has("npc_rejoined:21")) ; ok(not c._info.npcx_beh_wait)
end)

T("the whole squad goes; a mark set before by a task stays", function()
	local core = camp_env(with()) ; fx.story[21] = "hip"
	local a, b = mate(21), mate(22) ; H.companion_squads[1022] = nil ; H.add_companion_squad(1021, { 21, 22 })
	axr_companions.companion_squads = H.companion_squads
	fx.vars["22companion_cannot_teleport"] = true
	local third = mate(23) ; H.companion_squads[1023] = nil ; H.add_companion_squad(1021, { 21, 22, 23 })
	core.set_limb(23, "torso", "bleed", 3)
	a.health, b.health = 0.1, 0.1 ; npc_hit(a, 1) ; run_ticks(5000, 500) ; npc_hit(b, 1) ; run_ticks(18000, 500)
	ok(has("npc_retreated:21:esc_smart_terrain_3_16")) ; ok(has("npc_retreated:22:esc_smart_terrain_3_16"))
	ok(third._alive) ; eq(core.get_limbs(23), nil, "wounds cleared") ; ok(b._alive) ; ok(b.health > 0.35) ; run_ticks(2000, 500) ; eq(#fx.moves, 1, "one move for the squad")
	fx.actor_pos = { x = 100, y = 0, z = 0 } ; run_ticks(2000, 500)
	ok(has("npc_rejoined:22")) ; eq(fx.vars["22companion_cannot_teleport"], true) ; eq(fx.vars["21companion_cannot_teleport"], nil)
end)

T("fast travel leaves those at camp behind, also when it fails", function()
	local seen
	set_global("game_fast_travel", { bring_companions_to_actor = function() seen = {} for id in pairs(axr_companions.companion_squads) do seen[id] = true end error("x") end })
	send_away() ; mate(22) ; run_ticks(22000, 500)
	game_fast_travel.bring_companions_to_actor()
	ok(not seen[1021]) ; ok(seen[1022]) ; ok(axr_companions.companion_squads[1021], "back on the list")
end)

T("save and load: lying down with time left, and waiting at camp", function()
	send_away({ ["zm/f01/companion_bleedout_s"] = 60 })
	run_ticks(40000, 500)
	local m = {} ; H.fire("save_state", m)
	local ms = m.zone_milsim.f01.comp[21] ; ok(ms > 19000 and ms < 21000)
	local function reload(state) H.fire("actor_on_net_destroy") ; H.fire("load_state", state) ; fx.news, fx.ev = {}, {} ; H.fire("actor_on_first_update") end
	reload(m) ; run_ticks(3000, 500) ; eq(#fx.news, 0, "half time is not announced again")
	run_ticks(20000, 500) ; ok(has("npc_retreated:21:esc_smart_terrain_3_16"))
	m = {} ; H.fire("save_state", m) ; reload(m)
	ok(zm_f01_camp.is_away(21)) ; fx.offline[21] = true ; H.companion_squads[1021] = false
	run_ticks(3000, 500) ; ok(zm_f01_camp.is_away(21), "offline, squad not known yet")
	fx.offline[21] = nil ; fx.actor_pos = { x = 100, y = 0, z = 0 } ; run_ticks(4000, 500) ; ok(has("npc_rejoined:21"))
	H.companion_squads[1021] = nil
end)

T("time stands still while the player drags or treats them", function()
	local _, c, f01 = send_away()
	local held, job = 21, nil
	set_global("zm_f04_drag", { target_id = function() return held end })
	set_global("zm_f02_triage", { action = function() return job end })
	run_ticks(1000, 500) ; local ms = f01.companion_remaining_ms(21) ; run_ticks(30000, 500) ; eq(f01.companion_remaining_ms(21), ms, "dragged")
	npc_hit(c, 1) ; run_ticks(1000, 500) ; ok(not has("npc_retreated:21:esc_smart_terrain_3_16"), "a hit does not end it either")
	held, job = nil, { id = 21 } ; run_ticks(5000, 500) ; eq(#fx.ev, 0, "treated")
	job = nil ; run_ticks(1000, 500) ; eq(#fx.ev, 1)
end)

T("times are told once each; far away only by radio", function()
	send_away({ ["zm/f01/companion_bleedout_s"] = 120 })
	eq(said("down"), 1) ; run_ticks(55000, 500) ; eq(said("half"), 0) ; run_ticks(7000, 500) ; eq(said("half"), 1)
	run_ticks(40000, 500) ; eq(said("late"), 0) ; run_ticks(5000, 500) ; eq(said("late"), 1)
	run_ticks(9000, 500) ; eq(said("last"), 1) ; run_ticks(6000, 500)
	eq(said("down") + said("half") + said("late") + said("last"), 4) ; eq(said("retreat"), 1)
	eq(zm_f01_camp.time_text(120000), "ui_st_zm_f01_time_mins")
	local c = H.objects[21] ; local n = #fx.news
	c._pos = { x = 500, y = 0, z = 0 } ; eq(zm_f01_camp.say(c, "half", "x"), false) ; eq(#fx.news, n)
	fx.radio = {} ; eq(zm_f01_camp.say(c, "half", "x"), true) ; ok(fx.news[n + 1]:find("^ui_st_zm_f07_radio"), "prefix")
end)

T("a hit that skips several times is told once, the latest", function()
	local _, c = send_away({ ["zm/f01/companion_bleedout_s"] = 120, ["zm/f01/hit_drain_s"] = 107 })
	npc_hit(c, 1) ; run_ticks(1000, 500) ; eq(said("half"), 0) ; eq(said("late"), 1)
end)

T("nobody fights somebody who is down", function()
	local _, c = send_away() ; local foe, other = make_comp(50), make_comp(51)
	local function eval(a, b) local f = { override = false, result = true } ; H.fire("on_enemy_eval", a, b, f) ; return f.override and f.result == false end
	ok(eval(foe, c)) ; ok(eval(c, foe)) ; ok(not eval(foe, other))
	c.health = 1 ; run_ticks(500, 500) ; ok(not eval(foe, c), "up again")
end)

T("a deadly wound (F02) puts a story companion down and kills an ordinary one", function()
	local core = camp_env() ; fx.story[21] = "hip" ; mate(21) ; mate(22)
	local a, b = { lethal = true }, { lethal = true }
	core.emit("f02_wound", 21, a) ; core.emit("f02_wound", 22, b)
	eq(a.lethal, false) ; ok(core.downed_npcs()[21]) ; eq(b.lethal, true) ; ok(not core.downed_npcs()[22])
end)

T("a companion put down by bleeding gets the same timer", function()
	local core, f01 = camp_env() ; mate(21).health = 0.05
	core.mark_npc_downed(21, true, { cause = "bleeding" })
	eq(f01.companion_remaining_ms(21), 120000)
end)

T("companion_dbno active: its companions are left to it, logged once", function()
	set_global("companion_dbno", {})
	local core, f01 = camp_env() ; fx.story[21] = "hip"
	local s, o = mate(21), mate(22) ; s.health, o.health = 0.1, 0.1
	eq((npc_hit(s, 1)), true, "not ours") ; npc_hit(s, 1) ; ok(not core.downed_npcs()[21])
	npc_hit(o, 1) ; ok(core.downed_npcs()[22], "ordinary ones stay ours")
	local n = 0 for _, l in ipairs(H.log_lines) do if l:find("companion_dbno is active") then n = n + 1 end end
	eq(n, 1)
end)

T("somebody who fell beside the camp is moved into it first", function()
	local _, c = send_away() ; c._pos = { x = 70, y = 0, z = 0 } ; fx.actor_pos = { x = 70, y = 0, z = 0 }
	run_ticks(20500, 500) ; ok(has("npc_retreated:21:esc_smart_terrain_3_16")) ; eq(#fx.moves, 0, "not in the same moment")
	run_ticks(3000, 500) ; eq(#fx.moves, 1) ; eq(c._pos.x, 100)
end)

T("turning F01 off lets those at camp follow again", function()
	local _, c = send_away() ; run_ticks(23000, 500) ; ok(zm_f01_camp.is_away(21))
	H.mcm_values["zm/core/f01_enabled"] = false ; H.fire("on_option_change")
	ok(not zm_f01_camp.is_away(21)) ; ok(fx.follow[21]) ; ok(not c._info.npcx_beh_wait) ; eq(fx.vars["21companion_cannot_teleport"], nil)
end)
