-- Nitex Essentials: Interface > Minimap (addon buttons only shown on mouseover).
-- Addon buttons are the named Buttons parented to the Minimap that are not Blizzard's.
-- The list is rescanned when the child count changes (addons create buttons late).
local _, NE = ...

local M = NE:GetModule("interface")
local _G, ipairs, pairs, select, strfind, type, wipe = _G, ipairs, pairs, select, string.find, type, wipe
local C_Timer = C_Timer

local S = M:NewSub("minimap", {
	name = "Minimap",
	desc = "Minimap tweaks.",
	defaults = { mouseoverButtons = false },
})

S.options = {
	{ key = "mouseoverButtons", name = "Addon buttons on mouseover", desc = "Addon minimap buttons are hidden until you hover the minimap." },
}

-- Blizzard children of the Minimap that must never be faded.
local BLIZZARD = {
	MinimapBackdrop = true, MinimapZoomIn = true, MinimapZoomOut = true, MiniMapTracking = true,
	MiniMapTrackingButton = true, GameTimeFrame = true, MiniMapMailFrame = true, TimeManagerClockButton = true,
	MiniMapBattlefieldFrame = true, MiniMapLFGFrame = true, LFGMinimapFrame = true, MiniMapWorldMapButton = true,
	MinimapZoneTextButton = true, QueueStatusButton = true, ExpansionLandingPageMinimapButton = true,
	GarrisonLandingPageMinimapButton = true, MiniMapInstanceDifficulty = true, GuildInstanceDifficulty = true,
	MiniMapChallengeMode = true, MinimapCompassTexture = true, MiniMapMeetingStoneFrame = true,
}

local buttons = {}
local hooked = {}
local lastCount = -1
local shown = true

local function Want()
	return S.active and M:SubDB("minimap").mouseoverButtons == true
end

local function IsAddonButton(f)
	if not f.IsObjectType or not f:IsObjectType("Button") then return false end
	local name = f.GetName and f:GetName()
	if type(name) ~= "string" or BLIZZARD[name] then return false end
	if strfind(name, "^LibDBIcon10_") then return true end
	return not strfind(name, "^Mini[Mm]ap")
end

local function SetAlphaAll(a)
	for _, b in ipairs(buttons) do b:SetAlpha(a) end
end

local function HoverAny()
	if _G.Minimap:IsMouseOver() then return true end
	for _, b in ipairs(buttons) do
		if b:IsVisible() and b:IsMouseOver() then return true end
	end
	return false
end

local function CheckLeave()
	if not Want() or HoverAny() then return end
	shown = false
	SetAlphaAll(0)
end

local function OnEnter()
	if not Want() then return end
	shown = true
	SetAlphaAll(1)
end

local function OnLeave()
	if not Want() then return end
	C_Timer.After(0.15, CheckLeave)
end

local function Collect(...)
	for i = 1, select("#", ...) do
		local f = select(i, ...)
		if IsAddonButton(f) then
			buttons[#buttons + 1] = f
			if not hooked[f] then
				hooked[f] = true
				f:HookScript("OnEnter", OnEnter)
				f:HookScript("OnLeave", OnLeave)
			end
			if not shown and Want() then f:SetAlpha(0) end
		end
	end
end

-- Only rescans when the child count changed (one GetChildren call per scan).
local function Scan()
	local mm = _G.Minimap
	local n = mm:GetNumChildren()
	if n == lastCount then return end
	lastCount = n
	wipe(buttons)
	Collect(mm:GetChildren())
end

local function OnMinimapEnter()
	if not Want() then return end
	Scan()
	OnEnter()
end

local ev, mmHooked

local function LateScan()
	if Want() then Scan() end
end

function S:Apply()
	local mm = _G.Minimap
	if not mm then return end
	if Want() then
		if not mmHooked then
			mmHooked = true
			mm:HookScript("OnEnter", OnMinimapEnter)
			mm:HookScript("OnLeave", OnLeave)
		end
		if not ev then
			ev = CreateFrame("Frame")
			ev:SetScript("OnEvent", function()
				lastCount = -1
				Scan()
			end)
		end
		ev:RegisterEvent("PLAYER_ENTERING_WORLD")
		lastCount = -1
		Scan()
		-- Late buttons (created after login) are picked up on the next hover.
		C_Timer.After(2, LateScan)
		shown = HoverAny()
		SetAlphaAll(shown and 1 or 0)
	else
		if ev then ev:UnregisterAllEvents() end
		shown = true
		SetAlphaAll(1)
	end
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
