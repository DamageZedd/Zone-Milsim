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
