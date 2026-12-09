-- Saved variables layout (NitexUIDB):
--   profiles    = { [profileName] = { modules = { [moduleKey] = { ...settings } } } }
--   profileKeys = { ["Character-Realm"] = profileName }
--   ui          = { point, x, y }   window position, shared by the whole account

local _, NUI = ...

local DEFAULT_PROFILE = "Default"
NUI.DEFAULT_PROFILE = DEFAULT_PROFILE

-- Fill missing keys in dst from src (deep). Never overwrites existing values.
local function FillDefaults(dst, src)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			FillDefaults(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end

local function CopyTable(src)
	local out = {}
	for k, v in pairs(src) do
		out[k] = type(v) == "table" and CopyTable(v) or v
	end
	return out
end

NUI.FillDefaults = FillDefaults
NUI.CopyTable = CopyTable

local function CharKey()
	return UnitName("player") .. "-" .. GetRealmName()
end

-- Make sure a profile table has every registered module with its defaults.
function NUI:PrepareProfile(profile)
	profile.modules = type(profile.modules) == "table" and profile.modules or {}
	for key, m in pairs(self.modules) do
		if type(profile.modules[key]) ~= "table" then profile.modules[key] = {} end
		FillDefaults(profile.modules[key], m.defaults)
	end
	return profile
end

function NUI:InitDB()
	NitexUIDB = type(NitexUIDB) == "table" and NitexUIDB or {}
	local g = NitexUIDB
	g.profiles = type(g.profiles) == "table" and g.profiles or {}
	g.profileKeys = type(g.profileKeys) == "table" and g.profileKeys or {}
	g.ui = type(g.ui) == "table" and g.ui or {}
	self.global = g

	self.charKey = CharKey()
	local name = g.profileKeys[self.charKey]
	if not name or not g.profiles[name] then
		name = DEFAULT_PROFILE
		g.profileKeys[self.charKey] = name
	end
	if not g.profiles[name] then g.profiles[name] = {} end
	self:UseProfile(name)
end

-- Point this character at a profile (must already exist). Does not touch modules.
function NUI:UseProfile(name)
	local profile = self.global.profiles[name]
	self:PrepareProfile(profile)
	self.profileName = name
	self.db = profile
	self.global.profileKeys[self.charKey] = name
end

function NUI:ResetModuleDB(key)
	local m = self.modules[key]
	self.db.modules[key] = FillDefaults({}, m.defaults)
end

-- Sorted list of profile names.
function NUI:GetProfileNames()
	local names = {}
	for name in pairs(self.global.profiles) do names[#names + 1] = name end
	table.sort(names, function(a, b) return a:lower() < b:lower() end)
	return names
end
