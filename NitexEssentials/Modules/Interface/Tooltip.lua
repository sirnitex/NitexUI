-- Nitex Essentials: Interface > Tooltip (class colored names, hide the health bar).
-- Hooks are installed on first enable and check their live setting before acting.
local _, NE = ...

local M = NE:GetModule("interface")
local _G, UnitIsPlayer, UnitClass = _G, UnitIsPlayer, UnitClass

local S = M:NewSub("tooltip", {
	name = "Tooltip",
	desc = "Unit tooltip tweaks.",
	defaults = { classColor = false, hideHealthBar = false },
})

S.options = {
	{ key = "classColor", name = "Class colored names", desc = "Player names are colored by class." },
	{ key = "hideHealthBar", name = "Hide health bar", desc = "Hides the health bar under unit tooltips." },
}

local issecret = _G.issecretvalue

local function Want(key)
	return S.active and M:SubDB("tooltip")[key] == true
end

-- Returns true if any value is a secret (Retail restricted contexts).
local function Secret(a, b)
	return issecret and (issecret(a) or issecret(b))
end

local function OnUnit(tooltip)
	if tooltip ~= _G.GameTooltip or not Want("classColor") then return end
	local _, unit = tooltip:GetUnit()
	if not unit or Secret(unit) then return end
	local isPlayer = UnitIsPlayer(unit)
	if Secret(isPlayer) or not isPlayer then return end
	local _, class = UnitClass(unit)
	if Secret(class) then return end
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	local line = _G.GameTooltipTextLeft1
	if c and line then line:SetTextColor(c.r, c.g, c.b) end
end

local function HealthBar()
	return _G.GameTooltipStatusBar or (_G.GameTooltip and _G.GameTooltip.StatusBar)
end

local function BarCheck() return Want("hideHealthBar") end

local hooked

function S:Apply()
	if self.active and not hooked then
		hooked = true
		if _G.TooltipDataProcessor and Enum and Enum.TooltipDataType then
			_G.TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnit)
		else
			_G.GameTooltip:HookScript("OnTooltipSetUnit", OnUnit)
		end
	end
	local bar = HealthBar()
	if bar then
		if Want("hideHealthBar") then
			M.Suppress(bar, BarCheck)
			bar:Hide()
		end
		-- Turned off: Blizzard shows the bar again on the next unit tooltip.
	end
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
