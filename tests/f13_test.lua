-- Offline tests for F13 Hearing Protection & Overpressure.
local H = H
local test, eq, ok = H.test, H.eq, H.ok

local STUBS = { "DIK_keys", "actor_menu", "game", "hit" }

local function done()
	for _, k in ipairs(STUBS) do rawset(_G, k, nil) end
	db.actor = nil
	level.add_pp_effector = nil
	level.set_pp_effector_factor = nil
	level.remove_pp_effector = nil
end

local function setup(inv)
	H.reset()
	rawset(_G, "DIK_keys", H.enum({ DIK_PERIOD = 52 }))
	rawset(_G, "hit", { explosion = 7 })
	rawset(_G, "actor_menu", { msgs = {}, set_msg = function(_, s) actor_menu.msgs[#actor_menu.msgs + 1] = s end })
	rawset(_G, "game", { translate_string = function(id) return id end })
	inv = inv or {}
	db.actor = { object = function(_, sec) return inv[sec] end }
	level.ppe = {}
	level.add_pp_effector = function(_, id) level.ppe[id] = true end
	level.set_pp_effector_factor = function(id, f) level.ppe[id] = f end
	level.remove_pp_effector = function(id) level.ppe[id] = nil end
	H.load_script("zm_core").on_game_start()
	H.load_script("zm_f13_hearing").on_game_start()
	H.fire("actor_on_first_update")
end

test("f13 unsuppressed gunfire causes ringing; earplugs and ComTacs attenuate", function()
	setup()
	local loud = { IsSilencerAttached = function() return false end, GetHitPower = function() return 1.0 end }
	local quiet = { IsSilencerAttached = function() return true end, GetHitPower = function() return 1.0 end }
	H.fire("actor_on_weapon_fired", db.actor, quiet)
	eq(zm_f13_hearing.get_trauma(), 0)
	for _ = 1, 3 do H.fire("actor_on_weapon_fired", db.actor, loud) end
	ok(zm_f13_hearing.get_trauma() >= 0.35, "trauma causes ringing")
	ok(level.ppe[99313] ~= nil, "ringing PPE active")

	setup({ zm_earplugs = true })
	ok(zm_f13_hearing.toggle_earplugs(), "earplugs inserted")
	eq(zm_f13_hearing.protection_mult(), 0.25)

	setup({ zm_comtac = true })
	eq(zm_f13_hearing.protection_mult(), 0.08)
	done()
end)

test("f13 trauma recovers over time and clears PPE", function()
	setup()
	zm_f13_hearing.add_blast(0.5, false)
	ok(level.ppe[99313] ~= nil, "ringing active")
	for _ = 1, 20 do H.clock = H.clock + 500 ; H.fire("actor_on_update") end
	ok(zm_f13_hearing.get_trauma() < 0.05, "recovered")
	eq(level.ppe[99313], nil)
	done()
end)

test("f13 wearable ComTac V toggles protection, volume levels & double-hearing Plug Mode", function()
	setup({ zm_comtac = true, zm_earplugs = true })
	ok(zm_f13_hearing.comtac_active(), "ComTac V worn by default when carried")
	eq(zm_f13_hearing.protection_mult(), 0.08)
	-- Cycling ambient gain 2 -> 3 -> 4 -> 0
	eq(zm_f13_hearing.cycle_comtac_vol(), 3)
	eq(zm_f13_hearing.get_comtac_vol(), 3)
	-- Inserting foam earplugs underneath active ComTac V activates Plug Mode (97% cut = 0.03)
	ok(zm_f13_hearing.toggle_earplugs(), "earplugs inserted")
	ok(zm_f13_hearing.is_plug_mode(), "ComTac Plug Mode active")
	eq(zm_f13_hearing.protection_mult(), 0.03)
	-- Taking off ComTac leaves earplugs at 0.25
	eq(zm_f13_hearing.toggle_comtac(), false)
	eq(zm_f13_hearing.protection_mult(), 0.25)
	eq(zm_f13_hearing.toggle_comtac(), true)
	eq(zm_f13_hearing.protection_mult(), 0.03)
	done()
end)

test("f13 reads the silencer from engine weapons through cast_Weapon()", function()
	setup()
	local function engine_wpn(silenced)
		local c = { IsSilencerAttached = function() return silenced end, GetHitPower = function() return 1.0 end }
		return { cast_Weapon = function() return c end }
	end
	H.fire("actor_on_weapon_fired", db.actor, engine_wpn(true))
	eq(zm_f13_hearing.get_trauma(), 0)
	H.fire("actor_on_weapon_fired", db.actor, engine_wpn(false))
	ok(zm_f13_hearing.get_trauma() > 0, "loud shot heard")
	done()
end)

test("f13 indoors: an upward ray set up through setters, static geometry only", function()
	setup()
	local ray, hit_m
	rawset(_G, "device", function() return { cam_pos = { x = 0, y = 2, z = 0 } } end)
	rawset(_G, "ray_pick", function(...)
		eq(select("#", ...), 0, "no constructor arguments")
		ray = {}
		for _, k in ipairs({ "position", "direction", "flags", "range", "ignore_object" }) do
			ray["set_" .. k] = function(self, x) self[k] = x end
		end
		function ray:query() return hit_m ~= nil end
		function ray:get_distance() return hit_m end
		return ray
	end)
	eq(zm_f13_hearing.is_indoors(), false)
	hit_m = 3
	eq(zm_f13_hearing.is_indoors(), true)
	eq(ray.flags, 2) ; eq(ray.range, 8) ; eq(ray.direction.y, 1)
	rawset(_G, "device", nil) ; rawset(_G, "ray_pick", nil)
	done()
end)
