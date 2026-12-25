-- Run: lua tests/run_tests.lua   (from repo root, Lua 5.1)
local H = dofile((arg[0]:match("^(.*)[/\\]") or ".") .. "/harness.lua")
local test, eq, ok = H.test, H.eq, H.ok

local IDS = { "f01","f02","f03","f04","f05","f06","f07","f08","f09","f10","f11","f12","f13", "f14", "f15", "f16", "f17", "f18", "f19", "f20", "f21", "f22", "f23", "f24", "f25", "f26", "f27", "f28", "f29", "f30", "f31", "f32" }

local function boot(mcm_values)
	H.set_mcm(mcm_values)
	local core = H.load_script("zm_core")
	core.on_game_start()
	return core
end

local function first_update(core)
	db.actor = H.make_npc(0)
	H.fire("actor_on_first_update")
end

-- ------------------------------------------------------------ Task 1
test("registry lists 32 features in order", function()
	local core = boot()
	local f = core.features()
	eq(#f, #IDS, "count")
	for i, id in ipairs(IDS) do eq(f[i].id, id, "order " .. i) end
	ok(f[1].module == "zm_f01_downed", "module name")
end)

test("enabled defaults true without MCM", function()
	local core = boot(nil)
	core.refresh_settings()
	for _, id in ipairs(IDS) do ok(core.enabled(id), id) end
end)

test("MCM false disables a feature; no ui_mcm.get before refresh", function()
	local core = boot({ ["zm/core/f03_enabled"] = false })
	ok(core.enabled("f03"), "defaults before refresh")
	eq(H.mcm_get_calls, 0, "no MCM reads at load")
	core.refresh_settings()
	ok(not core.enabled("f03"), "f03 off")
	ok(core.enabled("f04"), "f04 still on (nil -> default)")
end)

test("cfg falls back to feature defaults and reads MCM", function()
	local core = boot({})
	local f = core.get_feature("f01")
	f.defaults.bleedout_s = 60
	core.refresh_settings()
	eq(core.cfg("f01", "bleedout_s"), 60, "default")
	H.mcm_values["zm/f01/bleedout_s"] = 90
	core.refresh_settings()
	eq(core.cfg("f01", "bleedout_s"), 90, "mcm")
	eq(core.cfg("f01", "nope"), nil, "unknown key")
end)

test("emit skips listeners owned by disabled features", function()
	local core = boot({ ["zm/core/f02_enabled"] = false })
	core.refresh_settings()
	local hits = {}
	core.on("x", function(a) hits.f01 = a end, "f01")
	core.on("x", function(a) hits.f02 = a end, "f02")
	core.emit("x", 7)
	eq(hits.f01, 7) ; eq(hits.f02, nil)
end)

test("emit isolates an erroring listener and logs owner", function()
	local core = boot()
	local second = false
	core.on("y", function() error("boom") end, "f05")
	core.on("y", function() second = true end, "f06")
	core.emit("y")
	ok(second, "second listener ran")
	ok(H.log_has("%[ZM%]%[f05%]") and H.log_has("boom"), "error logged with owner")
end)

test("off removes a listener", function()
	local core = boot()
	local n = 0
	local fn = function() n = n + 1 end
	core.on("z", fn, "f01") ; core.emit("z") ; core.off("z", fn) ; core.emit("z")
	eq(n, 1)
end)

test("tick respects interval and feature gate", function()
	local core = boot({})
	core.refresh_settings()
	local n = 0
	core.tick("f07", 100, function() n = n + 1 end)
	H.fire("actor_on_update") ; eq(n, 1, "first run immediate")
	H.clock = 50 ; H.fire("actor_on_update") ; eq(n, 1, "interval")
	H.clock = 100 ; H.fire("actor_on_update") ; eq(n, 2, "after interval")
	H.mcm_values["zm/core/f07_enabled"] = false ; core.refresh_settings()
	H.clock = 300 ; H.fire("actor_on_update") ; eq(n, 2, "gated")
end)

test("erroring tick is removed after logging", function()
	local core = boot()
	local n = 0
	core.tick("f08", 0, function() n = n + 1 ; error("tickfail") end)
	H.fire("actor_on_update") ; H.clock = 10 ; H.fire("actor_on_update")
	eq(n, 1) ; ok(H.log_has("tickfail"))
end)

test("toggle calls on_disable/on_enable once and emits feature_toggled", function()
	local core = boot({})
	first_update(core)
	local f = core.get_feature("f09")
	local en, dis, ev = 0, 0, nil
	f.on_enable = function() en = en + 1 end
	f.on_disable = function() dis = dis + 1 end
	core.on("feature_toggled", function(id, state) ev = id .. tostring(state) end, "core")
	H.mcm_values["zm/core/f09_enabled"] = false
	H.fire("on_option_change") ; H.fire("on_option_change")
	eq(dis, 1, "disable once") ; eq(ev, "f09false")
	H.mcm_values["zm/core/f09_enabled"] = true
	H.fire("on_option_change")
	eq(en, 1, "enable once")
end)

test("first update enables all features once", function()
	local core = boot()
	local n = 0
	for _, id in ipairs(IDS) do
		local f = core.get_feature(id)
		local orig = f.on_enable
		f.on_enable = function() n = n + 1 ; if orig then orig() end end
	end
	first_update(core)
	eq(n, #IDS)
end)

-- ------------------------------------------------------------ Task 2
test("actor downed emits downed/revived/bled_out", function()
	local core = boot()
	local log = {}
	for _, e in ipairs({ "actor_downed", "actor_revived", "actor_bled_out" }) do
		core.on(e, function() table.insert(log, e) end, "core")
	end
	core.set_actor_downed(true, { cause = "bullet" })
	core.set_actor_downed(true) -- no duplicate
	ok(core.is_actor_downed())
	eq(core.actor_downed_info().cause, "bullet")
	core.set_actor_downed(false)
	core.set_actor_downed(true) ; core.set_actor_downed(false, nil, true)
	eq(table.concat(log, ","), "actor_downed,actor_revived,actor_downed,actor_bled_out")
	ok(not core.is_actor_downed())
end)

test("npc registry marks, falls back to vanilla wounded, emits", function()
	local core = boot()
	local ev = {}
	core.on("npc_downed", function(id) table.insert(ev, "d" .. id) end, "core")
	core.on("npc_revived", function(id) table.insert(ev, "r" .. id) end, "core")
	H.make_npc(5) ; H.make_npc(6, { wounded = true })
	core.mark_npc_downed(5, true, { by = 1 })
	ok(core.is_npc_downed(5)) ; ok(core.is_npc_downed(H.objects[5]))
	ok(core.is_npc_downed(6), "vanilla wounded")
	ok(core.downed_npcs()[5], "listed")
	core.mark_npc_downed(5, false)
	ok(not core.is_npc_downed(5))
	eq(table.concat(ev, ","), "d5,r5")
end)

test("limb_from_bone maps names, numbers and unknowns", function()
	local core = boot()
	local npc = H.make_npc(9, { bones = { [1] = "bip01_head", [2] = "bip01_l_calf",
		[3] = "bip01_r_forearm", [4] = "bip01_spine1", [5] = "weird_bone",
		[6] = "bip01_l_upperarm", [7] = "bip01_r_foot" } })
	eq(core.limb_from_bone(npc, 1), "head")
	eq(core.limb_from_bone(npc, 2), "leftleg")
	eq(core.limb_from_bone(npc, 3), "rightarm")
	eq(core.limb_from_bone(npc, 4), "torso")
	eq(core.limb_from_bone(npc, 5), "torso")
	eq(core.limb_from_bone(npc, 6), "leftarm")
	eq(core.limb_from_bone(npc, 7), "rightleg")
	eq(core.limb_from_bone(nil, 19), "head", "numeric fallback")
	eq(core.limb_from_bone(nil, 7), "rightleg", "numeric fallback")
end)

test("limb store records, sets, clears, emits", function()
	local core = boot()
	local got
	core.on("limb_damaged", function(id, limb, amt) got = id .. limb .. amt end, "core")
	core.add_limb_damage(3, "leftleg", 0.5, 2)
	core.add_limb_damage(3, "leftleg", 0.25)
	local l = core.get_limbs(3)
	eq(l.leftleg.dmg, 0.75) ; eq(l.head.dmg, 0) ; eq(l.torso.fracture, false)
	eq(got, "3leftleg0.25")
	core.set_limb(3, "leftleg", "splinted", true)
	ok(core.get_limbs(3).leftleg.splinted)
	core.add_limb_damage(3, "tail", 1) -- invalid limb ignored
	core.clear_limbs(3)
	eq(core.get_limbs(3), nil)
end)

test("limb store caps NPC entries at 64, never evicts actor", function()
	local core = boot()
	core.add_limb_damage(0, "head", 1)
	for id = 1, 70 do H.clock = id ; core.add_limb_damage(id, "torso", 1) end
	ok(core.get_limbs(0), "actor kept")
	eq(core.get_limbs(1), nil, "oldest evicted")
	ok(core.get_limbs(70), "newest kept")
	local n = 0
	for id = 1, 70 do if core.get_limbs(id) then n = n + 1 end end
	eq(n, 64)
end)

test("companions from squads, memoized, is_companion by info or id", function()
	local core = boot()
	H.add_companion_squad(100, { 11, 12 })
	local c = core.get_companions()
	eq(#c, 2)
	H.add_companion_squad(101, { 13 })
	eq(#core.get_companions(), 2, "memo")
	H.clock = 1001
	eq(#core.get_companions(), 3, "refreshed")
	ok(core.is_companion(12))
	ok(core.is_companion(H.make_npc(50, { info = { npcx_is_companion = true } })))
	ok(not core.is_companion(77))
end)

test("npc hit on companion records limb damage when a casualty feature is on", function()
	local core = boot()
	H.add_companion_squad(100, { 21 })
	local npc = H.make_npc(21, { bones = { [4] = "bip01_r_thigh" } })
	H.fire("npc_on_hit_callback", npc, 30, nil, nil, 4)
	eq(core.get_limbs(21).rightleg.dmg, 0.3)
	H.fire("npc_on_hit_callback", H.make_npc(22), 30, nil, nil, 4)
	eq(core.get_limbs(22), nil, "non-companion ignored")
end)

test("save/load roundtrip incl. feature tables", function()
	local core = boot()
	core.set_actor_downed(true, { cause = "x" })
	core.mark_npc_downed(31, true)
	core.add_limb_damage(31, "head", 0.4)
	core.get_feature("f05").save = function(t) t.zero = { ak = 200 } end
	local m = {}
	H.fire("save_state", m)
	eq(m.zone_milsim.v, 1)
	eq(m.zone_milsim.f05.zero.ak, 200)
	-- fresh boot, load
	H.reset()
	local core2 = boot()
	local loaded
	core2.get_feature("f05").load = function(t) loaded = t.zero.ak end
	H.fire("load_state", m)
	eq(loaded, 200)
	ok(core2.is_actor_downed()) ; eq(core2.actor_downed_info().cause, "x")
	ok(core2.is_npc_downed(31)) ; eq(core2.get_limbs(31).head.dmg, 0.4)
end)

test("load with nil blob and future version gives empty state", function()
	local core = boot()
	local got = {}
	core.get_feature("f01").load = function(t) got[#got + 1] = t end
	H.fire("load_state", {})
	ok(not core.is_actor_downed())
	eq(type(got[1]), "table", "feature gets empty table")
	H.fire("load_state", { zone_milsim = { v = 99, core = { actor_downed = true } } })
	ok(not core.is_actor_downed(), "future version ignored")
	ok(H.log_has("version"), "warned")
	H.fire("load_state", { zone_milsim = "garbage" })
	ok(not core.is_actor_downed())
end)

test("load_state reads MCM so disabled features are off before first update", function()
	local core = boot({ ["zm/core/f08_enabled"] = false })
	H.fire("load_state", {})
	ok(not core.enabled("f08"), "f08 off during load window")
end)

test("first update prunes registry entries for missing NPCs", function()
	local core = boot()
	H.fire("load_state", { zone_milsim = { v = 1, core = {
		downed = { [41] = { t = 0 }, [42] = { t = 0 } },
		limbs = { [41] = {}, [43] = {} } } } })
	H.make_npc(41)
	first_update(core)
	ok(core.is_npc_downed(41)) ; ok(not core.downed_npcs()[42])
	ok(core.get_limbs(41)) ; eq(core.get_limbs(43), nil)
end)

-- ------------------------------------------------------------ Task 3
local function read(p) local f = assert(io.open(p, "r")) local s = f:read("*a") f:close() return s end

test("MCM tree shape and hints, no ui_mcm.get during build", function()
	boot({})
	local mcm = H.load_script("zm_mcm")
	local tree = mcm.on_mcm_load()
	eq(tree.id, "zm")
	eq(#tree.gr, #IDS + 1)
	eq(tree.gr[1].id, "core")
	for i, id in ipairs(IDS) do
		local g = tree.gr[i + 1]
		eq(g.id, id) ; ok(g.sh, "sh") ; ok(#g.gr >= 1, "rows")
		eq(g.text, "ui_mcm_menu_zm_" .. id)
	end
	for _, row in ipairs(tree.gr[1].gr) do
		if row.type == "check" then ok(row.hint:find("^zm_core_"), "core hint " .. row.id) end
	end
	eq(H.mcm_get_calls, 0)
end)

test("all stubs load, toggle and save without errors", function()
	local core = boot({})
	first_update(core)
	for _, id in ipairs(IDS) do
		ok(core.get_feature(id), "feature " .. id)
		H.mcm_values["zm/core/" .. id .. "_enabled"] = false
	end
	H.fire("on_option_change")
	for _, id in ipairs(IDS) do H.mcm_values["zm/core/" .. id .. "_enabled"] = true end
	H.fire("on_option_change")
	local m = {} ; H.fire("save_state", m) ; H.fire("load_state", m)
	ok(not H.log_has("error"), "no errors logged: " .. table.concat(H.log_lines, " | "))
end)

test("every MCM text id exists in localization XML", function()
	boot({})
	local mcm = H.load_script("zm_mcm")
	local tree = mcm.on_mcm_load()
	local xml = read(H.TEXT_DIR .. "ui_st_zm_core.xml")
	for _, id in ipairs(IDS) do xml = xml .. read(H.TEXT_DIR .. "ui_st_zm_" .. id .. ".xml") end
	local function need(s) ok(xml:find('id="' .. s .. '"', 1, true), "missing string " .. s) end
	need("ui_mcm_menu_zm")
	for _, g in ipairs(tree.gr) do
		need(g.text)
		for _, row in ipairs(g.gr) do
			if row.text then need(row.text) end
			if row.hint then need("ui_mcm_" .. row.hint) end
		end
	end
	ok(xml:find("windows%-1251"), "encoding header")
	ok(not xml:find("[\128-\255]"), "ASCII only")
end)

test("core load clears actor_downed when f01 is disabled", function()
	local c = boot({})
	c.set_actor_downed(true, { cause = "test" })
	local m = {}
	c.save_state(m)
	eq(c.is_actor_downed(), true)

	local c2 = boot({ ["zm/core/f01_enabled"] = false })
	c2.load_state(m)
	eq(c2.is_actor_downed(), false)
end)

test("core load re-anchors downed timestamps to current clock", function()
	local c = boot({})
	H.clock = 50000
	c.set_actor_downed(true, { cause = "test" })
	c.mark_npc_downed(42, true, { cause = "test" })
	local m = {}
	c.save_state(m)

	H.clock = 100
	c.load_state(m)
	eq(c.actor_downed_info().t, 100)
	eq(c.downed_npcs()[42].t, 100)
end)

test("mark_npc_downed death/bled_out/silent do not emit npc_revived", function()
	local c = boot({})
	local ev = {}
	c.on("npc_revived", function(id) ev[#ev + 1] = "rev:" .. id end, "core")
	c.on("npc_died", function(id) ev[#ev + 1] = "died:" .. id end, "core")
	c.on("npc_bled_out", function(id) ev[#ev + 1] = "bled:" .. id end, "core")

	c.mark_npc_downed(1, true)
	c.mark_npc_downed(1, false, nil, true)
	c.mark_npc_downed(2, true)
	c.mark_npc_downed(2, false, nil, "bled_out")
	c.mark_npc_downed(3, true)
	c.mark_npc_downed(3, false, nil, "silent")
	c.mark_npc_downed(4, true)
	c.mark_npc_downed(4, false)

	eq(table.concat(ev, ","), "died:1,bled:2,rev:4")
end)

-- ------------------------------------------------------------ feature tests
test("weapon away and back: also when another mod puts empty hands there", function()
	local core = boot() ; first_update(core) ; local a, on = db.actor, 3
	a.hide_weapon = function() on = 15 end ; a.restore_weapon = function() end ; a.active_slot = function() return on end ; a.item_in_slot = function() return {} end ; a.activate_slot = function(_, n) on = n end
	core.weapon_away(true) ; eq(on, 15) ; H.clock = H.clock + 600 ; H.fire("actor_on_update") ; eq(on, 15, "still away") ; core.weapon_away(false) ; H.clock = H.clock + 600 ; H.fire("actor_on_update") ; eq(on, 3)
	on = 2 ; core.weapon_away(true) ; core.weapon_away(false) ; on = 5 ; H.clock = H.clock + 600 ; H.fire("actor_on_update") ; eq(on, 5, "the player took something else")
	on = 0 ; core.weapon_away(true) ; core.weapon_away(false) ; H.clock = H.clock + 600 ; H.fire("actor_on_update") ; eq(on, 15, "nothing in hand before")
end)

-- Each feature owns tests/fNN_test.lua (optional). Use the global H
-- (H.test, H.eq, H.ok, H.load_script, H.fire, ...). Define extra engine stubs
-- inside your own file and clean them up; never edit harness.lua or this file.
rawset(_G, "H", H)
local TEST_DIR = (arg[0]:match("^(.*)[/\\]") or ".") .. "/"
for _, id in ipairs(IDS) do
	local p = TEST_DIR .. id .. "_test.lua"
	if H.file_exists(p) then
		local ok, err = pcall(dofile, p)
		if not ok then
			H.results.fail = H.results.fail + 1
			print("FAIL " .. id .. "_test.lua did not run: " .. tostring(err))
		end
	end
end

for _, extra in ipairs({ "test_f05_turrets.lua", "test_prompts.lua", "test_dryrun.lua", "test_bootcamp.lua", "test_f07_buddy_lasing.lua", "test_f11_wind_cues.lua", "test_gamma_compat.lua" }) do
	local p = TEST_DIR .. extra
	if H.file_exists(p) then
		local ok, err = pcall(dofile, p)
		if not ok then
			H.results.fail = H.results.fail + 1
			print("FAIL " .. extra .. " did not run: " .. tostring(err))
		end
	end
end

print(string.format("\n%d passed, %d failed", H.results.pass, H.results.fail))
os.exit(H.results.fail == 0 and 0 or 1)
