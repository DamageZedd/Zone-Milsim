-- Prompts on the use key (zm_prompts): limbs, treatments, tap / hold, hints. Harness is global H.
local H = H
local eq, ok = H.eq, H.ok

local STUBS = { "game", "key_bindings", "DIK_keys", "actor_menu", "zm_f02_ui", "zm_f05_sights", "zm_f05_zeroing", "zm_f11_carry", "zm_prompts_ui" }
local USE, F = 40, 33
local fx, P, core, tri

local function vec(x, y, z) return { x = x, y = y, z = z } end

local function boot(mcm)
	H.set_mcm(mcm or {})
	rawset(_G, "game", { translate_string = function(s) return s end })
	rawset(_G, "key_bindings", H.enum({ kUSE = USE, kWPN_FIRE = 1 }))
	rawset(_G, "DIK_keys", H.enum({ MOUSE_1 = 337, MOUSE_2 = 338, MOUSE_3 = 339, DIK_DELETE = 211 }))
	fx = { items = {}, opened = {}, given = {}, grabs = {}, released = {}, cam = vec(0, 1.6, 0), dir = vec(0, 0, 1), dist = 99, up = false }
	rawset(_G, "zm_f02_ui", { open = function(id) fx.opened[#fx.opened + 1] = id end, is_open = function() return false end,
		refresh = function() end, close = function() end })
	core = H.load_script("zm_core") ; core.on_game_start()
	tri = H.load_script("zm_f02_triage") ; tri.on_game_start()
	tri.count_items = function(k) return fx.items[k] or 0 end
	tri.find_item = function(k) if (fx.items[k] or 0) > 0 then return { section = function() return k end }, k end end
	local drag = H.load_script("zm_f04_drag")
	drag.can_drag = function(n) return n._drag == true end
	drag.is_dragging = function() return fx.dragging == true end
	drag.phase = function() return "pull" end
	drag.grab = function(n) fx.grabs[#fx.grabs + 1] = n:id() ; fx.dragging = true return true end
	drag.release = function(why) fx.released[#fx.released + 1] = why ; fx.dragging = false return true end
	rawset(_G, "zm_f05_sights", { get = function(w) return w and w._dot end, controls = function(d) return d end })
	rawset(_G, "zm_f05_zeroing", { zm_feature = { id = "f05", defaults = { key_turrets = 211 } }, can_dial = function(w) return w._scope == true end, is_aiming = function() return fx.aim == true end })
	rawset(_G, "zm_f11_carry", { is_up = function() return fx.up end, held_section = function() return fx.up and "zm_kestrel" or nil end })
	P = H.load_script("zm_prompts") ; P.on_game_start()
	H.load_script("zm_f26_prisoners").offers = function() return fx.offers end ; zm_f26_prisoners.start = function(id, kind) fx.deed = kind .. id return true end
	rawset(_G, "zm_prompts_ui", { show = function(on) fx.shown = on end })
	local E = P.E
	E.health = function() return db.actor.health end
	E.camera = function() return fx.cam, fx.dir end
	E.bone = function(n, name) return n._bone and n._bone[name] end
	E.project = function(p) if p.z > 0 then return 512 + p.x * 100, 384 - p.y * 100 end end
	E.menu_open = function() return fx.menu == true end
	E.target = function() return fx.target end
	E.target_dist = function() return fx.dist end
	E.is_stalker = function(o) return o._door ~= true end
	E.is_enemy = function(n) return n._enemy == true end
	E.stalkers = function() return {} end
	E.weapon = function() return fx.weapon end
	E.bind_dik = function(n) return n == "kUSE" and F or 337 end
	E.dik_name = function(d) return ({ [F] = "F", [211] = "Delete", [35] = "H", [199] = "Home", [207] = "End" })[d] end
	E.press = function(d)
		fx.given[#fx.given + 1] = d
		local f = { ret_value = true } ; H.fire("on_before_key_press", d, USE, false, f)
		fx.given_swallowed = f.ret_value == false
		H.fire("on_before_key_release", d, USE, false, {})
	end
	E.let_go = function() fx.let_go = true end
	E.msg = function(id) fx.msg = id end
	db.actor = H.make_npc(0) ; db.actor.health = 1
	H.clock = 1000
	H.fire("actor_on_first_update")
end

local function T(name, fn)
	H.test("prompts: " .. name, function()
		local good, err = pcall(fn)
		for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
		db.actor = nil
		if not good then error(err, 0) end
	end)
end

local function tick(ms) for _ = 1, math.ceil((ms or 50) / 50) do H.clock = H.clock + 50 ; H.fire("actor_on_update") end end
-- Presses the use key; true when the game does not get to see it.
local function down(bind, before)
	local f = { ret_value = before ~= false }
	H.fire("on_before_key_press", F, bind or USE, false, f)
	return f.ret_value == false
end
local function up() H.fire("on_before_key_release", F, USE, false, {}) ; H.fire("on_key_release", F) end

-- A stalker 1.5 m ahead, standing.
local function patient(o)
	o = o or {}
	local n = H.make_npc(o.id or 7, { pos = vec(0, 0, 1.5), info = { npcx_is_companion = true } })
	n._drag, n._enemy = o.drag, o.enemy
	n._bone = { bip01_head = vec(0, 1.7, 1.5), bip01_spine1 = vec(0, 1.3, 1.5), bip01_l_forearm = vec(-0.3, 1.2, 1.5),
		bip01_r_forearm = vec(0.3, 1.2, 1.5), bip01_l_calf = vec(-0.12, 0.5, 1.5), bip01_r_calf = vec(0.12, 0.5, 1.5) }
	fx.target = n ; fx.dist = 1.5
	return n
end
local function look(p) fx.dir = vec(p.x - fx.cam.x, p.y - fx.cam.y, p.z - fx.cam.z) end
local function wound(id, limb, t) for k, v in pairs(t) do core.set_limb(id, limb, k, v) end end

T("the limb nearest the crosshair is chosen", function()
	boot()
	local n = patient()
	wound(7, "leftleg", { bleed = 9, arterial = true }) ; wound(7, "rightarm", { bleed = 2 })
	fx.items = { tourniquet = 2, bandage = 1 }
	look(n._bone.bip01_l_calf) ; tick(100)
	eq(P.get_body().sel.limb, "leftleg")
	eq(P.get_text()[1], "ui_st_zm_prompt_limb_leftleg - ui_st_zm_prompt_wound_arterial")
	eq(P.get_text()[2], "[F] ui_st_zm_f02_kind_tourniquet (2)")
	look(n._bone.bip01_r_forearm) ; tick(100)
	eq(P.get_body().sel.limb, "rightarm")
	local f = P.frame()
	eq(#f.dots, 2, "only limbs that need care") ; eq(f.text[2], "[F] ui_st_zm_f02_kind_bandage (1)")
	local sel = 0
	for _, d in ipairs(f.dots) do if d.sel then sel = sel + 1 ; eq(d.state, "serious") else eq(d.state, "critical") end end
	eq(sel, 1) ; ok(fx.shown, "drawn")
end)

T("no prompt when looking away, too far, healthy, an enemy or a door", function()
	boot()
	local n = patient() ; tick(100) ; eq(P.get_body(), nil, "healthy")
	wound(7, "torso", { bleed = 3 }) ; fx.items.bandage = 1 ; look(n._bone.bip01_spine1)
	tick(100) ; ok(P.get_body(), "wounded")
	fx.target = nil ; fx.dir = vec(1, 0, 0) ; tick(100) ; eq(P.get_body(), nil, "looking away")
	look(n._bone.bip01_spine1) ; n._enemy = true ; tick(100) ; eq(P.get_body(), nil, "enemy") ; n._enemy = nil
	n.position = function() return vec(0, 0, 5) end ; tick(100) ; eq(P.get_body(), nil, "far")
	fx.target = H.make_npc(9) ; fx.target._door = true ; fx.target.alive = function() error("not a living thing") end
	tick(100) ; ok(not H.log_has("update error"), "doors are left alone")
end)

T("a body on the ground is found without being the target", function()
	boot()
	local n = patient({ drag = true }) ; fx.target = nil
	core.mark_npc_downed(7, true, {})
	look(n._bone.bip01_spine1) ; tick(600)
	eq(P.get_body().id, 7) ; eq(P.get_text()[1], "[ui_st_zm_prompt_hold F] ui_st_zm_prompt_drag")
end)

T("best treatment, and the next one when it is missing", function()
	boot()
	local function v(t) t.bleed = t.bleed or 0 ; t.pct = t.pct or 1 return t end
	local function pick(view, limb, items)
		local w, kinds = P.plan(v(view), limb)
		local k, missing = P.choose(kinds, items)
		return w .. ":" .. tostring(k) .. ":" .. tostring(missing)
	end
	eq(pick({ bleed = 9, arterial = true }, "leftleg", { tourniquet = 1, bandage = 1 }), "arterial:tourniquet:nil")
	eq(pick({ bleed = 9, arterial = true }, "leftleg", { bandage = 1, medkit = 4 }), "arterial:bandage:tourniquet")
	eq(pick({ bleed = 9, arterial = true }, "torso", { tourniquet = 1, bandage = 1 }), "arterial:bandage:surgery")
	eq(pick({ bleed = 4, internal = true }, "torso", { bandage = 9, medkit = 1 }), "internal:medkit:surgery")
	eq(pick({ bleed = 4, internal = true }, "torso", { bandage = 9 }), "internal:nil:surgery")
	eq(pick({ bleed = 2 }, "head", { bandage = 1 }), "bleeding:bandage:nil")
	eq(pick({ bleed = 2, fracture = true }, "leftarm", { splint = 1 }), "bleeding:splint:bandage")
	eq(pick({ fracture = true }, "leftarm", {}), "fracture:nil:splint")
	eq(pick({ pct = 0.2 }, "torso", { medkit = 1 }), "damage:medkit:nil")
end)

T("missing item: said so, and with nothing to offer the key stays the game's", function()
	boot()
	patient() ; wound(7, "leftleg", { bleed = 9, arterial = true })
	fx.items = { bandage = 3 } ; tick(100)
	eq(P.get_text()[2], "ui_st_zm_prompt_no_tourniquet  [F] ui_st_zm_f02_kind_bandage (3)")
	fx.items = {} ; tick(600)
	eq(P.get_text()[2], "ui_st_zm_prompt_no_tourniquet")
	ok(not down(), "talking still works")
end)

T("tap treats the limb that was chosen when the key went down", function()
	boot()
	local n = patient({ drag = true })
	wound(7, "leftleg", { bleed = 9, arterial = true }) ; wound(7, "rightarm", { bleed = 2 })
	fx.items = { tourniquet = 1, bandage = 1 }
	look(n._bone.bip01_l_calf) ; tick(100)
	ok(down(), "kept from the game") ; eq(tri.action(), nil, "decided on release")
	look(n._bone.bip01_r_forearm) ; tick(200) ; up()
	eq(tri.action().limb, "leftleg") ; eq(tri.action().kind, "tourniquet") ; eq(tri.action().id, 7)
	eq(#fx.grabs, 0)
	tick(150)
	eq(P.get_body().sel.limb, "leftleg", "stays on the limb being treated") ; ok(P.frame().part > 0, "progress at the dot")
	ok(down()) ; up() ; ok(tri.action(), "a second tap does not restart it") ; eq(#fx.given, 0)
	fx.target = nil ; fx.dir = vec(1, 0, 0) ; tick(200)
	ok(tri.action(), "looking away goes on") ; ok(P.frame().bottom_part > 0, "progress lower centre")
	db.actor.position = function() return vec(2, 0, 0) end ; tick(100)
	eq(tri.action(), nil, "moving away stops it")
end)

T("hold drags after 350 ms; letting the key go keeps hold; a tap lets go", function()
	boot()
	patient({ drag = true }) ; wound(7, "leftleg", { bleed = 2 }) ; fx.items = { bandage = 1 }
	tick(100) ; eq(P.get_text()[3], "[ui_st_zm_prompt_hold F] ui_st_zm_prompt_drag")
	ok(down()) ; tick(300) ; eq(#fx.grabs, 0, "not yet") ; tick(100) ; eq(fx.grabs[1], 7)
	up() ; eq(#fx.released, 0, "same press") ; eq(tri.action(), nil)
	tick(200) ; eq(P.frame().bottom, "[F] ui_st_zm_prompt_let_go")
	ok(down()) ; eq(fx.released[1], "key") ; up() ; eq(#fx.given, 0)
end)

T("a long press with nothing to hold for treats as well", function()
	boot()
	patient() ; wound(7, "leftleg", { bleed = 2 }) ; fx.items = { bandage = 1 } ; tick(100)
	ok(down()) ; tick(400) ; eq(tri.action().kind, "bandage") ; up() ; eq(#fx.given, 0)
end)

T("a wounded enemy: look at his head to question him, at his body to dress the wound", function()
	boot()
	local n = patient({ drag = true, enemy = true }) ; fx.offers = { ask = true, aid = 2 } ; tick(200)
	local b = P.get_body() ; ok(b and #b.list == 2) ; local s = b.sel.deed ; eq(P.get_text()[1], "ui_st_zm_prompt_prisoner") ; ok(down()) ; up() ; eq(fx.deed, s .. "7") ; eq(#fx.given, 0, "the game does not get the key")
	fx.offers = { ask = true } ; tick(200) ; eq(P.get_text()[2], "[F] ui_st_zm_prompt_deed_ask") ; eq(P.get_text()[3], "[ui_st_zm_prompt_hold F] ui_st_zm_prompt_drag")
end)

T("a tap with no use here is given back to the game, once", function()
	boot()
	patient({ drag = true, enemy = true }) ; tick(100)
	ok(down()) ; up()
	eq(#fx.given, 1) ; ok(not fx.given_swallowed, "reaches the game")
	tick(500) ; eq(#fx.given, 1) ; eq(#fx.grabs, 0)
end)

T("the use key is the game's own without a prompt; other keys always", function()
	boot()
	fx.target = H.make_npc(9) ; fx.target._door = true ; fx.dist = 1 ; tick(100)
	ok(not down()) ; up()
	patient() ; wound(7, "torso", { bleed = 2 }) ; fx.items = { bandage = 1 } ; tick(100)
	ok(not down(41), "another bind")
	fx.menu = true ; ok(not down(), "menu up") ; fx.menu = nil
	tick(100) ; down(USE, false) ; up() ; eq(tri.action(), nil, "another mod took this press")
	tick(100) ; ok(down()) ; fx.menu = true ; tick(400) ; fx.menu = nil ; up() ; eq(tri.action(), nil, "menu opened meanwhile")
end)

T("a door or body under the crosshair beats a patient beside it", function()
	boot() ; H.add_companion_squad(100, { 7 })
	local n = patient() ; wound(7, "torso", { bleed = 2 }) ; fx.items = { bandage = 1 } ; look(n._bone.bip01_spine1)
	fx.target = H.make_npc(9) ; fx.target._door = true ; fx.dist = 1.2 ; tick(1700)
	ok(not down()) ; up() ; eq(tri.action(), nil)
	fx.target = nil ; tick(100) ; ok(P.get_body(), "back without the door") ; ok(down()) ; up() ; ok(tri.action())
end)

T("limb dots off: no treating by looking, dragging stays", function()
	boot({ ["zm/f02/limb_dots"] = false })
	patient({ drag = true }) ; wound(7, "torso", { bleed = 2 }) ; fx.items = { bandage = 1 } ; tick(100)
	eq(#P.get_body().list, 0) ; ok(down()) ; tick(400) ; eq(fx.grabs[1], 7)
end)

T("wounded player: hint for a few seconds, holding works after it too, never swallowed", function()
	boot()
	tick(300) ; eq(P.get_action(), nil)
	wound(0, "leftarm", { bleed = 2 }) ; tick(300)
	eq(P.get_hint(), "[ui_st_zm_prompt_hold F] ui_st_zm_prompt_self")
	tick(4300) ; eq(P.get_hint(), nil, "not permanent")
	ok(not down(), "doors and loot keep working") ; tick(200) ; up() ; eq(#fx.opened, 0, "tap")
	down() ; tick(400) ; eq(fx.opened[1], 0) ; ok(fx.let_go, "the game sees the key go up")
	tick(5000) ; eq(P.get_hint(), nil)
	db.actor.health = 0.7 ; tick(300) ; ok(P.get_hint(), "again when health drops")
	tick(4300) ; fx.target = H.make_npc(9) ; fx.target._door = true ; fx.dist = 1.2 ; tick(100)
	down() ; tick(400) ; eq(#fx.opened, 1, "something usable in front")
end)

local function gun(id, t) t = t or {} ; t._sec = t._sec or "wpn_x" ; function t:id() return id end ; function t:section() return self._sec end return t end

T("item hints: once per drawing, with the bound key", function()
	boot()
	fx.weapon = gun(20, { _scope = true }) ; tick(300) ; eq(P.get_hint(), nil, "still being drawn")
	tick(700) ; eq(P.get_hint(), "[Delete] ui_st_zm_prompt_dials")
	tick(4300) ; eq(P.get_hint(), nil) ; tick(8000) ; eq(P.get_hint(), nil, "once")
	fx.weapon = nil ; tick(300) ; fx.weapon = gun(20, { _scope = true }) ; tick(1000) ; ok(P.get_hint(), "drawn again")
	tick(4300)
	fx.weapon = gun(21, { _dot = { steps = true } }) ; tick(1000) ; eq(P.get_hint(), "[Delete] ui_st_zm_prompt_sight")
	tick(4300) ; fx.weapon = gun(22, { _dot = {} }) ; tick(1500) ; eq(P.get_hint(), nil, "a sight without controls")
	fx.up = true ; tick(1000) ; eq(P.get_hint(), "[ui_st_zm_prompt_lmb] ui_st_zm_prompt_program") ; tick(9000) ; eq(P.get_hint(), nil)
end)

T("Vector 21 hint while aimed", function()
	boot()
	fx.weapon = gun(30, { _sec = "zm_f06_lrf_pro", _scope = true }) ; tick(1500) ; eq(P.get_hint(), nil)
	fx.aim = true ; tick(300)
	eq(P.get_hint(), "[ui_st_zm_prompt_lmb] ui_st_zm_prompt_range  [F] ui_st_zm_prompt_mode")
end)

T("hints off, or key unbound: no hints", function()
	boot({ ["zm/core/hints"] = false })
	fx.weapon = gun(20, { _scope = true }) ; wound(0, "leftarm", { bleed = 2 }) ; tick(2000) ; eq(P.get_hint(), nil)
	down() ; tick(400) ; eq(fx.opened[1], 0, "holding still works")
	boot({ ["zm/f05/key_turrets"] = -1 })
	fx.weapon = gun(20, { _scope = true }) ; tick(2000) ; eq(P.get_hint(), nil)
end)

T("triage and drag keys are unbound and never fire", function()
	boot()
	eq(core.cfg("f02", "key"), -1) ; eq(core.cfg("f04", "key"), -1)
	for _, d in ipairs({ -1, 0, 64, 66, 35, 36 }) do H.fire("on_key_press", d) ; ok(not core.is_key(d, "f02", "key"), "key " .. d) end
	eq(#fx.opened, 0)
end)

T("saved keys shared with a device become unbound, chosen ones stay", function()
	boot({ ["zm/f02/key"] = 35, ["zm/f11/key_program"] = 35, ["zm/f04/key"] = 36, ["zm/f11/key_kestrel"] = 36 })
	eq(core.cfg("f02", "key"), -1) ; eq(core.cfg("f04", "key"), -1)
	H.reset()
	boot({ ["zm/f02/key"] = 35, ["zm/f11/key_program"] = 50, ["zm/f04/key"] = 66, ["zm/f11/key_kestrel"] = 36 })
	eq(core.cfg("f02", "key"), 35) ; eq(core.cfg("f04", "key"), 66)
end)

T("every prompt string exists", function()
	local f = assert(io.open(H.TEXT_DIR .. "ui_st_zm_prompts.xml")) ; local x = f:read("*a") ; f:close()
	f = assert(io.open(H.SCRIPT_DIR .. "zm_prompts.script")) ; local s = f:read("*a") ; f:close()
	local function need(id) ok(x:find('"ui_st_zm_prompt_' .. id .. '"', 1, true), "missing " .. id) end
	for id in s:gmatch('gt%("([%l_]+)"%)') do need(id) end
	for _, id in ipairs({ "lmb", "rmb", "mmb", "dials", "sight", "program", "range", "mode" }) do need(id) end
	for _, l in ipairs({ "head", "torso", "leftarm", "rightarm", "leftleg", "rightleg" }) do need("limb_" .. l) end
	for _, w in ipairs({ "internal", "arterial", "heavy", "bleeding", "fracture", "damage" }) do need("wound_" .. w) end
	for _, k in ipairs({ "bandage", "tourniquet", "splint", "medkit", "surgery" }) do need("no_" .. k) end
end)

T("Interaction Dot Marks steps aside while a body prompt is up, and gets its key back", function()
	boot()
	local sw = {} ; rawset(_G, "ui_hud_dotmarks", { set_killswitch = function(off, what) sw[what] = off end })
	local n = patient() ; tick(100) ; ok(not sw.input)
	wound(7, "torso", { bleed = 3 }) ; fx.items.bandage = 1 ; look(n._bone.bip01_spine1)
	tick(100) ; ok(sw.input and sw.markloop, "off")
	fx.target = nil ; fx.dir = vec(1, 0, 0) ; tick(100) ; ok(sw.input == false and sw.markloop == false, "on again")
	fx.target = n ; look(n._bone.bip01_spine1) ; tick(100) ; ok(sw.input) ; fx.menu = true ; tick(100) ; ok(sw.input == false, "menu")
	fx.menu = false ; tick(100) ; ok(sw.input) ; H.fire("actor_on_net_destroy") ; ok(sw.input == false, "level change")
	rawset(_G, "ui_hud_dotmarks", nil)
end)

T("a downed companion without a wound to treat: revive with a medkit", function()
	boot()
	local n = patient({ drag = true }) ; core.mark_npc_downed(7, true, {}) ; look(n._bone.bip01_spine1)
	fx.items = { medkit = 2 } ; tick(600)
	eq(P.get_text()[1], "[F] ui_st_zm_prompt_revive (2)") ; eq(P.get_text()[2], "[ui_st_zm_prompt_hold F] ui_st_zm_prompt_drag")
	ok(down()) ; up() ; eq(tri.action().kind, "medkit") ; eq(tri.action().id, 7) ; eq(#fx.given, 0)
	tick(200) ; ok(P.frame().part > 0, "progress") ; ok(down()) ; up() ; ok(tri.action(), "not restarted")
	tri.cancel("x") ; n._drag = false ; tick(600) ; eq(P.get_text()[1], "[F] ui_st_zm_prompt_revive (2)", "without drag as well")
	fx.items = {} ; tick(600) ; eq(P.get_text()[1], "ui_st_zm_prompt_no_medkit") ; ok(not down(), "nothing to do: the game's key")
end)

T("revive is offered when the wound has no item for it, and never to those standing or strangers", function()
	boot()
	local n = patient() ; wound(7, "leftarm", { fracture = true }) ; look(n._bone.bip01_l_forearm)
	fx.items = { medkit = 1 } ; tick(600) ; eq(#P.get_text(), 2, "standing: only the splint line")
	core.mark_npc_downed(7, true, {}) ; tick(600)
	eq(P.get_text()[2], "ui_st_zm_prompt_no_splint  [F] ui_st_zm_prompt_revive (1)")
	H.load_script("zm_f01_camp") ; rawset(_G, "companion_dbno", {}) ; rawset(_G, "get_object_story_id", function() return "hip" end)
	tick(600) ; local s = P.get_text()[2] ; rawset(_G, "companion_dbno", nil) ; rawset(_G, "get_object_story_id", nil)
	eq(s, "ui_st_zm_prompt_no_splint", "another mod's patient")
	n._info.npcx_is_companion = nil ; tick(600) ; eq(P.get_text()[2], "ui_st_zm_prompt_no_splint", "stranger")
end)
