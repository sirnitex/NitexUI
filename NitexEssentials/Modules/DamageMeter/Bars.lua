-- Nitex Essentials: Damage Meter > Bars.
-- Short numbers: Blizzard formats values with AbbreviateLargeNumbers ("7000K"); this rewrites the
-- value text with AbbreviateNumbers and named-order breakpoints ("7m", "7.5m"), keeping Blizzard's
-- layout (Minimal / Compact / Complete). Hide rank: drops the "1." prefix from source names.
-- Values may be secret (12.x): AbbreviateNumbers and SetText accept them. The percentage in the
-- Complete layout needs a division, so it is only rewritten when the values are not secret.
-- Entry methods are post-hooked once per entry frame; hooks check their live setting first.
local _, NE = ...

local M = NE:GetModule("damagemeter")
local setmetatable, pcall, hooksecurefunc = setmetatable, pcall, hooksecurefunc
local AbbreviateNumbers, AbbreviateLargeNumbers = AbbreviateNumbers, AbbreviateLargeNumbers

local S = M:NewSub("bars", {
	name = "Bars",
	desc = "Number and name formatting on the meter bars.",
	defaults = { shortNumbers = false, hideRank = false },
})

S.options = {
	{ key = "shortNumbers", name = "Short numbers", desc = "7000K becomes 7m, 7500K becomes 7.5m. Same format as nameplates." },
	{ key = "hideRank", name = "Hide rank numbers", desc = "Removes the rank (\"1.\", \"2.\") in front of names." },
}

local SUPPORTED = M.SUPPORTED and AbbreviateNumbers ~= nil

local function Want(key)
	return S.active and NE.db.modules.damagemeter.sub.bars[key] == true
end

local issecretvalue = issecretvalue
local function IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

-- Non-nil test that never touches a secret value.
local function Has(v)
	return IsSecret(v) or v ~= nil
end

------------------------------------------------------------------------
-- Abbreviation options (built once, on first use). Same breakpoints as Nameplates > General.
------------------------------------------------------------------------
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
	if not pcall(AbbreviateNumbers, 7500000, opts) then opts = nil end
end

local function Short(value)
	return AbbreviateNumbers(value, opts)
end

------------------------------------------------------------------------
-- Value text (mirrors DamageMeterEntryMixin:GetValueText, with our abbreviation)
------------------------------------------------------------------------
local function IsDeath(e)
	local id = e.deathRecapID
	return Has(id) and id ~= 0
end

local function ValueText(e, abbr)
	if IsDeath(e) then return end -- death recap rows show a time, not a value
	local NUM = Enum.DamageMeterNumbers
	local display = e:GetNumberDisplayType()
	local perSecFirst = e.showsValuePerSecondAsPrimary == true
	local value, perSec = e.value, e.valuePerSecond

	local main
	if Has(perSec) and perSecFirst then
		main = perSec
	elseif Has(value) then
		main = value
	else
		main = 0
	end
	if display == NUM.Minimal then
		return DAMAGE_METER_ENTRY_FORMAT_MINIMAL:format(abbr(main))
	end

	local paren
	if Has(value) and perSecFirst then
		paren = value
	elseif e.suppressValuePerSecond then
		paren = nil
	elseif Has(perSec) then
		paren = perSec
	else
		paren = 0
	end

	if display == NUM.Complete then
		local total = e.sessionTotalValue
		if IsSecret(value) or IsSecret(total) then return end -- percentage needs math: keep Blizzard's text
		local pct = 0
		if value and total and total > 0 then pct = value / total end
		pct = Round(pct * 100)
		if paren then
			return DAMAGE_METER_ENTRY_FORMAT_COMPLETE:format(abbr(main), abbr(paren), pct)
		end
		return DAMAGE_METER_ENTRY_FORMAT_COMPLETE_NO_PARENTHESIS:format(abbr(main), pct)
	end

	if paren then
		return DAMAGE_METER_ENTRY_FORMAT_COMPACT:format(abbr(main), abbr(paren))
	end
	return DAMAGE_METER_ENTRY_FORMAT_MINIMAL:format(abbr(main))
end

local function WriteValue(e, abbr)
	local text = ValueText(e, abbr)
	if text then e:GetValue():SetText(text) end
end

-- Source rows only (spell rows have no rank). rank = true restores Blizzard's "1. Name".
local function WriteName(e, rank)
	if not e.SetSuppressIcon or IsDeath(e) then return end
	local name = e:GetFormattedSourceNameText()
	if rank then name = DAMAGE_METER_SOURCE_NAME:format(e.index, name) end
	e:GetName():SetText(name)
end

------------------------------------------------------------------------
-- Entry hooks
------------------------------------------------------------------------
local hookedEntries = setmetatable({}, { __mode = "k" })

local function OnUpdateValue(e)
	if Want("shortNumbers") then pcall(WriteValue, e, Short) end
end

local function OnUpdateName(e)
	if Want("hideRank") then pcall(WriteName, e, false) end
end

local function HookEntry(e)
	if hookedEntries[e] or not e.UpdateValue or not e.UpdateName then return end
	hookedEntries[e] = true
	hooksecurefunc(e, "UpdateValue", OnUpdateValue)
	hooksecurefunc(e, "UpdateName", OnUpdateName)
end

-- on: our text; off (after we touched it): Blizzard's format.
local function Refresh(e)
	local short, noRank = Want("shortNumbers"), Want("hideRank")
	if short or noRank then HookEntry(e) end
	if not hookedEntries[e] then return end
	pcall(WriteValue, e, short and Short or AbbreviateLargeNumbers)
	pcall(WriteName, e, not noRank)
end

local function RefreshNew(e)
	if S.active and not hookedEntries[e] then Refresh(e) end
end

local function ForEachEntry(fn)
	M.ForEachWindow(function(win)
		for _, e in win:EnumerateEntryFrames() do fn(e) end
		local lp = win:GetLocalPlayerEntry()
		if lp and lp:IsShown() then fn(lp) end
		local sw = win:GetSourceWindow()
		if sw and sw:IsShown() then
			for _, e in sw:EnumerateEntryFrames() do fn(e) end
		end
	end)
end

------------------------------------------------------------------------
-- Window hooks: catch entry frames the first time Blizzard initializes them.
------------------------------------------------------------------------
local hookedWindows = setmetatable({}, { __mode = "k" })

local function OnInitEntry(_, e)
	RefreshNew(e)
end

local function OnSourceRefresh(sw)
	if not S.active then return end
	for _, e in sw:EnumerateEntryFrames() do RefreshNew(e) end
end

local function OnWindow(win)
	if hookedWindows[win] or not win.InitEntry then return end
	hookedWindows[win] = true
	hooksecurefunc(win, "InitEntry", OnInitEntry)
	local sw = win.GetSourceWindow and win:GetSourceWindow()
	if sw and sw.Refresh then hooksecurefunc(sw, "Refresh", OnSourceRefresh) end
	if S.active then
		for _, e in win:EnumerateEntryFrames() do Refresh(e) end
	end
end

function S:Apply()
	if not SUPPORTED then return end
	if not optsReady then BuildOptions() end
	ForEachEntry(Refresh)
end

function S:OnEnable()
	if not SUPPORTED then return end
	M.WatchWindows(self, OnWindow)
	self:Apply()
end

function S:OnDisable()
	if not SUPPORTED then return end
	M.UnwatchWindows(self)
	self:Apply()
end
