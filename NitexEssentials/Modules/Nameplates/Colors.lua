-- Nitex Essentials: Nameplates > Colors.
-- Recolors the health bar of hostile and neutral NPC nameplates by category. Players, friendly,
-- tapped and dead units keep Blizzard's color. Priority: (threat) > quest > boss > miniboss >
-- caster > neutral/enemy; a disabled entry is skipped.
local _, NE = ...

local M = NE:GetModule("nameplates")
local CreateFrame, C_Timer = CreateFrame, C_Timer
local UnitIsPlayer, UnitReaction, UnitIsTapDenied, UnitIsDead = UnitIsPlayer, UnitReaction, UnitIsTapDenied, UnitIsDead
local UnitClassification, UnitLevel, UnitClassBase = UnitClassification, UnitLevel, UnitClassBase
local UnitIsBossMob, UnitIsLieutenant, UnitPowerType = UnitIsBossMob, UnitIsLieutenant, UnitPowerType
local UnitIsRelatedToActiveQuest = C_QuestLog and C_QuestLog.UnitIsRelatedToActiveQuest
local IsSecret = M.IsSecret

local function Color(r, g, b) return { r = r, g = g, b = b } end

local S = M:NewSub("colors", {
	name = "Colors",
	desc = "Health bar colors by unit type.",
	defaults = {
		boss = false,     bossColor     = Color(0.75, 0.30, 0.95),
		miniboss = false, minibossColor = Color(0.55, 0.45, 1.00),
		caster = false,   casterColor   = Color(0.30, 0.60, 1.00),
		quest = false,    questColor    = Color(1.00, 0.60, 0.15),
		neutral = false,  neutralColor  = Color(0.95, 0.85, 0.25),
		enemy = false,    enemyColor    = Color(0.85, 0.20, 0.20),
	},
})

-- color = true: the row gets a swatch bound to <key>Color.
S.options = {
	{ key = "quest",    name = "Quest mob", desc = "Units tied to an active quest. Retail.", color = true },
	{ key = "boss",     name = "Boss",      desc = "Bosses (boss or skull level).", color = true },
	{ key = "miniboss", name = "Miniboss",  desc = "Lieutenants in dungeons (rare elites on Classic).", color = true },
	{ key = "caster",   name = "Casters",   desc = "Mana-using NPCs (Paladin/Mage class).", color = true },
	{ key = "neutral",  name = "Neutral",   desc = "Neutral NPCs.", color = true },
	{ key = "enemy",    name = "Enemy",     desc = "Hostile NPCs.", color = true },
}

local function DB()
	return NE.db.modules.nameplates.sub.colors
end

-- Returns v, or nil when it is secret (never compare secret values).
local function Plain(v)
	if IsSecret(v) then return nil end
	return v
end

local function IsBoss(unit)
	if Plain(UnitClassification(unit)) == "worldboss" then return true end
	if UnitIsBossMob and Plain(UnitIsBossMob(unit)) then return true end
	return Plain(UnitLevel(unit)) == -1
end

local function IsMiniboss(unit)
	if UnitIsLieutenant then return Plain(UnitIsLieutenant(unit)) == true end
	return Plain(UnitClassification(unit)) == "rareelite"
end

-- NPC classes are Warrior, Paladin, Rogue or Mage; Paladin and Mage are the mana users (casters).
-- Falls back to the power type when the class is unavailable or secret.
local CASTER_CLASS = { PALADIN = true, MAGE = true }
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0

local function IsCaster(unit)
	local class = UnitClassBase and Plain((UnitClassBase(unit)))
	if class then return CASTER_CLASS[class] == true end
	return Plain((UnitPowerType(unit))) == MANA
end

local function IsQuest(unit)
	return UnitIsRelatedToActiveQuest ~= nil and Plain(UnitIsRelatedToActiveQuest(unit)) == true
end

local function Pick(db, key)
	local c = db[key .. "Color"]
	return c.r, c.g, c.b
end

-- Diagnostics for /nenp.
function S.Debug(unit)
	return UnitClassBase and UnitClassBase(unit), UnitPowerType(unit), UnitReaction(unit, "player")
end

local function CategoryColor(unit)
	if Plain(UnitIsPlayer(unit)) ~= false then return end
	if Plain(UnitIsTapDenied(unit)) or Plain(UnitIsDead(unit)) then return end
	local reaction = Plain(UnitReaction(unit, "player"))
	if not reaction or reaction > 4 then return end
	local db = DB()
	if db.quest and IsQuest(unit) then return Pick(db, "quest") end
	if db.boss and IsBoss(unit) then return Pick(db, "boss") end
	if db.miniboss and IsMiniboss(unit) then return Pick(db, "miniboss") end
	if db.caster and IsCaster(unit) then return Pick(db, "caster") end
	if reaction == 4 then
		if db.neutral then return Pick(db, "neutral") end
	elseif db.enemy then
		return Pick(db, "enemy")
	end
end

------------------------------------------------------------------------
-- Events: quest progress changes which units count as quest mobs (coalesced).
------------------------------------------------------------------------
local events, pending

local function Flush()
	pending = false
	if S.active then M.RepaintAll() end
end

local function OnEvent(_, event, unit)
	if event == "UNIT_CLASSIFICATION_CHANGED" then
		M.RepaintUnit(unit)
	elseif not pending then
		pending = true
		C_Timer.After(0.2, Flush)
	end
end

function S:Apply()
	M.RepaintAll()
end

function S:OnEnable()
	M.HookHealthColor()
	M.CategoryColor = CategoryColor
	if not events then
		events = CreateFrame("Frame")
		events:SetScript("OnEvent", OnEvent)
	end
	events:RegisterEvent("UNIT_CLASSIFICATION_CHANGED")
	if UnitIsRelatedToActiveQuest then
		events:RegisterEvent("QUEST_LOG_UPDATE")
	end
	self:Apply()
end

function S:OnDisable()
	M.CategoryColor = nil
	if events then events:UnregisterAllEvents() end
	self:Apply()
end
