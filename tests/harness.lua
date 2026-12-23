-- Zone Milsim offline test harness (Lua 5.1).
-- Emulates the X-Ray script loader: each gamedata/scripts/<name>.script runs in
-- its own environment table (registered as _G[name], falling back to _G), and
-- unknown globals that match a script file are loaded lazily on first access.
-- Engine/vanilla objects are minimal stubs, just enough for core + stubs.

local H = {}

-- Engine enums (DIK_keys, key_bindings) are userdata in the game, never tables.
function H.enum(t)
	local u = newproxy(true)
	local mt = getmetatable(u)
	mt.__index, mt.__newindex = t, t
	return u
end
local ROOT = (arg and arg[0] and arg[0]:match("^(.*)[/\\]tests[/\\]")) or "."
H.ROOT = ROOT
H.SCRIPT_DIR = ROOT .. "/00_Core/gamedata/scripts/"
H.TEXT_DIR = ROOT .. "/00_Core/gamedata/configs/text/eng/"

local function file_exists(p)
	local f = io.open(p, "r")
	if f then f:close() return true end
	return false
end
H.file_exists = file_exists

local loading = {}
H.loaded_names = {}
function H.load_script(name)
	local path = H.SCRIPT_DIR .. name .. ".script"
	local chunk, err = loadfile(path)
	if not chunk then error("load_script " .. name .. ": " .. tostring(err)) end
	local env = setmetatable({}, { __index = _G })
	rawset(_G, name, env)
	table.insert(H.loaded_names, name)
	setfenv(chunk, env)
	loading[name] = true
	chunk()
	loading[name] = nil
	return env
end

setmetatable(_G, { __index = function(t, k)
	if type(k) == "string" and not loading[k] and file_exists(H.SCRIPT_DIR .. k .. ".script") then
		return H.load_script(k)
	end
	return nil
end })

-- ---------------------------------------------------------------- engine stubs
function H.reset()
	H.log_lines = {}
	H.callbacks = {}
	H.clock = 0
	H.mcm_values = nil
	H.mcm_get_calls = 0
	H.objects = {}
	H.companion_squads = {}
	rawset(_G, "ui_mcm", nil)
	for _, n in ipairs(H.loaded_names) do rawset(_G, n, nil) end
	H.loaded_names = {}
end

function printf(fmt, ...)
	local ok, s = pcall(string.format, fmt, ...)
	table.insert(H.log_lines, ok and s or tostring(fmt))
end
function printe(fmt, ...) printf(fmt, ...) end
function time_global() return H.clock end
function callstack() end
function RegisterScriptCallback(name, fn)
	H.callbacks[name] = H.callbacks[name] or {}
	table.insert(H.callbacks[name], fn)
end
function UnregisterScriptCallback(name, fn)
	local l = H.callbacks[name] or {}
	for i = #l, 1, -1 do if l[i] == fn then table.remove(l, i) end end
end
function H.fire(name, ...)
	for _, fn in ipairs(H.callbacks[name] or {}) do fn(...) end
end
function H.log_has(pat)
	for _, l in ipairs(H.log_lines) do if l:find(pat) then return true end end
	return false
end

-- MCM: switchable. H.set_mcm(nil) removes ui_mcm entirely.
H.mcm_stub = {
	get = function(path)
		H.mcm_get_calls = H.mcm_get_calls + 1
		return H.mcm_values and H.mcm_values[path]
	end,
}
function H.set_mcm(values)
	H.mcm_values = values
	rawset(_G, "ui_mcm", values and H.mcm_stub or nil)
end

-- Objects
function H.make_npc(id, opts)
	opts = opts or {}
	local o = { _id = id, _alive = opts.alive ~= false, _info = opts.info or {},
		_bones = opts.bones or {}, _wounded = opts.wounded }
	function o:id() return self._id end
	function o:alive() return self._alive end
	function o:has_info(s) return self._info[s] == true end
	function o:bone_name(b) return self._bones[b] end
	function o:position() return opts.pos or { x = 0, y = 0, z = 0 } end
	H.objects[id] = o
	return o
end

level = { object_by_id = function(id) return H.objects[id] end }
db = { actor = nil, storage = {} }
function alife()
	return { object = function(_, id) return H.objects[id] end }
end

axr_companions = setmetatable({}, { __index = function(_, k)
	if k == "companion_squads" then return H.companion_squads end
end })
function H.add_companion_squad(squad_id, member_ids)
	local squad = { id = squad_id }
	function squad:squad_members()
		local i = 0
		return function()
			i = i + 1
			if member_ids[i] then return { id = member_ids[i] } end
		end
	end
	H.companion_squads[squad_id] = squad
end

xr_wounded = { is_wounded = function(npc) return npc._wounded == true end }

-- ---------------------------------------------------------------- tiny runner
H.results = { pass = 0, fail = 0 }
function H.test(name, fn)
	H.reset()
	local ok, err = pcall(fn)
	if ok then
		H.results.pass = H.results.pass + 1
		print("PASS " .. name)
	else
		H.results.fail = H.results.fail + 1
		print("FAIL " .. name .. "\n     " .. tostring(err))
	end
end
function H.eq(a, b, msg)
	if a ~= b then
		error((msg or "eq") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2)
	end
end
function H.ok(v, msg) if not v then error(msg or "expected truthy", 2) end end

H.reset()
return H
