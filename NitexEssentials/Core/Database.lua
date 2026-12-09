-- Nitex Essentials: SavedVariables and profile system.
-- Profiles are account-wide; each character remembers its active profile.
local _, NE = ...

local pairs, type, wipe, sort, strtrim = pairs, type, wipe, table.sort, strtrim
local strlower = string.lower

local DEFAULT_PROFILE = "Default"
local MAX_NAME_LENGTH = 32

NE.defaults = { modules = {} }

local sv, charKey

local function DeepCopy(src)
	local dst = {}
	for k, v in pairs(src) do
		dst[k] = type(v) == "table" and DeepCopy(v) or v
	end
	return dst
end
NE.DeepCopy = DeepCopy

-- Fills missing keys from defaults. Never overwrites existing values.
local function ApplyDefaults(dst, def)
	for k, v in pairs(def) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then dst[k] = {} end
			ApplyDefaults(dst[k], v)
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end

local function LoadProfile(name)
	sv.profileKeys[charKey] = name
	NE.profileName = name
	NE.db = ApplyDefaults(sv.profiles[name], NE.defaults)
end

local function Changed()
	NE:RefreshAllModules()
	NE:Fire("PROFILE_CHANGED")
end

function NE:InitDB()
	sv = NitexEssentialsDB
	if type(sv) ~= "table" then
		sv = {}
		NitexEssentialsDB = sv
	end
	if type(sv.profiles) ~= "table" then sv.profiles = {} end
	if type(sv.profileKeys) ~= "table" then sv.profileKeys = {} end

	charKey = (UnitName("player") or "Unknown") .. " - " .. (GetRealmName() or "Unknown")

	local name = sv.profileKeys[charKey]
	if not name or type(sv.profiles[name]) ~= "table" then
		name = DEFAULT_PROFILE
	end
	if type(sv.profiles[name]) ~= "table" then
		sv.profiles[name] = {}
	end
	LoadProfile(name)
end

function NE:GetCharKey()
	return charKey
end

function NE:ProfileExists(name)
	return name ~= nil and sv.profiles[name] ~= nil
end

function NE:GetProfileList()
	local list = {}
	for name in pairs(sv.profiles) do
		list[#list + 1] = name
	end
	sort(list, function(a, b) return strlower(a) < strlower(b) end)
	return list
end

-- Returns the cleaned name, or nil + error. `current` allows keeping the same name on rename.
function NE:ValidateProfileName(name, current)
	if type(name) ~= "string" then return nil, "Invalid name." end
	name = strtrim((name:gsub("[%c|]", "")))
	if name == "" then return nil, "The name cannot be empty." end
	if #name > MAX_NAME_LENGTH then return nil, "The name is too long (max " .. MAX_NAME_LENGTH .. " characters)." end
	if sv.profiles[name] and name ~= current then return nil, "A profile with that name already exists." end
	return name
end

function NE:SetProfile(name)
	if not self:ProfileExists(name) then return false, "Profile not found." end
	if name == self.profileName then return true end
	LoadProfile(name)
	Changed()
	return true
end

-- New profile = copy of the current settings, then switch to it.
function NE:NewProfile(name)
	local n, err = self:ValidateProfileName(name)
	if not n then return false, err end
	sv.profiles[n] = DeepCopy(self.db)
	LoadProfile(n)
	Changed()
	self:Fire("PROFILES_UPDATED")
	return true, n
end

function NE:DuplicateProfile(source, name)
	if not self:ProfileExists(source) then return false, "Profile not found." end
	local n, err = self:ValidateProfileName(name)
	if not n then return false, err end
	sv.profiles[n] = DeepCopy(sv.profiles[source])
	self:Fire("PROFILES_UPDATED")
	return true, n
end

function NE:RenameProfile(old, name)
	if not self:ProfileExists(old) then return false, "Profile not found." end
	local n, err = self:ValidateProfileName(name, old)
	if not n then return false, err end
	if n == old then return true, n end
	sv.profiles[n] = sv.profiles[old]
	sv.profiles[old] = nil
	for key, value in pairs(sv.profileKeys) do
		if value == old then sv.profileKeys[key] = n end
	end
	if self.profileName == old then self.profileName = n end
	self:Fire("PROFILES_UPDATED")
	return true, n
end

function NE:DeleteProfile(name)
	if not self:ProfileExists(name) then return false, "Profile not found." end
	if name == self.profileName then return false, "You cannot delete the active profile." end
	sv.profiles[name] = nil
	-- Characters using it fall back to Default on their next login.
	for key, value in pairs(sv.profileKeys) do
		if value == name then sv.profileKeys[key] = nil end
	end
	self:Fire("PROFILES_UPDATED")
	return true
end

-- Overwrites the active profile with a copy of `source`.
function NE:CopyProfile(source)
	if not self:ProfileExists(source) then return false, "Profile not found." end
	if source == self.profileName then return false, "Choose a different profile." end
	local data = DeepCopy(sv.profiles[source])
	wipe(self.db)
	for k, v in pairs(data) do
		self.db[k] = v
	end
	ApplyDefaults(self.db, self.defaults)
	Changed()
	return true
end

function NE:ResetProfile()
	wipe(self.db)
	ApplyDefaults(self.db, self.defaults)
	Changed()
	return true
end

-- Adds an already decoded profile table under a new name (used by import).
function NE:AddProfile(name, data)
	if type(data) ~= "table" then return false, "Invalid profile data." end
	local n, err = self:ValidateProfileName(name)
	if not n then return false, err end
	sv.profiles[n] = DeepCopy(data)
	self:Fire("PROFILES_UPDATED")
	return true, n
end

function NE:GetProfileData(name)
	return sv.profiles[name or self.profileName]
end
