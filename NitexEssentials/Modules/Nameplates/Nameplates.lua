-- Nitex Essentials: Nameplates (tweaks for Blizzard's own nameplates, nothing custom).
-- Shared helpers for the submodules in this folder. Health bar coloring runs through one
-- post-hook on CompactUnitFrame_UpdateHealthColor, installed the first time a color feature
-- is turned on. The hook checks the live providers before acting (hooks cannot be removed).
local _, NE = ...

local hooksecurefunc, setmetatable, strfind, ipairs = hooksecurefunc, setmetatable, string.find, ipairs
local C_NamePlate = C_NamePlate

local M = NE:NewModule("nameplates", {
	name = "Nameplates",
	desc = "Tweaks for Blizzard's nameplates.",
	order = 25,
})

M.options = {}

function M:DB()
	return NE.db.modules.nameplates
end

-- Secret values (Retail 12.x): issecretvalue is missing on older clients, where nothing is secret.
local issecretvalue = issecretvalue
function M.IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

-- Unit frame of every visible (non-forbidden) nameplate.
function M.ForEachPlate(fn)
	if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
	for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
		local f = plate.UnitFrame
		if f then fn(f) end
	end
end

function M.GetPlateFrame(unit)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
	return plate and plate.UnitFrame
end

local function IsPlateFrame(frame)
	local unit = frame.unit
	return unit and frame.healthBar and strfind(unit, "^nameplate") ~= nil
end

function M:ApplyAll()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)

------------------------------------------------------------------------
-- Health bar color pipeline
-- Providers (set by submodules while active, nil otherwise):
--   M.CategoryColor(unit) -> r, g, b | nil
--   M.ThreatColor(frame, unit, bar, baseR, baseG, baseB) -> true if it painted the bar
-- Blizzard's own color is remembered on every update and restored when no provider paints.
------------------------------------------------------------------------
local state = setmetatable({}, { __mode = "k" }) -- [frame] = { r, g, b, painted }

function M.State(frame)
	local st = state[frame]
	if not st then
		st = {}
		st.r, st.g, st.b = frame.healthBar:GetStatusBarColor()
		state[frame] = st
	end
	return st
end

function M.Paint(frame)
	if not IsPlateFrame(frame) then return end
	local st = M.State(frame)
	local unit, bar = frame.unit, frame.healthBar
	local r, g, b
	if M.CategoryColor then r, g, b = M.CategoryColor(unit) end
	if M.ThreatColor then
		local br, bg, bb = st.r, st.g, st.b
		if r then br, bg, bb = r, g, b end
		if M.ThreatColor(frame, unit, bar, br, bg, bb) then
			st.painted = true
			return
		end
	end
	if r then
		bar:SetStatusBarColor(r, g, b)
		st.painted = true
	elseif st.painted then
		st.painted = false
		bar:SetStatusBarColor(st.r, st.g, st.b)
	end
end

local function OnHealthColor(frame)
	if not (M.CategoryColor or M.ThreatColor) or not IsPlateFrame(frame) then return end
	local st = M.State(frame)
	st.r, st.g, st.b = frame.healthBar:GetStatusBarColor()
	st.painted = false
	M.Paint(frame)
end

local hooked
function M.HookHealthColor()
	if hooked or not CompactUnitFrame_UpdateHealthColor then return end
	hooked = true
	hooksecurefunc("CompactUnitFrame_UpdateHealthColor", OnHealthColor)
end

function M.RepaintAll()
	M.ForEachPlate(M.Paint)
end

function M.RepaintUnit(unit)
	local f = M.GetPlateFrame(unit)
	if f then M.Paint(f) end
end

------------------------------------------------------------------------
-- /nenp: prints what the color logic sees for your target's nameplate (module enabled only).
------------------------------------------------------------------------
local function Show(v)
	if M.IsSecret(v) then return "|cffff8080<secret>|r" end
	return tostring(v)
end

local function Debug()
	if not M.active then return end
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit("target")
	local f = plate and plate.UnitFrame
	if not f or not f.unit then
		print("|cffe6b84aNitex|r nameplates: target a unit with a visible nameplate.")
		return
	end
	local unit = f.unit
	print("|cffe6b84aNitex|r nameplates:", unit, "hook:", hooked and "yes" or "no",
		"colors:", M.CategoryColor and "on" or "off", "threat:", M.ThreatColor and "on" or "off")
	for _, s in ipairs(M.subs) do
		if s.Debug then
			local a, b, c, d = s.Debug(unit)
			print("  " .. s.key .. ":", Show(a), Show(b), Show(c), Show(d))
		end
	end
end

function M:OnEnable()
	SLASH_NITEXNAMEPLATES1 = "/nenp"
	SlashCmdList.NITEXNAMEPLATES = Debug
end

function M:OnDisable()
	SlashCmdList.NITEXNAMEPLATES = nil
end
