-- Nitex Essentials: Nameplates > Threat.
-- Colors hostile NPC health bars from UnitThreatSituation("player", unit):
--   3 = tanking securely, 2 = tanking insecurely, 1 = not tanking but above the tank, 0 = below.
-- Threat wins over category colors; a disabled state falls back to them (or Blizzard's color).
-- In restricted content the status can be secret (12.x). Addon code may not compare secrets or
-- feed them to curves, so the fallback is isTanking from UnitDetailedThreatSituation, mapped with
-- C_CurveUtil.EvaluateColorFromBoolean (accepts secrets): has/no aggro only. Losing/gaining and
-- off-tank need readable values and are skipped there.
-- The role is read again on login/zoning and when combat starts (spec is unknown at ADDON_LOADED).
local _, NE = ...

local M = NE:GetModule("nameplates")
local CreateFrame, C_Timer, pcall, ipairs, wipe, setmetatable = CreateFrame, C_Timer, pcall, ipairs, wipe, setmetatable
local UnitThreatSituation, UnitCanAttack, UnitIsPlayer = UnitThreatSituation, UnitCanAttack, UnitIsPlayer
local UnitAffectingCombat, UnitIsUnit, UnitExists = UnitAffectingCombat, UnitIsUnit, UnitExists
local UnitDetailedThreatSituation = UnitDetailedThreatSituation
local UnitGroupRolesAssigned, IsInRaid, GetNumGroupMembers = UnitGroupRolesAssigned, IsInRaid, GetNumGroupMembers
local IsSecret = M.IsSecret

local function Color(r, g, b) return { r = r, g = g, b = b } end

local S = M:NewSub("threat", {
	name = "Threat",
	desc = "Health bar colors by threat.",
	defaults = {
		tankHas = false,    tankHasColor    = Color(0.20, 0.75, 0.35),
		tankLosing = false, tankLosingColor = Color(1.00, 0.60, 0.10),
		tankNo = false,     tankNoColor     = Color(0.90, 0.15, 0.15),
		offTank = false,    offTankColor    = Color(0.30, 0.55, 1.00),
		dpsNo = false,      dpsNoColor      = Color(0.20, 0.75, 0.35),
		dpsGaining = false, dpsGainingColor = Color(1.00, 0.60, 0.10),
		dpsHas = false,     dpsHasColor     = Color(0.90, 0.15, 0.15),
	},
})

S.options = {
	{ key = "tankHas",    name = "Tank: Has aggro",          desc = "You are tanking it securely.", color = true },
	{ key = "tankLosing", name = "Tank: Losing aggro",       desc = "Someone is about to pull it off you.", color = true },
	{ key = "tankNo",     name = "Tank: No aggro",           desc = "A non-tank has it.", color = true },
	{ key = "offTank",    name = "Tank: Off-tank has aggro", desc = "Another tank has it. Not in restricted content.", color = true },
	{ key = "dpsNo",      name = "DPS: No aggro",            desc = "The tank has it.", color = true },
	{ key = "dpsGaining", name = "DPS: Gaining aggro",       desc = "You are above the tank on threat.", color = true },
	{ key = "dpsHas",     name = "DPS: Has aggro",           desc = "It is attacking you.", color = true },
}

-- Key per threat status (index = status + 1).
local TANK_KEYS = { "tankNo", "tankNo", "tankLosing", "tankHas" }
local DPS_KEYS = { "dpsNo", "dpsGaining", "dpsHas", "dpsHas" }

local function DB()
	return NE.db.modules.nameplates.sub.threat
end

------------------------------------------------------------------------
-- Role and other tanks in the group (rebuilt on roster/role changes)
------------------------------------------------------------------------
local isTank = false
local otherTanks = {}

local function PlayerIsTank()
	if PlayerUtil and PlayerUtil.IsPlayerEffectivelyTank then
		return PlayerUtil.IsPlayerEffectivelyTank() == true
	end
	if GetSpecialization and GetSpecializationRole then
		local spec = GetSpecialization()
		return spec ~= nil and GetSpecializationRole(spec) == "TANK"
	end
	return UnitGroupRolesAssigned ~= nil and UnitGroupRolesAssigned("player") == "TANK"
end

local RAID, PARTY = {}, {}
for i = 1, 40 do RAID[i] = "raid" .. i end
for i = 1, 4 do PARTY[i] = "party" .. i end

local function UpdateRoles()
	isTank = PlayerIsTank()
	wipe(otherTanks)
	if not UnitGroupRolesAssigned then return end
	local raid = IsInRaid()
	local units = raid and RAID or PARTY
	local n = raid and GetNumGroupMembers() or #PARTY
	for i = 1, n do
		local u = units[i]
		local me = UnitIsUnit(u, "player")
		if UnitExists(u) and not IsSecret(me) and not me then
			local role = UnitGroupRolesAssigned(u)
			if not IsSecret(role) and role == "TANK" then otherTanks[#otherTanks + 1] = u end
		end
	end
end

local function OffTankHasAggro(unit)
	for _, t in ipairs(otherTanks) do
		local s = UnitThreatSituation(t, unit)
		if s and not IsSecret(s) and s >= 2 then return true end
	end
	return false
end

------------------------------------------------------------------------
-- Secret fallback: isTanking boolean (no allocation per update)
------------------------------------------------------------------------
local EvaluateColorFromBoolean = C_CurveUtil and C_CurveUtil.EvaluateColorFromBoolean
local hasColor = CreateColor and CreateColor(0, 0, 0)
local noColor = CreateColor and CreateColor(0, 0, 0)

local function Paint(bar, db, key)
	local c = db[key .. "Color"]
	bar:SetStatusBarColor(c.r, c.g, c.b)
	return true
end

local function SetColor(col, db, key, br, bg, bb)
	if db[key] then
		local c = db[key .. "Color"]
		col:SetRGB(c.r, c.g, c.b)
	else
		col:SetRGB(br, bg, bb)
	end
end

local function SecretPaint(unit, bar, br, bg, bb)
	local db = DB()
	local hasKey, noKey = isTank and "tankHas" or "dpsHas", isTank and "tankNo" or "dpsNo"
	if not (db[hasKey] or db[noKey]) then return end
	local tanking = UnitDetailedThreatSituation("player", unit)
	if not IsSecret(tanking) then
		if tanking == nil then return end -- not on its threat list
		local key = tanking and hasKey or noKey
		if db[key] then return Paint(bar, db, key) end
		return
	end
	if not EvaluateColorFromBoolean or IsSecret(br) then return end
	SetColor(hasColor, db, hasKey, br, bg, bb)
	SetColor(noColor, db, noKey, br, bg, bb)
	local ok, col = pcall(EvaluateColorFromBoolean, tanking, hasColor, noColor)
	if not ok or not col then return end
	bar:SetStatusBarColor(col:GetRGB())
	return true
end

local function ThreatColor(_, unit, bar, br, bg, bb)
	local player, attackable = UnitIsPlayer(unit), UnitCanAttack("player", unit)
	if IsSecret(player) or IsSecret(attackable) or player or not attackable then return end
	local combat = UnitAffectingCombat(unit)
	if not IsSecret(combat) and not combat then return end
	local status = UnitThreatSituation("player", unit)
	if IsSecret(status) then
		return SecretPaint(unit, bar, br, bg, bb)
	end
	if status == nil then return end
	local key = (isTank and TANK_KEYS or DPS_KEYS)[status + 1]
	if isTank and status < 2 and OffTankHasAggro(unit) then key = "offTank" end
	local db = DB()
	if db[key] then return Paint(bar, db, key) end
end

-- Diagnostics for /nenp.
function S.Debug(unit)
	return isTank, UnitThreatSituation("player", unit), (UnitDetailedThreatSituation("player", unit)), UnitAffectingCombat(unit)
end

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------
local events, pending

local function Flush()
	pending = false
	if S.active then M.RepaintAll() end
end

local function Queue()
	if not pending then
		pending = true
		C_Timer.After(0.1, Flush)
	end
end

local function OnEvent(_, event, unit)
	if event == "UNIT_THREAT_LIST_UPDATE" then
		M.RepaintUnit(unit)
	elseif event == "UNIT_THREAT_SITUATION_UPDATE" or event == "PLAYER_REGEN_ENABLED" then
		Queue()
	else -- combat start, zoning, roster, role or spec changed
		UpdateRoles()
		Queue()
	end
end

local EVENTS = {
	"UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE", "PLAYER_REGEN_ENABLED",
	"PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
	"PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED",
}

function S:Apply()
	M.RepaintAll()
end

function S:OnEnable()
	M.HookHealthColor()
	if not events then
		events = CreateFrame("Frame")
		events:SetScript("OnEvent", OnEvent)
	end
	for _, e in ipairs(EVENTS) do
		pcall(events.RegisterEvent, events, e) -- not every event exists on Classic
	end
	UpdateRoles()
	M.ThreatColor = ThreatColor
	self:Apply()
end

function S:OnDisable()
	M.ThreatColor = nil
	if events then events:UnregisterAllEvents() end
	wipe(otherTanks)
	self:Apply()
end
