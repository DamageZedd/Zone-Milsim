-- Offline tests for the F05 scope turrets (loaded by tests/run_tests.lua).
local H = H
local test, eq, ok = H.test, H.eq, H.ok
local STUBS = { "ini_sys", "DIK_keys", "actor_menu", "game", "zm_f05_turrets_ui", "zm_f05_turret_data", "zm_f11_carry", "zm_f05_sights", "z_mark_switch", "get_console" }

local T, Z, S, log, wpn

local function finish()
	if T.is_open() then T.close("test") end
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
end

-- data = false: a scope without known turrets
local function setup(opts)
	opts = opts or {}
	H.reset() ; H.set_mcm({})
	rawset(_G, "ini_sys", { r_float_ex = function(_, _, _, d) return d end, r_string_ex = function(_, sec, key) return key == "parent_section" and opts.parent or nil end })
	rawset(_G, "DIK_keys", H.enum({ DIK_DELETE = 211 }))
	rawset(_G, "actor_menu", { set_msg = function(_, s) log.msg = s end })
	rawset(_G, "game", { translate_string = function(id) return id end })
	log = { turn = {}, clicks = 0, dialog = false, attached = false, raised = false }
	wpn = { sec = opts.sec or "wpn_m98b", status = opts.status or 1, zoomed = opts.zoomed }
	function wpn:id() return 7 end
	function wpn:section() return self.sec end
	function wpn:GetFireDistance() return 1000 end
	function wpn:GetScopeStatus() return self.status end
	function wpn:IsScopeAttached() return false end
	function wpn:IsZoomed() return self.zoomed == true end
	H.objects[7] = wpn
	db.actor = { active_item = function() return log.item == nil and wpn or log.item or nil end }
	H.load_script("zm_core").on_game_start()
	Z = H.load_script("zm_f05_zeroing") ; Z.on_game_start()
	local D = H.load_script("zm_f05_turret_data")
	S = H.load_script("zm_f05_sights")
	log.light = 1
	S.E.read = function() return log.light end
	S.E.write = function(v) log.light = v end
	S.on_game_start()
	T = H.load_script("zm_f05_turrets")
	rawset(_G, "zm_f05_turrets_ui", { is_shown = function() return log.dialog end })
	local E = T.E
	E.visual = function() return opts.visual or [[anomaly_weapons\wpn_m98b\wpn_m98b_hud.ogf]] end
	E.weapon = function() local w = db.actor:active_item() return w and (Z.can_dial(w) or S.get(w)) and w or nil end
	E.attach = function() if opts.no_attach then return false end log.attached = true return true end
	E.detach = function() log.attached = false end
	E.turn = function(_, k, deg) log.turn[k] = deg end
	E.screen = function(_, k) return 500, 300 end
	E.raise = function(o) log.raised = o ~= nil ; log.pose = o end
	E.turrets_at = function() return log.at or { 0.055, -0.011, 0.305 } end
	E.dialog = function(on) log.dialog = on end
	E.click = function() log.clicks = log.clicks + 1 end
	T.on_game_start()
	H.fire("actor_on_first_update")
	return D
end

local function run(ms) for _ = 1, ms / 20 do H.clock = H.clock + 20 ; H.fire("actor_on_update") end end

test("f05 turrets: key opens knobs on a known scope, closing cleans up", function()
	setup()
	H.fire("on_key_press", 211) ; run(40)
	ok(T.is_open() and T.has_knobs()) ; ok(log.attached and log.raised and log.dialog)
	T.close("key")
	ok(not T.is_open()) ; ok(not log.attached and not log.raised and not log.dialog)
	finish()
end)

test("f05 turrets: one click = 0.1 mil and 3.6 degrees, coarse = 1 mil", function()
	setup() ; T.open()
	T.press("elev_up") ; T.release() ; run(1000)
	eq(select(1, Z.get_turret(7)), 0.1) ; ok(math.abs(log.turn.elev - 3.6) < 0.01, "turned " .. tostring(log.turn.elev))
	T.press("wind_left", true) ; T.release() ; run(1000)
	eq(select(2, Z.get_turret(7)), -1) ; ok(math.abs(log.turn.wind + 36) < 0.01)
	eq(T.values().elev, "U 0.1") ; eq(T.values().wind, "L 1.0") ; eq(log.clicks, 2)
	T.act("reset") ; eq(T.values().elev, "- 0.0") ; eq(T.values().wind, "- 0.0")
	finish()
end)

test("f05 turrets: holding repeats, letting go stops, limits do not click", function()
	setup() ; T.open()
	T.press("elev_up") ; run(1000) ; T.release()
	local e = Z.get_turret(7) ; ok(e >= 0.7 and e <= 1.1, "after 1 s: " .. e)
	run(500) ; eq(Z.get_turret(7), e)
	Z.dial_turret(wpn, 99, 0, true) ; local n = log.clicks
	eq(T.act("elev_up"), false) ; eq(log.clicks, n)
	finish()
end)

test("f05 turrets: zero buttons step the zero and show it", function()
	setup() ; T.open()
	eq(T.values().zero, "100 m") ; T.act("zero_up") ; eq(T.values().zero, "200 m")
	T.act("zero_down") ; eq(T.values().zero, "100 m") ; eq(T.act("zero_down"), false)
	finish()
end)

test("f05 turrets: unknown scope or failed attach fall back to the panel", function()
	for _, o in ipairs({ { visual = "x\\nothing_hud.ogf" }, { no_attach = true } }) do
		setup(o) ; ok(T.open()) ; ok(not T.has_knobs()) ; ok(not log.raised) ; ok(log.dialog)
		T.act("elev_up") ; eq(Z.get_turret(7), 0.1)
		finish()
	end
end)

test("f05 turrets: no scope = message only; weapon switch, death and level change close", function()
	setup({ status = 0 }) ; eq(T.open(), false) ; eq(log.msg, "ui_st_zm_f05_no_turrets") ; finish()
	setup() ; T.open() ; log.item = false ; run(40) ; ok(not T.is_open()) ; ok(not log.attached) ; finish()
	for _, cb in ipairs({ "actor_on_before_death", "actor_on_net_destroy" }) do
		setup() ; T.open() ; H.fire(cb) ; ok(not T.is_open()) ; finish()
	end
end)

test("f05 turrets: every generated position parses and is plausible", function()
	local D = setup() ; local n = 0
	for k in pairs(D.D) do
		local r = D.get(k:gsub("/", "\\") .. "_hud.ogf") ; n = n + 1
		ok(r and r.bone ~= "" and (r.side == "R" or r.side == "L"), k)
		for _, q in pairs({ r.elev, r.wind }) do
			ok(q.r > 0.004 and q.r < 0.025 and q.h > 0 and q.h < 0.06, k .. " size")
			ok(r.elev.y > r.wind.y and (r.wind.x > r.elev.x) == (r.side == "R"), k .. " axes")
			ok(math.abs(q.x) < 0.3 and math.abs(q.y) < 0.4 and math.abs(q.z) < 0.6, k .. " place")
		end
	end
	ok(n > 600) ; finish()
end)

test("f05 turrets: button rows stay on screen and do not overlap", function()
	rawset(_G, "class", rawget(_G, "class") or function() return function() end end)
	setup()
	local f = io.open("00_Core/gamedata/scripts/zm_f05_turrets_ui.script"):read("*a")
	local src = f:match("(local GUI = nil.-)\nclass ")
	local env = setmetatable({}, { __index = _G }) ; local c = loadstring(src) ; setfenv(c, env) ; c()
	for _, r in ipairs({ 0.75, 1 }) do for _, sd in ipairs({ "L", "R" }) do
		for _, p in ipairs({ { 500, 300, 560, 330 }, { 5, 5, 5, 5 }, { 1020, 760, 1020, 760 }, {} }) do
			local L = env.layout(p[1], p[2], p[3], p[4], sd, r)
			for k, q in pairs(L) do ok(q[1] >= 0 and q[1] + 188 * r <= 1024 and q[2] >= 20 and q[2] + 26 <= 768, k .. " off screen") end
			ok(L.elev[2] - L.zero[2] >= 48 and L.wind[2] - L.elev[2] >= 48 and L.reset[2] > L.wind[2] + 25)
		end
	end end
	finish()
end)

-- ----------------------------------------------------------------- red dots
test("f05 red dots: never zeroed or dialled, not even with iron sights on; scopes still are", function()
	for _, sec in ipairs({ "wpn_ak74_eot", "wpn_m4_e0t2_magd", "wpn_ak74_ekp8_18", "wpn_mp5_c-more", "wpn_ak101_kobra", "wpn_m4_uh1_magd_unity_off", "wpn_m4a1_t12", "wpn_g36" }) do
		setup({ sec = sec })
		H.set_mcm({ ["zm/f05/iron_sights"] = true })
		eq(Z.can_dial(wpn), false, sec) ; eq(Z.dial_turret(wpn, 1, 0), nil, sec) ; eq(Z.get_turret(7), 0)
		finish()
	end
	for _, sec in ipairs({ "wpn_m98b", "wpn_ak101_pso1m21", "wpn_ak74u_kashtan_rmr", "wpn_ash12_mark8_rmr", "wpn_sig550_acog", "wpn_g36k_acog" }) do
		setup({ sec = sec }) ; eq(Z.can_dial(wpn), true, sec) ; finish()
	end
end)

test("f05 red dots: a scope with an RMR on top is still a scope", function()
	setup({ sec = "wpn_ash12_mark8_rmr", parent = "wpn_ash12" })
	eq(Z.can_dial(wpn), true) ; finish()
end)

test("f05 red dots: EOTech has up / down, NV and off, 20 day and 10 NV levels", function()
	setup({ sec = "wpn_ak74_eot" }) ; ok(T.open()) ; ok(not T.has_knobs())
	local c = T.dot() ; ok(c.steps and c.nv and c.off) ; ok(not c.ret and not c.single)
	eq(T.values().light, "12/20")
	T.act("up") ; eq(T.values().light, "13/20") ; ok(log.light > 1)
	T.press("up") ; run(3000) ; T.release() ; eq(T.values().light, "20/20")
	T.act("nv") ; eq(T.values().light, "NV 4/10") ; ok(log.light < 0.25)
	for _ = 1, 9 do T.act("up") end ; eq(T.values().light, "NV 10/10")
	T.act("nv") ; eq(T.values().light, "20/20")
	T.act("off") ; eq(log.light, 0) ; T.act("down") ; eq(T.values().light, "20/20") ; ok(log.light > 1)
	eq(T.act("elev_up"), false) ; eq(T.act("reset"), false)
	finish()
end)

test("f05 red dots: dial, cycle button, push switch, passive and automatic sights", function()
	setup({ sec = "wpn_m4_compm4s" }) ; T.open()
	ok(T.dot().steps and not T.dot().off) ; eq(T.values().light, "5/9")
	for _ = 1, 20 do T.act("down") end ; eq(T.values().light, "ui_st_zm_f05_off") ; eq(log.light, 0)
	T.act("up") ; eq(T.values().light, "NV 1/7") ; finish()
	setup({ sec = "wpn_m4_deltapoint" }) ; T.open()
	eq(T.dot().single, "cycle") ; for _ = 1, 4 do T.act("single") end ; eq(T.values().light, "8/8")
	T.act("single") ; eq(T.values().light, "1/8") ; eq(T.act("up"), false) ; finish()
	setup({ sec = "wpn_ak74_okp" }) ; T.open()
	eq(T.values().light, "ui_st_zm_f05_auto") ; T.act("single") ; eq(log.light, 0) ; T.act("single") ; eq(log.light, 1) ; finish()
	for _, s in ipairs({ "mepro", "1p63", "rakurs", "d0cter" }) do
		setup({ sec = "wpn_ak74_" .. s }) ; T.open()
		for _, a in ipairs({ "up", "down", "single", "off", "nv", "ret" }) do eq(T.act(a), false, s .. a) end
		eq(log.light, 1) ; finish()
	end
end)

test("f05 red dots: the player's own brightness comes back", function()
	setup({ sec = "wpn_ak74_eot" }) ; log.light = 1.5 ; T.open()
	T.act("off") ; eq(log.light, 0) ; T.close("key")
	log.item = false ; run(400) ; eq(log.light, 1.5)
	log.item = nil ; run(400) ; eq(log.light, 0)
	H.fire("main_menu_on_init") ; eq(log.light, 1.5) ; run(400) ; eq(log.light, 0)
	H.fire("actor_on_net_destroy") ; eq(log.light, 1.5)
	finish()
end)

test("f05 red dots: reticle button uses the sight's marks; levels are saved", function()
	setup({ sec = "wpn_ak101_kobra" })
	local mark = 3
	rawset(_G, "z_mark_switch", { parse_parameters = function() return { ms_count = 4, ms_current = mark } end, select_mark = function(_, m) mark = m return true end })
	T.open() ; eq(T.act("ret"), true) ; eq(mark, 0)
	T.act("up") ; local v = T.values().light ; local t = S.save()
	S.load({}) ; ok(T.values().light ~= v) ; S.load(t) ; eq(T.values().light, v)
	finish()
end)

test("f05 red dots: every sight has usable controls, a note text and a sane range", function()
	setup()
	local xml = io.open("00_Core/gamedata/configs/text/eng/ui_st_zm_f05.xml"):read("*a")
	for n, d in pairs(S.SIGHTS) do
		local c = S.controls(d) ; ok(xml:find('"' .. c.note .. '"', 1, true), n .. " note")
		if c.steps or d.kind == "cycle" then
			local last = -1
			for p = 1, (d.nv or 0) + d.day do
				local f = S.factor(d, { pos = p, on = true })
				ok(f > last and f > 0 and f <= 2.5, n .. " step " .. p) ; last = f
			end
		end
	end
	for k in io.open("00_Core/gamedata/scripts/zm_f05_turrets_ui.script"):read("*a"):gmatch('"(ui_st_[%w_]-[^_])"') do ok(xml:find('"' .. k .. '"', 1, true), k) end
	for _, k in ipairs({ "cycle", "switch", "nv", "ret", "off" }) do ok(xml:find('"ui_st_zm_f05_btn_' .. k .. '"', 1, true), k) end
	finish()
end)

test("f05 turrets: the pose brings the turrets into view and corrects what is left", function()
	setup() ; T.open() ; run(40)
	local first = log.pose[1] ; ok(math.abs(first) < 0.6)
	log.at = { T.VIEW_AT[1] + 0.02, T.VIEW_AT[2], T.VIEW_AT[3] } ; run(700)
	ok(math.abs(log.pose[1] - (first - 0.02)) < 1e-6)
	local l, r = T.pose_for({ -0.1, 0, 0.3 }, "L"), T.pose_for({ 0.1, 0, 0.3 }, "R")
	eq(l[4], r[4]) ; eq(l[5], -r[5]) ; eq(l[6], -r[6])
	finish()
end)

test("f05 turrets: knob triangles face outwards", function()
	for _, k in ipairs({ "elev", "wind" }) do
		local f = io.open("00_Core/gamedata/meshes/dynamics/zm/zm_turret_" .. k .. ".ogf", "rb") ; local d = f:read("*a") ; f:close()
		local function u(i, n) local v = 0 for b = n - 1, 0, -1 do v = v * 256 + d:byte(i + b) end return v end
		local function fl(i) local v = u(i, 4) if v == 0 then return 0 end local s = v >= 2^31 and -1 or 1 v = v % 2^31 local e = math.floor(v / 2^23) return s * (1 + (v % 2^23) / 2^23) * 2^(e - 127) end
		local p = 1 + 8 + 44 + 8 + 8            -- header chunk, children chunk, first child
		local V, I
		while not I do local id, n = u(p, 4), u(p + 4, 4) ; if id == 3 then V = p + 16 elseif id == 4 then I = p + 8 end ; if not I then p = p + 8 + n end end
		local bad = 0
		for t = 0, u(I, 4) / 3 - 1 do
			local q = {}
			for c = 0, 2 do local a = V + 60 * u(I + 4 + (t * 3 + c) * 2, 2) ; q[c] = { fl(a), fl(a + 4), fl(a + 8), fl(a + 12), fl(a + 16), fl(a + 20) } end
			local a, b, c = q[0], q[1], q[2]
			local x1, y1, z1, x2, y2, z2 = b[1]-a[1], b[2]-a[2], b[3]-a[3], c[1]-a[1], c[2]-a[2], c[3]-a[3]
			local dot = (y1*z2 - z1*y2) * a[4] + (z1*x2 - x1*z2) * a[5] + (x1*y2 - y1*x2) * a[6]
			if dot < -1e-12 then bad = bad + 1 end
		end
		eq(bad, 0, k)
	end
end)

test("f05 turrets: opened while aiming, the knobs come once the weapon is down", function()
	setup({ zoomed = true }) ; T.open() ; run(200)
	ok(T.is_open() and not T.has_knobs() and not log.raised)
	wpn.zoomed = false ; run(100) ; ok(T.has_knobs() and not log.raised) ; run(400) ; ok(log.raised)
	T.close("key") ; ok(not log.attached and not log.raised) ; finish()
end)

test("f05 red dots: zero keys step the brightness, a passive sight says why not", function()
	setup({ sec = "wpn_ak74_eot" })
	H.fire("on_key_press", 201) ; eq(S.value(wpn), "13/20") ; eq(log.msg, "ui_st_zm_f05_lbl_light: 13/20")
	H.fire("on_key_press", 209) ; eq(S.value(wpn), "12/20") ; eq(Z.get_zero(7), 100) ; finish()
	setup({ sec = "wpn_ak74_mepro" }) ; H.fire("on_key_press", 201) ; eq(log.msg, "ui_st_zm_f05_note_none") ; finish()
end)
