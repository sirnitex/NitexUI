-- Nitex Essentials: module registry and lifecycle.
-- A module/submodule only runs while enabled: OnEnable registers its events/frames,
-- OnDisable must unregister/hide everything. Settings are read through NE.db on every
-- use (never cache the table; profile switches replace it).
local _, NE = ...

local pairs, ipairs, type, sort, setmetatable, assert = pairs, ipairs, type, table.sort, setmetatable, assert

NE.modules = {}
local byKey = {}

local Module = {}
Module.__index = Module

-- info: name, desc, order, core (core = always-on page with no runtime, no toggle),
-- defaults (module-wide settings shared by its submodules; "enabled" and "sub" are reserved)
function NE:NewModule(key, info)
	assert(not byKey[key], "Nitex: duplicate module " .. key)
	info = info or {}
	local m = setmetatable({
		key = key,
		name = info.name or key,
		desc = info.desc,
		order = info.order or 100,
		core = info.core,
		subs = {},
		active = false,
	}, Module)
	byKey[key] = m
	self.modules[#self.modules + 1] = m
	if not m.core then
		local def = info.defaults and NE.DeepCopy(info.defaults) or {}
		def.enabled = false
		def.sub = {}
		self.defaults.modules[key] = def
	end
	return m
end

-- info: name, desc, defaults (extra settings; "enabled" is always false by default)
function Module:NewSub(key, info)
	assert(not self.core, "Nitex: core modules have no submodules")
	info = info or {}
	local s = { key = key, name = info.name or key, desc = info.desc, parent = self, active = false }
	self.subs[#self.subs + 1] = s
	local def = info.defaults and NE.DeepCopy(info.defaults) or {}
	def.enabled = false
	NE.defaults.modules[self.key].sub[key] = def
	return s
end

function NE:GetModule(key)
	return byKey[key]
end

-- Calls OnEnable/OnDisable only on a real state change.
local function SetActive(obj, want)
	if obj.active == want then return end
	obj.active = want
	local fn = want and obj.OnEnable or obj.OnDisable
	if fn then fn(obj) end
end

function NE:RefreshModule(m)
	if m.core then return end
	local db = self.db.modules[m.key]
	if not db.enabled then
		for i = #m.subs, 1, -1 do
			SetActive(m.subs[i], false)
		end
		SetActive(m, false)
		return
	end
	SetActive(m, true)
	for _, s in ipairs(m.subs) do
		SetActive(s, db.sub[s.key].enabled == true)
	end
end

function NE:RefreshAllModules()
	for _, m in ipairs(self.modules) do
		self:RefreshModule(m)
	end
end

function NE:InitModules()
	sort(self.modules, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return a.name < b.name
	end)
	self:RefreshAllModules()
end

function NE:SetModuleEnabled(key, on)
	local m = byKey[key]
	if not m or m.core then return end
	self.db.modules[key].enabled = on and true or false
	self:RefreshModule(m)
	self:Fire("MODULE_CHANGED", key)
end

function NE:SetSubEnabled(key, subKey, on)
	local m = byKey[key]
	if not m or m.core then return end
	self.db.modules[key].sub[subKey].enabled = on and true or false
	self:RefreshModule(m)
	self:Fire("MODULE_CHANGED", key)
end

function NE:RequestReload()
	if self.reloadNeeded then return end
	self.reloadNeeded = true
	self:Fire("RELOAD_NEEDED")
end
