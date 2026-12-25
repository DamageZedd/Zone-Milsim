-- Boot Camp: lessons are played through with a stand-in for the game.
local H = H
local T = { test = H.test }
do
	local C = H.load_script("zm_bootcamp_course")
	local function world() _G.zm_bootcamp = { PAPERS = { { 100, -47.5, 1.31 } }, POPUPS = { { 300, 0, 0.57 }, { 600, 50, 0.7 } } }
	_G.zm_bootcamp_range = { get = function(id) return id == 77 and {} or nil end, mover_middle = function(d) if d == 150 then return 1.0, -8 end end } end
	world()
	local at, item, aim, dial, now, best, given, wants = { 0, 0 }, nil, false, { 0, 0 }, 0, {}, {}, nil
	local gun = { section = function() return "wpn_m24" end, id = function() return 5 end }
	local E = C.E
	E.now = function() return now end ; E.gt = function(id) return ({ hit = "hit %d %s", x_report = "%d", impact = "%s", drill_dials = "%s", drill_long = "%d %d %d", record = "rec %.1f", result = "res %.1f %.1f", best = "%.1f", wanted = "%.1f %s", wrong_range = "%d" })[id] or id end
	E.me = function() return at[1], at[2] end ; E.use_key = function() return "F" end ; E.key = function() return "K" end ; E.bind = E.key
	E.weapon = function() return item end ; E.aiming = function() return aim end ; E.dials = function() return dial[1], dial[2] end ; E.clear_dials = function() dial = { 0, 0 } end
	E.exists = function() return true end ; E.has = function(s) return given[s] end ; E.give = function(s) given[s] = true end ; E.first_ammo = function() return "ammo" end ; E.rounds = function() return 0 end
	E.only = function(w) wants = w or "all" end ; E.busy = function() return false end ; E.best = function(id) return best[id] end ; E.save_best = function(id, s) best[id] = s end
	E.random = function(a) return a end
	local reach = 634 ; E.reach = function() return reach end
	-- people: a stand-in partner who joins at once, foes that are only counted
	local W = { mate = nil, at = { 0, 0 }, foes = 0, plugs = false, headset = false, tidy = 0, miss = 0, pressure = 0, down = false, left = 30000, moved = nil }
	E.partner = function(x, z) W.mate = W.mate or 9 ; W.at = { x, z } return W.mate end ; E.mate = function() return W.mate end ; E.place = function() return W.at[1], W.at[2] end
	E.move = function(_, x, z) W.at = { x, z } end ; E.stay = function() end ; E.foe = function() W.foes = W.foes + 1 end ; E.foes = function() return W.foes end ; E.let_go = function() end ; E.watch = function() end ; E.training = function(on) W.training = on end
	E.near_miss = function() W.miss = W.miss + 1 end ; E.pressure = function() return W.pressure end ; E.crossing = function() return W.crossing end ; E.lead = function() return -1.4 end ; E.load = function() end
	E.plugs = function() return W.plugs end ; E.headset = function() return W.headset end ; E.quiet = function() W.plugs, W.headset = false, false end ; E.hurt = function(id, limb, what) W.hurt = id .. limb .. what end
	E.drop = function(id) W.dropped = id end ; E.down = function(on) W.down = on end ; E.is_down = function() return W.down end ; E.time_left = function() return W.left end ; E.heal = function() end ; E.injured = function() return W.injured end
	E.night = function(on) W.night = on end ; E.hold_fire = function() W.calm = true end ; E.night_vision = function() return W.eyes end ; E.looks_at = function(id) return W.looks == id end ; E.heat = function() return W.heat or 0 end
	E.mission = function() return W.mission end ; E.end_mission = function() W.mission = nil end ; E.smoke_up = function() return W.smoke end ; E.seen_by_foe = function() return W.seen end
	E.pulse = function() return 160 end
	E.tidy = function() W.night = false ; W.tidy = W.tidy + 1 ; W.mate, W.foes = nil, 0 end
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
	local function begin(id) C.stop() ; at = { 500, 500 } ; go(9000) ; near(id) ; assert(C.use(), id) ; assert(C.current(), id) end
	local function on_step(n, why) assert(C.current() and C.current().i == n, (why or "") .. ": step " .. tostring(C.current() and C.current().i) .. ", wanted " .. n) end
	T.test("camp: spotter lesson: call, correction, truing", function()
		item = gun ; begin("spotter") ; go(1800) ; on_step(2) ; C.event("f11_splash", {}) ; go(1800) ; on_step(3) ; C.event("camp_hit", { dist = 400, zone = "torso" }) ; go(1800) ; on_step(4)
		C.event("f11_weapon_trued") ; go(1800) ; on_step(5) ; for _, d in ipairs({ 400, 400, 500, 600 }) do C.event("camp_hit", { dist = d, zone = "torso" }) end ; go(2000)
		assert(best.spotter and C.current() == nil) ; assert(W.tidy > 0 and W.mate == nil, "the soldier goes home")
	end)
	T.test("camp: moving targets need a measured speed, then hits", function()
		W.crossing = nil ; begin("movers") ; go(1800) ; on_step(1) ; W.crossing = 0 ; go(300) ; on_step(1, "a standing target is no speed") ; W.crossing = 1.4 ; go(1800) ; go(1800) ; on_step(3)
		assert(text():find("lead"), text()) ; C.event("camp_hit", { dist = 150, zone = "torso" }) ; go(1800) ; on_step(4) ; assert(wants({ dist = 250 }) and not wants({ dist = 300 }))
		local y, z = C.middle(150, -7.5, nil) ; assert(y == 1.0 and z == -8, "the mover is measured where it is") ; C.stop()
	end)
	T.test("camp: squad lane: nobody is harmed, hits cost time", function()
		begin("squad") ; assert(W.training) ; go(1800) ; on_step(2) ; assert(W.foes == 1) ; W.foes = 0 ; go(200) ; assert(W.foes == 1, "a new man when the first is out") ; C.event("contact_spotted", {}) ; go(1800)
		on_step(3) ; C.event("f07_suppress_order", { count = 0 }) ; go(200) ; assert(not C.current().passed, "nobody heard it") ; C.event("f07_suppress_order", { count = 1 }) ; go(1800) ; on_step(4)
		go(500) ; assert(W.miss > 0, "rounds pass by") ; W.pressure = 1 ; C.event("suppressed", 1) ; go(500) ; assert(not C.current().passed) ; W.pressure = 0 ; go(1800) ; on_step(5) ; assert(W.foes == 2)
		at = { -128, -46 } ; go(500) ; assert(not C.current().passed, "the order comes first") ; C.event("camp_tag", "partner", true) ; C.event("camp_tag", "you", false) ; C.event("camp_tag", "foe", true)
		assert(C.current().ctx.penalty == 13) ; C.event("f07_suppress_order", { count = 1 }) ; go(2000) ; assert(best.squad and best.squad > 13, tostring(best.squad))
	end)
	T.test("camp: kill house picks five foes and two friends", function()
		local all = {} ; for i = 1, 9 do all[i] = { dist = "house" } end ; for i = 10, 13 do all[i] = { dist = "house", kind = "friend" } end ; all[14] = { dist = 300 }
		local keep, up = E.only, {} ; E.only = function(w) up = {} ; for _, t in ipairs(all) do if w and w(t) then up[#up + 1] = t end end end
		W.headset = false ; begin("house") ; item = { section = function() return C.current().ctx.rifle end, id = function() return 6 end } ; go(1800) ; on_step(2) ; W.headset = true ; go(1800) ; C.event("f12_mag_checked") ; go(1800) ; on_step(4)
		local f = 0 ; for _, t in ipairs(up) do assert(t.dist == "house") ; f = f + (t.kind == "friend" and 1 or 0) end ; assert(#up == 7 and f == 2, #up .. " up, friends " .. f)
		C.event("camp_hit", { dist = "house", zone = "torso", friend = true }) ; assert(C.current().ctx.penalty == 5 and C.current().ctx.n == 0)
		for _ = 1, 5 do C.event("camp_hit", { dist = "house", zone = "torso" }) end ; go(2000) ; assert(best.house and best.house >= 5) ; E.only = keep
	end)
	T.test("camp: aid post: own wounds, casualty into cover, medic, drill", function()
		begin("aid") ; assert(W.hurt == "0leftlegbleed") ; C.event("limb_treated", 9, "leftleg", "bandage") ; go(200) ; assert(not C.current().passed, "somebody else's leg") ; C.event("limb_treated", 0, "leftleg", "bandage") ; go(1800)
		on_step(2) ; C.event("limb_treated", 0, "rightleg", "bandage") ; go(200) ; assert(not C.current().passed) ; C.event("limb_treated", 0, "rightleg", "splint") ; go(1800) ; on_step(3) ; go(200) ; assert(W.dropped == 9)
		C.event("npc_died", 9) ; W.mate = nil ; W.dropped = nil ; go(300) ; assert(W.dropped == 9 and C.current().ctx.lies == 9, "another casualty when he dies") ; go(500) ; on_step(3)
		W.at = { -34, -30 } ; go(1800) ; on_step(4) ; C.event("npc_revived", 9) ; go(1800) ; on_step(5) ; go(200) ; assert(W.down, "now it is you")
		W.left = 3000 ; go(4000) ; assert(C.current().ctx.say == "again" and W.left == 3000, "nobody dies in a lesson") ; W.left = 60000 ; go(300) ; C.event("f03_revived", 9, 0) ; W.down, W.injured = false, true ; go(1800) ; go(500) ; on_step(6) ; W.injured = false ; go(1800) ; on_step(7)
		go(200) ; assert(W.at[1] > -29, "in the open") ; C.event("npc_revived", 9) ; go(200) ; assert(not C.current().passed, "cover comes first") ; go(300) ; W.at = { -34, -30 } ; go(300) ; C.event("npc_revived", 9) ; go(2000) ; assert(best.aid, tostring(C.current() and C.current().i))
	end)
	T.test("camp: eyes and ears: the orders follow what you wear", function()
		item = gun ; begin("senses") ; go(1800) ; on_step(2) ; C.event("f12_mag_checked") ; go(1800) ; W.plugs = true ; go(1800) ; W.headset = true ; go(1800) ; on_step(5) ; C.event("f13_comtac_vol_changed", 2) ; go(1800) ; on_step(6)
		go(1800) ; on_step(6) ; item = { section = function() return "wpn_ak74u" end, id = function() return 6 end } ; W.heat = 60 ; go(1800) ; on_step(6) ; W.heat = 84 ; go(1800) ; on_step(7)
		go(1800) ; on_step(7) ; W.heat = 44 ; go(1800) ; on_step(8) ; item = gun
		for _ = 1, 6 do
			local o = C.current().ctx.order
			if o == "plugs_in" then assert(not W.plugs) ; W.plugs = true elseif o == "plugs_out" then assert(W.plugs) ; W.plugs = false elseif o == "headset_on" then W.headset = true elseif o == "headset_off" then W.headset = false else C.event("f12_mag_checked") end
			go(100)
		end
		go(2000) ; assert(best.senses)
	end)
	T.test("camp: night lesson: strobe seen, three foes marked, a hit on the comrade costs time", function()
		W.foes = 0 ; begin("night") ; go(1800) ; on_step(1) ; assert(W.night == true and W.training == true) ; assert(given.device_torch_nv_2 and given.batteries_dead, "goggles and a spare battery")
		W.eyes = true ; go(1800) ; on_step(2) ; W.looks = 9 ; go(2000) ; on_step(2) ; W.looks = nil ; go(300) ; W.looks = 9 ; go(2400) ; on_step(2) ; go(2000) ; on_step(3)
		go(500) ; assert(W.foes == 3, "three foes, but " .. W.foes)
		C.event("camp_tag", "foe", false) ; assert(C.current().ctx.n == 0, "marked by somebody else")
		C.event("camp_tag", "partner", true) ; assert(C.current().ctx.penalty == 10)
		for _ = 1, 3 do C.event("camp_tag", "foe", true) ; W.foes = W.foes - 1 end ; go(200) ; assert(W.foes == 0, "no foe too many: " .. W.foes)
		go(2000) ; assert(best.night and best.night > 10, tostring(best.night)) ; assert(W.night == false, "day again") ; W.eyes = nil
	end)
	T.test("camp: fire and smoke: lase, call, correct, effect, hide, drill", function()
		W.foes = 0 ; begin("fires") ; assert(given.zm_f07_radio and given.zm_f06_lrf_pro and given.grenade_smoke) ; C.event("vector21_lased", { slant_m = 401 }) ; go(1800) ; on_step(2) ; W.mission = true ; go(1800) ; on_step(3)
		C.event("f14_corrected", 40, 0) ; go(1800) ; on_step(4) ; C.event("camp_hit", { dist = 400, zone = "torso", blast = true }) ; go(500) ; on_step(4) ; C.event("f14_done") ; go(1800) ; on_step(5)
		assert(W.foes == 1 and W.training) ; W.smoke, W.seen = true, true ; go(3000) ; on_step(5) ; W.seen = false ; go(3900) ; on_step(6)
		C.event("camp_hit", { dist = 300, zone = "torso" }) ; assert(C.current().ctx.n == 0, "a bullet does not count") ; for _ = 1, 2 do C.event("camp_hit", { dist = 300, zone = "torso", blast = true }) end ; go(2000) ; assert(best.fires) ; W.smoke = nil
	end)
	T.test("camp: final exercise: one clock, penalties add up, a report of the parts", function()
		W.foes, best.final = 0, nil ; begin("final") ; go(1000) ; on_step(1) ; assert(W.night and W.calm) ; W.eyes = true ; go(500) ; on_step(1) ; at = { -91, -46 } ; go(1800) ; on_step(2) ; go(200)
		C.event("camp_tag", "partner", true) ; for _ = 1, 3 do C.event("camp_tag", "foe", true) ; W.foes = W.foes - 1 end ; go(1700) ; on_step(3) ; assert(C.current().ctx.penalty == 10, "kept") ; assert(W.night == false, "dawn")
		go(300) ; W.at = { -34, -30 } ; go(200) ; C.event("npc_revived", 9) ; go(1800) ; on_step(4) ; C.event("camp_hit", { dist = 500, zone = "head" }) ; go(1800) ; on_step(5)
		for _ = 1, 2 do C.event("camp_hit", { dist = 400, zone = "torso", blast = true }) end ; go(1800) ; on_step(6) ; at = { -176, 1 } ; go(1800) ; assert(C.current() == nil and best.final > 20, tostring(best.final))
		local f = C.frame() ; assert(#f.lines == 4, #f.lines) ; W.eyes = nil
	end)
	T.test("camp: obstacle course: gates in order, then the plates", function()
		begin("course") ; item = { section = function() return C.current().ctx.rifle end, id = function() return 6 end } ; go(500) ; on_step(1) ; at = { -89, -116 } ; go(1800) ; on_step(2)
		at = { -92, -101.5 } ; go(300) ; assert(C.current().ctx.n == 0, "a gate left out") ; C.event("camp_hit", { dist = "course", zone = "torso" }) ; assert(C.current().ctx.n == 0, "run first")
		for _, g in ipairs({ { -92, -110 }, { -92, -101.5 }, { -89.3, -95 }, { -92, -88.5 }, { -84.5, -85 }, { -84, -77 } }) do at = g ; go(200) end ; assert(C.current().ctx.n == 6, C.current().ctx.n)
		for _ = 1, 3 do C.event("camp_hit", { dist = "course", zone = "torso" }) end ; go(2000) ; assert(best.course)
		at = { 500, 500 } ; go(9000) ; at = { -76, 34 } ; go(200) ; assert(#C.frame().lines == 9 and C.frame().title == "st_times", "times by the flag") ; at = { 500, 500 } ; go(200) ; assert(C.frame() == nil)
	end)
	T.test("camp: map and compass: two lines, a cross, three places", function()
		local marks = {} ; E.marks = function() return marks end ; E.wipe_marks = function() marks = {} end ; E.grid = function(x, z) return x .. " " .. z end ; E.has_map = function() return true end
		begin("map") ; at = { -46, 12 } ; marks[1] = { k = "line", x = -20, z = 30 } ; go(500) ; on_step(1) ; marks[2] = { k = "line", x = -105, z = 95 } ; go(1800) ; on_step(2) ; go(1800) ; on_step(3)
		marks[3] = { k = "cross", x = -90, z = 12 } ; go(1800) ; on_step(3) ; marks[4] = { k = "cross", x = -50, z = 8 } ; go(1800) ; on_step(4)
		for i = 1, 3 do at = C.current().ctx.way[i] ; go(200) end ; go(2000) ; assert(best.map) ; at = { 500, 500 } ; go(9000)
	end)
	T.test("camp: mission orders: read, rally point, target, smoke, then there and back", function()
		local job, rally ; E.on_feature = function() return true end ; E.has_map = function() return true end ; E.wipe_marks = function() end ; E.job = function(j) job = j end ; E.rally = function() if rally then return rally[1], rally[2] end end
		begin("orders") ; assert(job and job.who.bandit == 4) ; go(500) ; on_step(1) ; C.event("f24_read", "zm_camp") ; go(1800) ; on_step(2) ; rally = { 100, 22 } ; go(1800) ; on_step(2) ; rally = { -48, 24 } ; go(1800) ; on_step(3) ; at = { job.x, job.z } ; go(1800) ; on_step(4) ; assert(job.fight)
		C.event("f24_fall_back") ; go(1800) ; on_step(5) ; local first = job ; assert(not job.fight) ; at = { job.x, job.z } ; go(300) ; at = { -48, 24 } ; go(2000) ; assert(best.orders) ; at = { 500, 500 } ; go(9000)
	end)
	T.test("camp: vest and pack: from the vest, from the pack, the pistol, the lull, ten hits", function()
		local packed, on ; E.pouches = function(o) on = o end ; E.pack = function(n) packed = n return true end ; E.packed = function() return packed, 180 end ; E.idle = function() return true end
		local r = { section = function() return "wpn_ak74u" end, id = function() return 6 end } ; local p = { section = function() return "wpn_pm" end, id = function() return 7 end }
		item = nil ; begin("vest") ; assert(on) ; go(500) ; on_step(1) ; item = r ; go(1800) ; on_step(2) ; assert(packed == 60) ; C.event("f25_loaded", 30, 30) ; go(1800) ; on_step(3) ; assert(packed == 0) ; C.event("f25_dig", 60) ; go(300) ; C.event("f25_dug", 60) ; go(1800) ; on_step(4)
		C.event("f25_dig", 60) ; C.event("f25_dug", 60) ; go(300) ; on_step(4) ; C.event("f25_dig", 60) ; item = p ; go(1800) ; on_step(5) ; item = r ; go(300) ; assert(packed == 120) ; packed = 180 ; go(1800) ; on_step(6) ; go(200) ; assert(packed == 15)
		for _ = 1, 10 do C.event("camp_hit", { dist = 100, zone = "chest" }) end ; go(2000) ; assert(best.vest) ; at = { 500, 500 } ; go(9000)
	end)
	T.test("camp: prisoners: dress, ask, take along, hand over; a dead one is replaced", function()
		local n, dead, gone = 0, false, 0 ; E.jail = function() end ; E.wounded = function() n = n + 1 dead = false return 40 + n end ; E.lives = function() return not dead end ; E.takes_leave = function() gone = gone + 1 end
		begin("prisoner") ; go(300) ; assert(n == 1) ; go(4000) ; dead = true ; go(300) ; assert(n == 2, "another one") ; C.event("f26_aided", 41) ; go(300) ; on_step(1)
		for i, e in ipairs({ "f26_aided", "f26_asked", "f26_taken", "f26_handed" }) do on_step(i) ; C.event(e, 42) ; go(1800) end ; on_step(5) ; assert(gone == 1 and n == 3) ; C.event("f26_handed", 43) ; go(2000) ; assert(best.prisoner) ; at = { 500, 500 } ; go(9000)
	end)
	T.test("camp: every event a lesson waits for reaches it", function()
		local on = {} ; local real = zm_core.on ; zm_core.on = function(n) on[n] = true end ; local ok1, err = pcall(C.begin) ; zm_core.on = real ; assert(ok1, err)
		for _, s in ipairs(C.STATIONS) do for _, q in ipairs(s.steps) do for n in pairs(q.on or {}) do assert(n == "shot" or on[n], s.id .. " waits for " .. n) end end end ; assert(on.f26_taken and on.f25_dug and on.f24_read)
	end)
	T.test("camp: a lesson out of the menu: noted outside, begun at its board inside", function()
		local M = H.load_script("zm_bootcamp_menu") ; local C = H.load_script("zm_bootcamp_course") ; local kept, went, cmd = nil, nil, {}
		M.E.next = function(id) if id then kept = id return end id = kept kept = nil return id end ; M.E.exec = function(c) cmd[#cmd + 1] = c end ; M.E.in_camp = function() return false end ; M.E.in_game = function() return false end ; M.E.back = function() end ; M.E.exists = function() return true end ; M.E.unpause = function() end
		assert(M.lesson("range")) ; assert(kept == "range") ; M.E.in_camp = function() return true end ; local E = C.E ; E.busy = function() return false end ; E.me = function() return 0, 0 end ; E.now = function() return 0 end ; E.only = function() end ; E.tidy = function() end ; E.best = function() return nil end ; E.gt = function(id) return id end ; E.bring = function(x, z) went = { x, z } end
		rawset(_G, "zm_bootcamp_course", C) ; assert(M.lesson("range")) ; assert(cmd[#cmd] == "main_menu off") ; local st = C.station("range") ; local real = st.gear ; st.gear = function() return true end ; st.steps[1].start = nil ; C.tick(1000) ; assert(went[1] == st.x + 1.2) ; assert(not C.current()) ; C.tick(3000) ; assert(C.current().st.id == "range") ; C.stop() ; st.gear = real
		assert(not C.go("nonsense")) ; local l = C.lessons() ; assert(#l == 17) ; rawset(_G, "zm_bootcamp_course", nil) ; rawset(_G, "zm_bootcamp_menu", nil)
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
