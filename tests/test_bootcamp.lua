-- Boot Camp: lessons are played through with a stand-in for the game.
local H = H
local T = { test = H.test }
do
	local C = H.load_script("zm_bootcamp_course")
	local function world() _G.zm_bootcamp = { PAPERS = { { 100, -47.5, 1.31 } }, POPUPS = { { 300, 0, 0.57 }, { 600, 50, 0.7 } } }
	_G.zm_bootcamp_range = { get = function(id) return id == 77 and {} or nil end } end
	world()
	local at, item, aim, dial, now, best, given, wants = { 0, 0 }, nil, false, { 0, 0 }, 0, {}, {}, nil
	local gun = { section = function() return "wpn_m24" end, id = function() return 5 end }
	local E = C.E
	E.now = function() return now end ; E.gt = function(id) return ({ hit = "hit %d %s", impact = "%s", drill_dials = "%s", drill_long = "%d %d %d", record = "rec %.1f", result = "res %.1f %.1f", best = "%.1f", wanted = "%.1f %s", wrong_range = "%d" })[id] or id end
	E.me = function() return at[1], at[2] end ; E.use_key = function() return "F" end ; E.key = function() return "K" end ; E.bind = E.key
	E.weapon = function() return item end ; E.aiming = function() return aim end ; E.dials = function() return dial[1], dial[2] end ; E.clear_dials = function() dial = { 0, 0 } end
	E.exists = function() return true end ; E.has = function(s) return given[s] end ; E.give = function(s) given[s] = true end ; E.first_ammo = function() return "ammo" end ; E.rounds = function() return 0 end
	E.only = function(w) wants = w or "all" end ; E.busy = function() return false end ; E.best = function(id) return best[id] end ; E.save_best = function(id, s) best[id] = s end
	E.random = function(a) return a end
	local reach = 634 ; E.reach = function() return reach end
	local function go(ms) for _ = 1, ms / 100 do now = now + 100 ; C.tick(now) end end
	local function near(id) local s = C.station(id) ; at = { s.x, s.z } ; go(1000) end
	local function text() local f = C.frame() return f and (f.title .. "|" .. table.concat(f.lines, "|")) or "" end

	T.test("camp: every text of the lessons exists", function()
		local f = assert(io.open(H.TEXT_DIR .. "ui_st_zm_camp.xml", "rb")) ; local xml = f:read("*a") ; f:close()
		for _, s in ipairs(C.STATIONS) do
			for _, id in ipairs({ "st_" .. s.id, "about_" .. s.id }) do assert(xml:find('"ui_st_zm_camp_' .. id .. '"', 1, true), id) end
			for _, st in ipairs(s.steps) do assert(xml:find('"ui_st_zm_camp_' .. st.text .. '"', 1, true), st.text) end
			assert(s.steps[#s.steps].drill, "last step is the drill")
		end
	end)
	T.test("camp: the use key belongs to the game away from a board", function()
		at = { 500, 500 } ; go(100) ; assert(C.use() == false) ; assert(C.frame() == nil)
	end)
	T.test("camp: scope lesson from start to best time", function()
		near("scopes") ; assert(text():find("%[F%] begin"), text())
		assert(C.use()) ; assert(C.use() and C.current(), "one press, reported twice") ; assert(given.wpn_m24 and given.ammo, "gear")
		go(200) ; assert(C.current().i == 1) ; item = gun ; go(1800) ; assert(C.current().i == 2, "aim")
		aim = true ; go(1800) ; dial = { 1.4, 0 } ; go(1800) ; assert(C.current().i == 4, "left, but step " .. C.current().i .. " n " .. tostring(C.current().passed) .. " now " .. now)
		dial = { 1.4, 0.6 } ; go(500) ; assert(C.current().i == 4, "right is not left") ; dial = { 1.4, -0.6 } ; go(1800)
		dial = { 0, 0 } ; go(1800) ; assert(C.current().i == 6, "drill")
		for _ = 1, 3 do go(1000) ; local c = C.current().ctx ; dial = { c.e, c.w } ; go(100) end
		go(2000) ; assert(C.current() == nil and best.scopes, "finished") ; assert(text():find("rec"), text()) ; assert(wants == "all", "range is free again")
	end)
	T.test("camp: range lesson measures a miss in mil and counts hits", function()
		at = { 500, 500 } ; go(9000) ; near("range") ; C.use() ; go(1800) ; assert(C.current().i == 2)
		C.event("shot", { dist = 100, x = 0.3, y = -0.2 }) ; assert(C.current().ctx.n == 0) ; assert(C.current().ctx.say == "2.0 low, 3.0 right", C.current().ctx.say)
		for _ = 1, 3 do C.event("shot", { dist = 100, x = 0.05, y = 0 }) end ; go(1800) ; assert(C.current().i == 3, "300 m")
		C.event("camp_hit", { dist = 200, zone = "torso" }) ; assert(C.current().ctx.n == 0, "wrong distance")
		C.event("camp_hit", { dist = 300, zone = "torso" }) ; C.event("camp_hit", { dist = 300, zone = "head" }) ; go(1800) ; assert(C.current().i == 4)
		C.use() ; assert(C.current() == nil, "the key stops the lesson")
	end)
	T.test("camp: a bullet is measured where it crosses the target's row", function()
		world() ; H.set_mcm({}) ; H.load_script("zm_core").on_game_start() ; local cb = {} ; local real = _G.RegisterScriptCallback
		_G.RegisterScriptCallback = function(n, f) cb[n] = cb[n] or f end ; _G.zm_bootcamp_ui = { reset = function() end, show = function() end }
		C.begin() ; _G.RegisterScriptCallback = real
		near("range") ; C.use() ; go(1800) ; for _ = 1, 3 do C.event("shot", { dist = 100, x = 0, y = 0 }) end ; go(1800)
		local function fly(id, a, b, target) cb.bullet_on_update({ parent_id = 0, bullet_id = id, position = a }) ; cb.bullet_on_impact({ parent_id = 0, bullet_id = id, position = b, target_id = target or 65535 }) end
		fly(1, { x = 290, y = 1.0, z = 0.3 }, { x = 310, y = 0.86, z = 0.3 }) ; assert(C.current().ctx.say == "1.0 low, 1.0 left", tostring(C.current().ctx.say))
		fly(2, { x = 200, y = 1.0, z = 0 }, { x = 250, y = 0, z = 0 }) ; assert(C.current().ctx.say == "short", tostring(C.current().ctx.say))
		C.stop()
	end)
	T.test("camp: long drill wants each distance once", function()
		near("devices") ; C.use() ; assert(given.zm_kestrel and given.zm_f06_lrf_pro)
		C.event("vector21_lased", { slant_m = 400 }) ; go(100) ; assert(not C.current().passed) ; C.event("vector21_lased", { slant_m = 602 }) ; go(1800) ; go(1800) ; assert(C.current().i == 3, C.current().i)
		E.wind_is_fresh = function() return true end ; E.needed = function() return 3.24, 0.41 end ; go(1800) ; assert(C.current().i == 4) ; dial = { 3.2, 0.4 } ; go(1800)
		C.event("camp_hit", { dist = 600, zone = "torso" }) ; go(1800) ; assert(C.current().i == 6)
		assert(text():find("400 500 600", 1, true), text())
		for _ = 1, 3 do C.event("camp_hit", { dist = 400, zone = "torso" }) end ; go(100) ; assert(not C.current().passed, "400 only once") ; C.event("camp_hit", { dist = 1000, zone = "torso" }) ; go(100) ; assert(not C.current().passed)
		C.event("camp_hit", { dist = 500, zone = "torso" }) ; C.event("camp_hit", { dist = 600, zone = "torso" }) ; go(2000) ; assert(best.devices)
		reach = 2100 ; at = { 500, 500 } ; go(9000) ; near("devices") ; C.use() ; local c = C.current() ; c.st.steps[6].start(c.ctx) ; assert(table.concat(c.ctx.far, " ") == "800 900 1000", table.concat(c.ctx.far, " ")) ; C.stop()
	end)
	T.test("camp: way in saves first, way back disconnects first", function()
		local M = H.load_script("zm_bootcamp_menu") ; local E, cmd, back, files = M.E, {}, nil, { ["zm_bootcamp\\level"] = true, ["zm_camp\\zm_bootcamp.spawn"] = true }
		local game, camp, live = true, false, true
		E.exec = function(c) cmd[#cmd + 1] = c end ; E.in_game = function() return game end ; E.in_camp = function() return camp end ; E.alive = function() return live end
		E.exists = function(_, n) return files[n] == true end ; E.back = function(n) if n == nil then return back end back = n end ; E.last_save = function() return "mine" end ; E.unpause = function() end
		local function did() local s = table.concat(cmd, ";") cmd = {} return s end
		E.loaded = function() return game end
		local function menu_up() game, camp = false, false ; for _ = 1, 40 do M.menu_frame() end local t = did() return t ~= "" and t end      -- after the disconnect
		assert(M.enter()) ; local s = did() ; assert(s == "save zone milsim - before boot camp;disconnect", s) ; assert(back == true)
		for _ = 1, 40 do M.menu_frame() end assert(did() == "", "not while the game still runs") ; s = menu_up() ; assert(s == "main_menu off;start server(zm_camp\\zm_bootcamp/single/alife/new) client(localhost)", s) ; assert(not menu_up(), "only once")
		game, camp = true, true ; assert(not M.enter()) ; files["zone milsim - before boot camp.scop"] = true ; files["mine.scop"], files["Old One.scop"] = true, true
		M.leave() ; assert(did() == "disconnect") ; s = menu_up() ; assert(s:find("start server(zone milsim - before boot camp/single/alife/load)", 1, true), s)
		game, camp = true, true ; assert(M.guard("save player - autosave") == nil) ; assert(M.guard("hud_draw on") == true) ; assert(did() == "")
		assert(M.guard("load Old One") == false and did() == "disconnect") ; assert(menu_up():find("start server(Old One/", 1, true))
		game, camp = true, true ; assert(M.guard("load_last_save") == false and did() == "disconnect") ; assert(menu_up():find("start server(mine/", 1, true))
		assert(M.enter()) ; s = menu_up() ; assert(not s:find("save ", 1, true) and not s:find("disconnect") and s:find("zm_bootcamp/single/alife/new", 1, true), s) ; assert(back == false)
		game, camp = true, true ; M.leave() ; assert(did() == "disconnect") ; assert(not menu_up(), "no game to go back to: main menu")
		files["zm_camp\\zm_bootcamp.spawn"] = nil ; assert(not M.enter(), "camp not installed") ; assert(did() == "")
	end)
end
