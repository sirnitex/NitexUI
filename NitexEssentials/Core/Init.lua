-- Nitex Essentials: namespace, internal message bus and bootstrap.
local ADDON, NE = ...
_G.NitexEssentials = NE

local print, format = print, string.format
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata

NE.name = ADDON
NE.version = GetMeta and GetMeta(ADDON, "Version") or "dev"
NE.isRetail = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
-- WoW Forever: Classic Era-based client on interface 16xxx.
local toc = select(4, GetBuildInfo())
NE.isForever = not NE.isRetail and toc ~= nil and toc >= 16000 and toc < 20000
NE.UI = {}

function NE:Print(msg, ...)
	if ... then msg = format(msg, ...) end
	print("|cffe6b84aNitex|r " .. msg)
end

-- Internal message bus (core -> UI/modules). Pure Lua, no frames or game events.
local listeners = {}

function NE:On(msg, fn)
	local list = listeners[msg]
	if not list then
		list = {}
		listeners[msg] = list
	end
	list[#list + 1] = fn
end

function NE:Fire(msg, ...)
	local list = listeners[msg]
	if not list then return end
	for i = 1, #list do
		list[i](...)
	end
end

-- Bootstrap: the only always-on event, unregistered right after load.
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	self:SetScript("OnEvent", nil)
	NE:InitDB()
	NE:InitModules()
	NE:UpdateMinimapButton()
	NE:UpdateUIAlpha()
	NE:RegisterSettingsCategory()
end)

SLASH_NITEXESSENTIALS1 = "/nitex"
SLASH_NITEXESSENTIALS2 = "/ne"
SLASH_NITEXESSENTIALS3 = "/nes"
SlashCmdList.NITEXESSENTIALS = function()
	NE:ToggleOptions()
end

-- Retail addon compartment (global by TOC contract).
function NitexEssentials_OnAddonCompartmentClick()
	NE:ToggleOptions()
end
