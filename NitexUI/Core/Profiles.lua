-- Profile operations. Sharing uses Blizzard's own C_EncodingUtil (CBOR + deflate + base64),
-- so no custom serializer or third-party library is involved.

local _, NUI = ...

local STRING_PREFIX = "!NUI1!"
local MAX_IMPORT_LENGTH = 100000
local MAX_NAME_LENGTH = 32
local MAX_STRING_VALUE = 200

-- Name handling ---------------------------------------------------------------

local function CleanName(name)
	name = strtrim(name or "")
	if name == "" then return nil, "Enter a profile name." end
	if #name > MAX_NAME_LENGTH then return nil, "Profile names can be at most " .. MAX_NAME_LENGTH .. " characters." end
	return name
end

local function NameTaken(name)
	for existing in pairs(NUI.global.profiles) do
		if existing:lower() == name:lower() then return existing end
	end
end

-- Switching -------------------------------------------------------------------

function NUI:SwitchProfile(name)
	local real = NameTaken(name or "")
	if not real then return false, "No profile named \"" .. tostring(name) .. "\"." end
	if real == self.profileName then return true end
	self:UseProfile(real)
	self:ApplyAllModules()
	if self.RefreshWindow then self:RefreshWindow(true) end
	return true
end

-- Create / copy / delete / reset ----------------------------------------------

function NUI:CreateProfile(name, copyCurrent)
	local clean, err = CleanName(name)
	if not clean then return false, err end
	if NameTaken(clean) then return false, "A profile named \"" .. clean .. "\" already exists." end
	self.global.profiles[clean] = copyCurrent and self.CopyTable(self.db) or {}
	self:SwitchProfile(clean)
	return true
end

function NUI:DeleteProfile(name)
	local profiles = self.global.profiles
	if not profiles[name] then return false, "That profile does not exist." end
	local count = 0
	for _ in pairs(profiles) do count = count + 1 end
	if count <= 1 then return false, "You need at least one profile." end

	if name == self.profileName then
		local fallback
		for _, other in ipairs(self:GetProfileNames()) do
			if other ~= name and (not fallback or other == self.DEFAULT_PROFILE) then fallback = other end
		end
		self:SwitchProfile(fallback)
	end
	profiles[name] = nil
	-- Characters that pointed at it fall back to Default on their next login (see InitDB).
	if self.RefreshWindow then self:RefreshWindow() end
	return true
end

function NUI:ResetProfile()
	self.global.profiles[self.profileName] = {}
	self:UseProfile(self.profileName)
	self:ApplyAllModules()
	if self.RefreshWindow then self:RefreshWindow(true) end
	return true
end

-- Sharing ---------------------------------------------------------------------

function NUI:CanShareProfiles()
	local e = C_EncodingUtil
	return e and e.SerializeCBOR and e.DeserializeCBOR and e.CompressString and e.DecompressString
		and e.EncodeBase64 and e.DecodeBase64 and true or false
end

function NUI:ExportProfile()
	if not self:CanShareProfiles() then
		return nil, "Sharing needs Blizzard's C_EncodingUtil, which this game client does not have."
	end
	local ok, result = pcall(function()
		local payload = { v = 1, addon = "NitexUI", profile = self.db }
		local cbor = C_EncodingUtil.SerializeCBOR(payload)
		return STRING_PREFIX .. C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(cbor))
	end)
	if not ok then return nil, "Export failed." end
	return result
end

-- Keep only keys that exist in the module defaults, with the same value type.
-- Whatever a shared string contains, nothing outside the known settings gets in.
local function Sanitize(src, defaults)
	local out = {}
	for k, dv in pairs(defaults) do
		local sv = src[k]
		if type(dv) == "table" then
			out[k] = Sanitize(type(sv) == "table" and sv or {}, dv)
		elseif type(sv) == type(dv) then
			if type(sv) == "string" then sv = sv:sub(1, MAX_STRING_VALUE) end
			if type(sv) ~= "number" or (sv == sv and sv > -1e9 and sv < 1e9) then
				out[k] = sv
			end
		end
	end
	return out
end

function NUI:ImportProfile(name, text)
	if not self:CanShareProfiles() then
		return false, "Sharing needs Blizzard's C_EncodingUtil, which this game client does not have."
	end
	local clean, err = CleanName(name)
	if not clean then return false, err end
	if NameTaken(clean) then return false, "A profile named \"" .. clean .. "\" already exists." end

	text = strtrim(text or ""):gsub("%s+", "")
	if text == "" then return false, "Paste a profile string first." end
	if #text > MAX_IMPORT_LENGTH then return false, "That string is too long to be a NitexUI profile." end
	if text:sub(1, #STRING_PREFIX) ~= STRING_PREFIX then return false, "That is not a NitexUI profile string." end

	local ok, payload = pcall(function()
		local packed = C_EncodingUtil.DecodeBase64(text:sub(#STRING_PREFIX + 1))
		return C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecompressString(packed))
	end)
	if not ok or type(payload) ~= "table" or payload.addon ~= "NitexUI" or type(payload.profile) ~= "table" then
		return false, "The profile string is damaged or incomplete."
	end
	if payload.v ~= 1 then return false, "This profile was made by a newer version of NitexUI." end

	local incoming = type(payload.profile.modules) == "table" and payload.profile.modules or {}
	local profile = { modules = {} }
	for key, m in pairs(self.modules) do
		profile.modules[key] = Sanitize(type(incoming[key]) == "table" and incoming[key] or {}, m.defaults)
	end

	self.global.profiles[clean] = profile
	self:SwitchProfile(clean)
	return true
end
