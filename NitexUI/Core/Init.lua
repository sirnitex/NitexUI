-- NitexUI core: namespace, module registry, login flow, slash command.
-- Uses only Blizzard's own API. Registers just two events, both released after use.

local ADDON, NUI = ...
_G.NitexUI = NUI

NUI.name = ADDON
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
NUI.version = (GetMeta and GetMeta(ADDON, "Version")) or "?"

NUI.modules = {}      -- key -> module definition
NUI.moduleOrder = {}  -- keys sorted by .order then title

local PREFIX = "|cffffd100NitexUI|r: "
function NUI:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

-- Module definition fields:
--   title        display name
--   desc         one line shown under the title
--   order        sort order in the sidebar (lower first)
--   alwaysOn     true for core pages (no Enabled checkbox, never disabled)
--   defaults     table of saved settings (must include nothing for "enabled", it is added)
--   OnEnable(db) called when the module turns on (login, checkbox, profile switch)
--   OnDisable()  must fully undo OnEnable: no hooks, frames, events or timers left running
--   BuildOptions(page) builds the options widgets once, lazily, on first view
--   Refresh(page)      optional, re-reads saved values into the widgets
function NUI:NewModule(key, def)
	def.key = key
	def.order = def.order or 100
	def.defaults = def.defaults or {}
	if not def.alwaysOn then
		def.defaults.enabled = false -- everything is off until the user turns it on
	end
	self.modules[key] = def
	local list = self.moduleOrder
	list[#list + 1] = key
	table.sort(list, function(a, b)
		local ma, mb = self.modules[a], self.modules[b]
		if ma.order ~= mb.order then return ma.order < mb.order end
		return ma.title < mb.title
	end)
	return def
end

function NUI:GetModuleDB(key)
	return self.db and self.db.modules[key]
end

function NUI:IsModuleEnabled(key)
	local m = self.modules[key]
	if not m then return false end
	if m.alwaysOn then return true end
	local mdb = self:GetModuleDB(key)
	return mdb and mdb.enabled or false
end

-- Bring one module in line with its saved setting. Idempotent.
function NUI:ApplyModule(key)
	local m = self.modules[key]
	local want = self:IsModuleEnabled(key)
	if want and not m.active then
		m.active = true
		if m.OnEnable then m:OnEnable(self:GetModuleDB(key)) end
	elseif not want and m.active then
		m.active = false
		if m.OnDisable then m:OnDisable() end
	elseif want and m.active and m.OnProfileChanged then
		m:OnProfileChanged(self:GetModuleDB(key))
	end
end

function NUI:ApplyAllModules()
	for _, key in ipairs(self.moduleOrder) do
		self:ApplyModule(key)
	end
end

function NUI:SetModuleEnabled(key, enabled)
	local mdb = self:GetModuleDB(key)
	if not mdb or self.modules[key].alwaysOn then return end
	mdb.enabled = enabled and true or false
	self:ApplyModule(key)
	if self.RefreshWindow then self:RefreshWindow() end
end

function NUI:ResetModule(key)
	if not self:GetModuleDB(key) then return end
	self:ResetModuleDB(key)
	self:ApplyModule(key)
	if self.RefreshWindow then self:RefreshWindow(true) end
end

-- Login flow -------------------------------------------------------------

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		self:UnregisterEvent("ADDON_LOADED")
		NUI:InitDB()
		self:RegisterEvent("PLAYER_LOGIN")
	elseif event == "PLAYER_LOGIN" then
		self:UnregisterAllEvents()
		self:SetScript("OnEvent", nil)
		NUI.loggingIn = true
		NUI:ApplyAllModules()
		NUI.loggingIn = nil
	end
end)

-- Slash command and AddOns compartment ------------------------------------

SLASH_NITEXUI1 = "/nitex"
SLASH_NITEXUI2 = "/nitexui"
SlashCmdList["NITEXUI"] = function(msg)
	msg = strtrim(msg or "")
	local cmd, rest = msg:match("^(%S+)%s*(.-)$")
	if cmd and cmd:lower() == "profile" then
		if rest == "" then
			NUI:Print("Active profile: " .. tostring(NUI.profileName))
		else
			local ok, err = NUI:SwitchProfile(rest)
			NUI:Print(ok and ("Switched to profile " .. rest) or err)
		end
		return
	end
	NUI:ToggleWindow()
end

function NitexUI_OnAddonCompartmentClick()
	NUI:ToggleWindow()
end
