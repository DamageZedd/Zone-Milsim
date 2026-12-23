-- Offline tests for the F05 scope turrets (loaded by tests/run_tests.lua).
local H = H
local test, eq, ok = H.test, H.eq, H.ok
local STUBS = { "ini_sys", "DIK_keys", "actor_menu", "game", "zm_f05_turrets_ui", "zm_f05_turret_data", "zm_f11_carry", "zm_f05_sights", "zm_f05_hand", "zm_f05_hand_data", "z_mark_switch", "get_console" }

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
	E.fitted = function() return log.attached end
	E.turn = function(_, k, deg) log.turn[k] = deg end
	E.screen = function(_, k) return 500, 300 end
	E.raise = function(o) log.raised = o ~= nil ; log.pose = o ; log.path[#log.path + 1] = E.turrets_at() end
	log.path = {}
	E.turrets_at = function()
		local o = log.pose or { 0, 0, 0 } ; local a = log.at or { 0.055, -0.011, 0.305 }
		return { a[1] + o[1], a[2] + o[2], a[3] + o[3] }
	end
	E.dialog = function(on) log.dialog = on end
	E.click = function() log.clicks = log.clicks + 1 end
	T.on_game_start()
	H.fire("actor_on_first_update")
	return D
end

local function run(ms) for _ = 1, ms / 20 do H.clock = H.clock + 20 ; H.fire("actor_on_update") end end

test("f05 turrets: key opens knobs on a known scope, closing cleans up", function()
	setup()
	H.fire("on_key_press", 211) ; run(240)
	ok(T.is_open() and T.has_knobs()) ; ok(log.attached and log.raised and log.dialog)
	T.close("key")
	ok(not T.is_open()) ; run(600) ; ok(log.attached and not log.raised and not log.dialog)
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
	setup() ; T.open() ; log.item = false ; run(40) ; ok(not T.is_open()) ; ok(log.attached) ; finish()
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

test("f05 turrets: one smooth way up and back, whatever else moves the weapon", function()
	for _, own in ipairs({ false, true }) do      -- true: something else shoves it away meanwhile
		setup() ; T.open() ; run(160) ; log.path = {}
		for n = 1, 40 do if own then log.at = { 0.055 + n * 0.002, -0.011, 0.305 + n * 0.003 } end run(20) end
		run(500)
		local p = T.E.turrets_at() ; for i = 1, 3 do ok(math.abs(p[i] - T.VIEW_AT[i]) < 0.012, "arrives") end
		local far, jump = 0, 0
		for i = 2, #log.path do far = math.max(far, log.path[i][3]) ; jump = math.max(jump, math.abs(log.path[i][3] - log.path[i - 1][3])) end
		ok(far < 0.325, "never further away than at rest") ; ok(jump < 0.02, "no jumps")
		T.close("key") ; log.at = nil ; run(600) ; ok(not log.raised, "offset gone") ; finish()
	end
	local l, r = T.pose_for({ -0.1, 0, 0.3 }, "L"), T.pose_for({ 0.1, 0, 0.3 }, "R") ; eq(l[4], r[4]) ; eq(l[5], -r[5])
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
	T.close("key") ; run(600) ; ok(log.attached and not log.raised) ; finish()
end)

test("f05 red dots: zero keys step the brightness, a passive sight says why not", function()
	setup({ sec = "wpn_ak74_eot" })
	H.fire("on_key_press", 201) ; eq(S.value(wpn), "13/20") ; eq(log.msg, "ui_st_zm_f05_lbl_light: 13/20")
	H.fire("on_key_press", 209) ; eq(S.value(wpn), "12/20") ; eq(Z.get_zero(7), 100) ; finish()
	setup({ sec = "wpn_ak74_mepro" }) ; H.fire("on_key_press", 201) ; eq(log.msg, "ui_st_zm_f05_note_none") ; finish()
end)

-- The hand: rifle at rest lies at REST in hand space, the right hand on its grip.
local function with_hand(opts)
	setup(opts) ; H.load_script("zm_f05_hand_data")
	local A = H.load_script("zm_f05_hand")
	local I = { i = { 1, 0, 0 }, j = { 0, 1, 0 }, k = { 0, 0, 1 } }
	local function at(x, y, z) return { i = I.i, j = I.j, k = I.k, c = { x, y, z } } end
	log.ik, log.target, log.fingers = {}, {}, "none"
	A.E.available = function() return true end
	A.E.weapon = function() return db.actor and db.actor:active_item() end
	A.E.hand = function(s) return s == 0 and at(0.11, -0.12, 0.25) or at(0.05, -0.12, 0.53) end
	A.E.rifle = function() return log.raised and A.turned(at(0.09, -0.08, 0.31), { 0, 1, 0 }, 40) or at(0.09, -0.08, 0.31) end
	A.E.rifle_seen = function() return A.E.rifle() end
	A.E.gun = function() return at(0.09, -0.08, 0.31) end
	A.E.idle = function() log.idle = (log.idle or 0) + 1 end
	A.E.hud_seen = function() return at(-0.04, -0.04, -0.15) end
	A.E.set_hand = function(s, p) log.target[s] = p end
	A.E.ik = function(s, on) log.ik[s] = on end
	A.E.fingers = function(mm, side) log.fingers = mm ; log.arm = mm and side or log.arm end
	A.on_game_start()
	return A
end
local function frame(ms) for _ = 1, ms / 20 do H.clock = H.clock + 20 ; H.fire("actor_on_update") ; if _G.COnHudIKTarget then _G.COnHudIKTarget() end end end
local function near(a, b, e) return math.abs(a - b) < (e or 1e-4) end

test("f05 hand: reaches, pinches at the turret's size, twists it and regrips", function()
	local A = with_hand() ; T.open() ; frame(60)
	frame(160) ; ok(log.ik[0] and log.ik[1]) ; frame(700)
	eq(log.fingers, "in") ; ok(A.holding() == nil) ; eq(log.pose[5], 0)      -- the motion turns the rifle
	T.act("elev_up") ; frame(400) ; eq(A.holding(), "elev") ; T.act("elev_down") ; frame(100)
	local d = zm_f05_turret_data.get([[anomaly_weapons\wpn_m98b\wpn_m98b_hud.ogf]])
	eq(log.fingers, math.floor(d.elev.r * 1060 + 0.5))
	local face = log.turn.elev
	T.act("elev_up") ; frame(300) ; ok(near(log.turn.elev - face, 3.6, 0.1), "one click")
	T.act("elev_up", true) ; T.act("elev_up", true)
	local opened = false
	for _ = 1, 100 do frame(20) ; if type(log.fingers) == "number" and log.fingers > d.elev.r * 1060 + 3 then opened = true end end
	ok(opened, "fingers opened to grip again") ; ok(near(log.turn.elev - face, 75.6, 0.1))
	T.act("wind_left") ; frame(420) ; eq(A.holding(), "wind") ; frame(900) ; eq(log.fingers, "point")
	T.close("key") ; frame(500)
	ok(not A.is_running() and not log.ik[0] and not log.ik[1] and log.fingers == nil and _G.COnHudIKTarget == nil)
	finish()
end)

test("f05 hand: left hand keeps its place on the turned rifle, right hand starts and ends on the grip", function()
	local A = with_hand() ; T.open() ; frame(180)
	local p = log.target[0] ; ok(near(p.c[1], 0.11, 0.01) and near(p.c[2], -0.12, 0.01) and near(p.c[3], 0.25, 0.01))
	frame(600)
	local rel = A.mul(log.target[1], A.inv(A.E.rifle())) ; ok(near(rel.c[1], 0.05 - 0.09) and near(rel.c[2], -0.04) and near(rel.c[3], 0.22))
	db.actor.active_item = function() return nil end ; frame(40)
	ok(not A.is_running() and not log.ik[0]) ; finish()
end)

test("f05 hand: option off or no engine support turns the dials without a hand", function()
	local A = with_hand() ; A.E.available = function() return false end
	T.open() ; frame(100) ; ok(not A.is_running())
	local f = log.turn.elev ; T.act("elev_up") ; frame(900) ; ok(near(log.turn.elev - f, 3.6, 0.05)) ; finish()
end)

test("f05 turrets: waits for a carried device's own offset, brings the device back", function()
	setup() ; local up, busy, shown = true, true, nil
	rawset(_G, "zm_f11_carry", { is_up = function() return up end, busy = function() return busy end, section = function() return "zm_kestrel" end,
		hide = function() up = false end, show = function(s) shown = s end })
	T.open() ; run(600) ; ok(not log.raised) ; busy = false ; run(400) ; ok(log.raised)
	T.close("key") ; run(700) ; eq(shown, "zm_kestrel") ; finish()
end)

test("f05 hand: hold to pinch, the mouse twists click by click, release lets go at once", function()
	local A = with_hand() ; T.open() ; frame(700)
	local flags = {} ; A.on_before_mouse_move(0, 0, nil, flags) ; ok(flags.ret_value) ; ok(T.by_hand())
	eq(A.under_finger(), "elev") ; A.press() ; frame(320) ; eq(A.holding(), "elev")
	A.on_before_mouse_move(-50, 40) ; frame(240)                      -- top dial: left / right only
	local e, w = Z.get_turret(7) ; ok(near(e, 0.3) and w == 0) ; eq(log.clicks, 3)
	A.on_before_mouse_move(20, 0) ; frame(160) ; ok(near(Z.get_turret(7), 0.2))
	T.coarse(true) ; A.on_before_mouse_move(-130, 0) ; frame(3000) ; ok(near(Z.get_turret(7), 2.2)) ; T.coarse(false)
	A.release() ; frame(20) ; eq(log.fingers, "point") ; ok(A.holding() == nil)
	frame(900) ; ok(A.holding() == nil and log.fingers == "point", "does not grab again")
	local v = Z.get_turret(7) ; A.on_before_mouse_move(-200, 0) ; frame(200) ; ok(near(Z.get_turret(7), v), "no turning without holding")
	finish()
end)

test("f05 hand: side dial turns with up / down, empty space grabs nothing", function()
	local A = with_hand() ; T.open() ; frame(1100)
	for _ = 1, 8 do A.on_before_mouse_move(400, -400) end ; frame(500) ; ok(A.under_finger() == nil)
	A.press() ; A.on_before_mouse_move(-90, -90) ; frame(300) ; ok(Z.get_turret(7) == 0 and A.holding() == nil)
	-- walk the finger until it is on the side dial
	for _ = 1, 200 do if A.under_finger() == "wind" then break end A.on_before_mouse_move(-4, 6) ; frame(60) end
	if A.under_finger() == "wind" then
		A.press() ; frame(320) ; eq(A.holding(), "wind") ; A.on_before_mouse_move(60, -33) ; frame(200)
		local e, w = Z.get_turret(7) ; ok(e == 0 and near(w, 0.2)) ; A.release()
	else ok(false, "side dial not reachable") end
	finish()
end)

test("f05 hand: windage turret on the left - right hand holds, left hand works, view mirrored", function()
	local A = with_hand({ visual = [[anomaly_weapons\wpn_ace52\wpn_ace52_hamr_hud.ogf]] })
	T.open() ; frame(900) ; eq(T.side(), "L") ; eq(log.arm, 1) ; ok(log.pose[5] < 0)
	local rest = A.mul(log.target[0], A.inv(A.E.gun())) ; ok(near(rest.c[1], 0.02) and near(rest.c[3], -0.06), "right hand on the grip")
	A.press() ; frame(320) ; eq(A.holding(), "elev") ; A.on_before_mouse_move(-33, 0) ; frame(200) ; ok(near(Z.get_turret(7), 0.2)) ; A.release()
	T.act("wind_right") ; frame(420) ; eq(A.holding(), "wind")
	local v = T.pose_for({ -0.1, 0, 0.3 }, "L") ; local w = T.pose_for({ -0.1, 0, 0.3 }, "R") ; eq(v[5], -w[5]) ; eq(v[4], w[4])
	T.close("key") ; frame(600) ; ok(not A.is_running()) ; finish()
end)

test("f05 turrets: the key press that opens the window does not close it again", function()
	setup() ; H.fire("on_key_press", 211) ; ok(T.is_open())
	T.close_key() ; ok(T.is_open(), "same press") ; run(240) ; T.close_key() ; ok(not T.is_open(), "next press") ; finish()
end)

test("f05 turrets: zero keys count once while the window is open", function()
	setup() ; T.open() ; local z = Z.get_zero(7)
	H.fire("on_key_press", 201) ; eq(Z.get_zero(7), z) ; T.zero(1) ; eq(Z.get_zero(7), z + 100) ; finish()
end)

test("f05 hand: number and dial stay together while sliding, also when the hand grips again", function()
	local A = with_hand() ; T.open() ; frame(900) ; A.press() ; frame(320)
	local face, opened, worst = log.turn.elev - Z.get_turret(7) * 36, 0, 0
	for _ = 1, 200 do
		A.on_before_mouse_move(-9, 0)
		local before = Z.get_turret(7) ; frame(20)
		local open = type(log.fingers) == "number" and log.fingers > zm_f05_turret_data.get([[anomaly_weapons\wpn_m98b\wpn_m98b_hud.ogf]]).elev.r * 1060 + 3
		if open then opened = opened + 1 ; eq(Z.get_turret(7), before, "no click while the hand is off the dial") end
		worst = math.max(worst, math.abs(log.turn.elev - face - Z.get_turret(7) * 36))
		ok(math.abs(tonumber(T.values().elev:match("[%d.]+")) * 36 - (log.turn.elev - face)) <= 1.9, "readout is what the dial shows")
	end
	ok(opened > 3 and Z.get_turret(7) > 2) ; ok(worst < 6, "dial never more than a click and a half behind") ; finish()
end)

test("f05 turrets: mouse wheel changes the zero in the window, and only there", function()
	setup() ; local z, f = Z.get_zero(7), { ret_value = true }
	T.on_mouse_wheel(1, f) ; eq(Z.get_zero(7), z) ; ok(f.ret_value)
	T.open() ; T.on_mouse_wheel(1, f) ; eq(Z.get_zero(7), z + 100) ; ok(not f.ret_value) ; T.on_mouse_wheel(0, f) ; eq(Z.get_zero(7), z) ; finish()
	setup({ sec = "wpn_ak74_eot" }) ; T.open() ; T.on_mouse_wheel(1, {}) ; eq(S.value(wpn), "13/20") ; finish()
end)

test("f05 turrets: text belongs to the dial used last", function()
	local A = with_hand() ; T.open() ; ok(T.by_hand() and T.used_dial() == nil) ; frame(1100) ; ok(T.used_dial() == nil)
	A.press() ; frame(320) ; eq(T.used_dial(), "elev") ; A.release() ; frame(600) ; eq(T.used_dial(), "elev")
	T.act("wind_left") ; eq(T.used_dial(), "wind") ; frame(700) ; T.zero(1) ; eq(T.used_dial(), "elev") ; finish()
end)

test("f05 turrets: dials are always on a scoped weapon and follow the setting", function()
	setup() ; run(60) ; ok(log.attached and not T.is_open()) ; local f = log.turn.elev
	Z.dial_turret(wpn, 1, 0, true) ; run(900) ; ok(math.abs(log.turn.elev - f - 36) < 0.1, "turns when a device dials")
	log.attached = false ; run(300) ; ok(log.attached, "put back when the weapon was put away and drawn")
	T.take_off() ; ok(not log.attached) ; finish()
	setup({ sec = "wpn_ak74_eot" }) ; run(300) ; ok(not log.attached, "none on a red dot") ; finish()
end)

test("core: a missing effect file is never played, shared keys are split once", function()
	setup() ; rawset(_G, "getFS", function() return { exist = function(_, _, n) return n == "blur.ppe" and {} or nil end } end)
	eq(zm_core.anim_file("gray_day.ppe"), nil) ; eq(zm_core.anim_file("deimos1.ppe", "blur.ppe"), "blur.ppe") ; rawset(_G, "getFS", nil) ; finish()
end)
