-- Nitex Essentials: Forever > Threat.
-- Shows "87%" right above the level number on a hostile NPC's nameplate (Forever / Classic Era).
-- The value is scaledPercentage from UnitDetailedThreatSituation("player", unit), as is:
-- 100 = you have aggro, 0 = no threat. Hidden when you are not on its threat list.
-- The tag is anchored above Blizzard's LevelFrame (shown with the Classic nameplate style), else
-- above the right end of the health bar. No measuring; Blizzard's frames are never touched.
-- Values may be secret: never compared or used in math.
local _, NE = ...

local M = NE:GetModule("forever")
if not M then return end

local CreateFrame, C_Timer, C_NamePlate, ipairs, pairs, format = CreateFrame, C_Timer, C_NamePlate, ipairs, pairs, string.format
local UnitExists, UnitIsPlayer, UnitCanAttack = UnitExists, UnitIsPlayer, UnitCanAttack
local UnitDetailedThreatSituation = UnitDetailedThreatSituation
local setmetatable = setmetatable
local issecretvalue = issecretvalue

local function IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

local S = M:NewSub("threat", {
	name = "Threat",
	desc = "Threat percent above the mob's level.",
	defaults = { nameplates = false },
})

S.options = {
	{ key = "nameplates", name = "Nameplates", desc = "Adds the percent above the level on enemy nameplates." },
}

local function Want(key)
	return S.active and M:SubDB("threat")[key] == true
end

------------------------------------------------------------------------
-- Tag (one FontString per nameplate unit frame, created on first use)
------------------------------------------------------------------------
local tags = setmetatable({}, { __mode = "k" }) -- [unitFrame] = tag

local function HideTag(frame)
	local tag = frame and tags[frame]
	if tag then tag:Hide() end
end

local function GetTag(frame)
	local tag = tags[frame]
	if not tag then
		tag = frame:CreateFontString(nil, "OVERLAY")
		tag:SetWordWrap(false)
		tag:SetFontObject(SystemFont_NamePlateLevel or GameFontHighlightSmall) -- until the level font is copied
		tags[frame] = tag
	end
	return tag
end

-- Re-anchors only when the target changes (level shown/hidden).
local function Anchor(tag, frame, level)
	local to = level or frame.HealthBarsContainer or frame
	if tag.anchor == to then return end
	tag.anchor = to
	tag:ClearAllPoints()
	if level then
		tag:SetPoint("BOTTOM", level, "TOP", 0, 1)
	else
		tag:SetPoint("BOTTOMRIGHT", to, "TOPRIGHT", 0, 2)
	end
end

local function Update(frame, unit)
	if not frame then return end
	if not unit or not UnitExists(unit) or UnitIsPlayer(unit) or not UnitCanAttack("player", unit) then
		return HideTag(frame)
	end
	local _, status, pct = UnitDetailedThreatSituation("player", unit)
	if (not IsSecret(status) and status == nil) or (not IsSecret(pct) and pct == nil) then
		return HideTag(frame)
	end

	local level = frame.LevelFrame
	if level and not level:IsShown() then level = nil end
	local tag = GetTag(frame)
	Anchor(tag, frame, level)
	local text = level and level.LevelText
	if text then
		local font, size, flags = text:GetFont()
		if font and (tag.font ~= font or tag.size ~= size or tag.flags ~= flags) then
			tag:SetFont(font, size, flags)
			tag.font, tag.size, tag.flags = font, size, flags
		end
	end
	tag:SetText(format("%.0f%%", pct))
	tag:Show()
end

------------------------------------------------------------------------
-- Targets
------------------------------------------------------------------------
local function PlateFrame(unit)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
	return plate and plate.UnitFrame
end

local function UpdatePlates()
	if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
	local on = Want("nameplates")
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local f = plate.UnitFrame
		if f then
			if on then Update(f, f.unit) else HideTag(f) end
		end
	end
end

local UpdateAll = UpdatePlates

------------------------------------------------------------------------
-- Events (threat changes are batched to at most one refresh per 0.2s)
------------------------------------------------------------------------
local events, pending

local function Flush()
	pending = false
	if S.active then UpdateAll() end
end

local function Queue()
	if not pending then
		pending = true
		C_Timer.After(0.2, Flush)
	end
end

local function OnEvent(_, event, unit)
	if event == "NAME_PLATE_UNIT_ADDED" then
		if Want("nameplates") then Update(PlateFrame(unit), unit) end
	elseif event == "NAME_PLATE_UNIT_REMOVED" then
		HideTag(PlateFrame(unit))
	else
		Queue()
	end
end

local EVENTS = {
	"UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED",
	"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED",
}

local function HideAll()
	for _, tag in pairs(tags) do tag:Hide() end
end

function S:Apply()
	if not events then return end
	events:UnregisterAllEvents()
	if Want("nameplates") then
		for _, e in ipairs(EVENTS) do
			pcall(events.RegisterEvent, events, e)
		end
	end
	HideAll()
	UpdateAll()
end

function S:OnEnable()
	if not UnitDetailedThreatSituation then return end
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	self:Apply()
end

function S:OnDisable()
	if events then events:UnregisterAllEvents() end
	pending = false
	HideAll()
end
