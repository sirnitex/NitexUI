-- Nitex Essentials: Nameplates > General.
-- Health text: Blizzard shows large values as e.g. "7000K"; this rewrites the numeric text with
-- AbbreviateNumbers and named-order breakpoints ("7m", "7.5m"). Values may be secret (12.x);
-- AbbreviateNumbers accepts them, so the value is never read or compared here.
-- Retail only (needs Blizzard's nameplate health text, Options > Nameplates > Info Display).
local _, NE = ...

local M = NE:GetModule("nameplates")
local CreateFrame, setmetatable, pcall, hooksecurefunc = CreateFrame, setmetatable, pcall, hooksecurefunc
local AbbreviateNumbers, AbbreviateLargeNumbers = AbbreviateNumbers, AbbreviateLargeNumbers

local S = M:NewSub("general", {
	name = "General",
	desc = "General nameplate tweaks.",
	defaults = { shortHealth = false },
})

S.options = {
	{ key = "shortHealth", name = "Short health numbers", desc = "7000K becomes 7m, 7500K becomes 7.5m. Retail." },
}

local SUPPORTED = NamePlateHealthBarMixin ~= nil and AbbreviateNumbers ~= nil

local function Want(key)
	return S.active and NE.db.modules.nameplates.sub.general[key] == true
end

------------------------------------------------------------------------
-- Abbreviation options (built once, on first use)
------------------------------------------------------------------------
-- Pairs per named order: below 10x one decimal, from 10x none (see NumberAbbreviationBreakpoint).
local BREAKPOINTS = {
	{ breakpoint = 1e10, abbreviation = "b", significandDivisor = 1e9, fractionDivisor = 1,  abbreviationIsGlobal = false },
	{ breakpoint = 1e9,  abbreviation = "b", significandDivisor = 1e8, fractionDivisor = 10, abbreviationIsGlobal = false },
	{ breakpoint = 1e7,  abbreviation = "m", significandDivisor = 1e6, fractionDivisor = 1,  abbreviationIsGlobal = false },
	{ breakpoint = 1e6,  abbreviation = "m", significandDivisor = 1e5, fractionDivisor = 10, abbreviationIsGlobal = false },
	{ breakpoint = 1e4,  abbreviation = "k", significandDivisor = 1e3, fractionDivisor = 1,  abbreviationIsGlobal = false },
	{ breakpoint = 1e3,  abbreviation = "k", significandDivisor = 1e2, fractionDivisor = 10, abbreviationIsGlobal = false },
}

local opts, optsReady
local function BuildOptions()
	optsReady = true
	if CreateAbbreviateConfig then
		local ok, cfg = pcall(CreateAbbreviateConfig, BREAKPOINTS)
		if ok and cfg then opts = { config = cfg } end
	end
	if not opts then opts = { breakpointData = BREAKPOINTS } end
	-- Fall back to Blizzard's default abbreviation if the custom set is refused.
	if not pcall(AbbreviateNumbers, 7500000, opts) then opts = nil end
end

local function Short(value)
	return AbbreviateNumbers(value, opts)
end

------------------------------------------------------------------------
-- Text rewrite (mirrors where TextStatusBarMixin puts the numeric value)
------------------------------------------------------------------------
local function Write(bar, value, fmt)
	if not bar.showNumeric then return end
	local right = bar.RightText
	if bar.showPercentage and right and right:IsShown() then
		right:SetText(fmt(value))
	else
		local text = bar.TextString
		if text and text:IsShown() then text:SetText(fmt(value)) end
	end
end

local function OnTextUpdate(bar, _, value)
	if Want("shortHealth") then Write(bar, value, Short) end
end

local hookedBars = setmetatable({}, { __mode = "k" })

local function HealthBar(frame)
	return frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar or frame.healthBar
end

local function Hook(bar)
	if hookedBars[bar] or not bar.UpdateTextStringWithValues then return end
	hookedBars[bar] = true
	hooksecurefunc(bar, "UpdateTextStringWithValues", OnTextUpdate)
end

-- on: our format; off: Blizzard's default (capNumericDisplay -> AbbreviateLargeNumbers).
local function Refresh(frame)
	local bar = HealthBar(frame)
	if not bar then return end
	if Want("shortHealth") then
		Hook(bar)
		Write(bar, bar:GetValue(), Short)
	elseif hookedBars[bar] then
		Write(bar, bar:GetValue(), AbbreviateLargeNumbers)
	end
end

local events
local function OnEvent(_, _, unit)
	local f = M.GetPlateFrame(unit)
	if f then Refresh(f) end
end

function S:Apply()
	if not SUPPORTED then return end
	local on = Want("shortHealth")
	if on then
		if not optsReady then BuildOptions() end
		if not events then
			events = CreateFrame("Frame")
			events:SetScript("OnEvent", OnEvent)
		end
		events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	elseif events then
		events:UnregisterAllEvents()
	end
	M.ForEachPlate(Refresh)
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
