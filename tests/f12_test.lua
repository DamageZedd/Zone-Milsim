-- Offline tests for F12 Tactical Mag Check & Barrel Heat.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "DIK_keys", "actor_menu", "game", "axr_main" }

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
	level.add_pp_effector = nil
	level.set_pp_effector_factor = nil
	level.remove_pp_effector = nil
end

local function setup(wpn)
	H.reset()
	rawset(_G, "DIK_keys", H.enum({ DIK_COMMA = 51 }))
	rawset(_G, "axr_main", { weapon_is_zoomed = false })
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	rawset(_G, "game", { translate_string = function(id) return id end })
	db.actor = { active_item = function() return wpn end }
	level.ppe = {}
	level.add_pp_effector = function(_, id) level.ppe[id] = true end
	level.set_pp_effector_factor = function(id, f) level.ppe[id] = f end
	level.remove_pp_effector = function(id) level.ppe[id] = nil end
	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f12_weapons").on_game_start()
	H.fire("actor_on_first_update")
end

test("f12 mag feel categories and key check", function()
	local w = { id = function() return 50 end, GetAmmoElapsed = function() return 15 end, GetAmmoMagSize = function() return 30 end }
	setup(w)
	eq(zm_f12_weapons.mag_feel_key(0, 30), "ui_st_zm_f12_mag_empty")
	eq(zm_f12_weapons.mag_feel_key(30, 30), "ui_st_zm_f12_mag_full")
	eq(zm_f12_weapons.mag_feel_key(15, 30), "ui_st_zm_f12_mag_half")
	eq(zm_f12_weapons.mag_feel_key(2, 30), "ui_st_zm_f12_mag_almost_empty")
	H.fire("on_key_press", 51)
	eq(actor_menu.msgs[#actor_menu.msgs], "ui_st_zm_f12_mag_half")
	done()
end)

test("f12 barrel heat accumulates, triggers mirage when zoomed, and cools down", function()
	local w = { id = function() return 51 end, GetAmmoElapsed = function() return 2 end, GetAmmoMagSize = function() return 30 end, IsZoomed = function() return true end }
	setup(w)
	for _ = 1, 20 do H.fire("actor_on_weapon_fired", db.actor, w) end
	ok(zm_f12_weapons.get_heat(51) >= 60, "barrel heated")
	H.clock = H.clock + 500 ; H.fire("actor_on_update")
	ok(level.ppe[99312] ~= nil, "mirage PPE active while zoomed and hot")
	H.fire("actor_on_weapon_zoom_out")
	eq(level.ppe[99312], nil)
	done()
end)

test("f12 works with engine weapons, whose functions are on cast_Weapon()", function()
	local flat = { GetAmmoElapsed = function() return 2 end, GetAmmoMagSize = function() return 30 end, IsZoomed = function() return true end }
	local w = { id = function() return 52 end, get_ammo_in_magazine = function() return 2 end, cast_Weapon = function() return flat end }
	setup(w)
	local m = zm_f12_weapons.get_mag_state()
	eq(m.elapsed, 2) ; eq(m.mag_size, 30)
	H.fire("on_key_press", 51)
	eq(actor_menu.msgs[#actor_menu.msgs], "ui_st_zm_f12_mag_almost_empty")
	done()
end)

-- engine weapon: dispersion on cast_Weapon(), kept as given
local function gun(id, disp)
	local c = { disp = disp, GetAmmoElapsed = function() return 20 end, GetAmmoMagSize = function() return 30 end }
	function c:GetFireDispersion() return self.disp end
	function c:SetFireDispersion(x) self.disp = x end
	local w = { c = c, id = function() return id end, get_ammo_in_magazine = function() return 20 end, cast_Weapon = function() return c end }
	H.objects[id] = w
	return w
end
local function near(a, b) return math.abs(a - b) < 1e-6 end
local function fire(w, n) for _ = 1, n do H.fire("actor_on_weapon_fired", db.actor, w) end end
local function cool(s) for _ = 1, s * 2 do H.clock = H.clock + 500 ; H.fire("actor_on_update") end end

test("f12 a hot barrel opens the group without a scope and closes it when it cools", function()
	setup()
	local w = gun(61, 0.004)
	db.actor.active_item = function() return w end
	fire(w, 12) ; ok(near(w.c.disp, 0.004), "42: still tight")
	fire(w, 3) ; ok(w.c.disp > 0.004 and w.c.disp < 0.0056, "52.5: a little")
	fire(w, 40) ; ok(near(w.c.disp, 0.008), "twice at 100, however many shots: " .. w.c.disp)
	cool(60)
	ok(near(w.c.disp, 0.004), "restored: " .. w.c.disp)
	done()
end)

test("f12 dispersion goes back on switch, save and disable, and is never multiplied twice", function()
	setup()
	local a, b = gun(62, 0.004), gun(63, 0.002)
	local held = a
	db.actor.active_item = function() return held end
	fire(a, 40) ; ok(near(a.c.disp, 0.008))
	held = b ; cool(0.5)
	ok(near(a.c.disp, 0.004), "put away") ; ok(near(b.c.disp, 0.002), "the other one is cold")
	held = a ; cool(0.5)
	ok(a.c.disp > 0.0075, "still hot when drawn again")
	local m = {} ; H.fire("save_state", m)
	ok(near(a.c.disp, 0.004), "saved clean")
	cool(0.5) ; ok(a.c.disp > 0.0075 and a.c.disp <= 0.008)
	zm_f12_weapons.zm_feature.on_disable()
	ok(near(a.c.disp, 0.004), "disabled")
	held = nil ; cool(0.5)
	done()
end)

test("f12 an upgrade fitted while the barrel is hot is kept", function()
	setup()
	local w = gun(64, 0.004)
	db.actor.active_item = function() return w end
	fire(w, 40)
	w.c.disp = w.c.disp - 0.001
	cool(60)
	ok(near(w.c.disp, 0.003), "base with the upgrade: " .. w.c.disp)
	done()
end)

test("f12 a braced weapon groups tighter, also when hot, and goes back at once", function()
	setup()
	local w = gun(71, 0.004) ; db.actor.active_item = function() return w end
	local on = true ; rawset(_G, "zm_f11_ballistics", { is_rested = function() return on end })
	zm_core.emit("f11_rested_changed", true) ; ok(near(w.c.disp, 0.0014), w.c.disp) ; cool(1) ; ok(near(w.c.disp, 0.0014), "once only")
	fire(w, 40) ; ok(near(w.c.disp, 0.0028), "hot: " .. w.c.disp)
	on = false ; cool(60) ; ok(near(w.c.disp, 0.004), w.c.disp)
	rawset(_G, "zm_f11_ballistics", nil) ; done()
end)
