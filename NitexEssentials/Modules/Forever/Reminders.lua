-- Nitex Essentials: Forever > Reminders.
-- Out of combat, shows an icon row for missing buffs:
--   Class buff: your class's group buff (any rank, or its group version, from anyone counts).
--   Self buff:  your class's armor/shield-type self buff.
--   Campfire:   you have "Campfire Nearby" but have not picked up a camp buff yet.
-- Spells are matched by localized name (Classic ranks have different spell IDs).
-- A reminder only appears for spells you know. Click a buff icon to cast it on yourself;
-- shift-drag to move the row.
local _, NE = ...

local M = NE:GetModule("forever")
if not M then return end

local _G, CreateFrame, C_Timer, ipairs, pairs, wipe, unpack, select = _G, CreateFrame, C_Timer, ipairs, pairs, wipe, unpack, select
local UnitClass, UnitIsDeadOrGhost, UnitOnTaxi, InCombatLockdown = UnitClass, UnitIsDeadOrGhost, UnitOnTaxi, InCombatLockdown
local C_Spell, C_UnitAuras = C_Spell, C_UnitAuras

local S = M:NewSub("reminders", {
	name = "Reminders",
	desc = "Missing buff reminders out of combat. Click to cast, shift-drag to move.",
	defaults = { classBuff = false, selfBuff = false, campfire = false, point = false },
})

S.options = {
	{ key = "classBuff", name = "Class buff", desc = "Arcane Intellect, Fortitude, Mark of the Wild, Battle Shout and so on." },
	{ key = "selfBuff", name = "Self buff", desc = "Mage armor, Inner Fire, Demon Armor, Lightning Shield." },
	{ key = "campfire", name = "Campfire", desc = "A campfire is nearby and you have no camp buff yet." },
}

local function DB()
	return M:SubDB("reminders")
end

------------------------------------------------------------------------
-- Spell data (rank 1 spell IDs; names are resolved at runtime)
------------------------------------------------------------------------
-- Each group: buffs that satisfy it; `cast` = spells the player must know (first known is shown).
local CLASS_BUFF = {
	MAGE = { cast = { 1459 }, buffs = { 1459, 23028 } },             -- Arcane Intellect / Brilliance
	PRIEST = { cast = { 1243 }, buffs = { 1243, 21562 } },           -- Power Word / Prayer of Fortitude
	DRUID = { cast = { 1126 }, buffs = { 1126, 21849 } },            -- Mark / Gift of the Wild
	WARRIOR = { cast = { 6673 }, buffs = { 6673 } },                 -- Battle Shout
}
local SELF_BUFF = {
	MAGE = { cast = { 6117, 7302, 168 }, buffs = { 6117, 7302, 168 } }, -- Mage / Ice / Frost Armor
	PRIEST = { cast = { 588 }, buffs = { 588 } },                       -- Inner Fire
	WARLOCK = { cast = { 706, 687 }, buffs = { 706, 687 } },            -- Demon Armor / Skin
	SHAMAN = { cast = { 324 }, buffs = { 324 } },                       -- Lightning Shield
}
local CAMPFIRE_ICON_SPELL = 818 -- Basic Campfire
local CAMPFIRE_NEARBY = "Campfire Nearby"
-- Camp auras that are not camp buffs (the 1 minute sit countdown).
local CAMP_IGNORE = { ["Campfire Nearby"] = true, ["Welcoming Campfire"] = true }

local GetSpellName = (C_Spell and C_Spell.GetSpellName) or function(id) return (_G.GetSpellInfo(id)) end
local GetSpellTexture = (C_Spell and C_Spell.GetSpellTexture) or _G.GetSpellTexture
local IsKnown = _G.IsPlayerSpell or _G.IsSpellKnown

local function KnownSpell(group)
	if not group or not IsKnown then return end
	for _, id in ipairs(group.cast) do
		if IsKnown(id) then return id end
	end
end

------------------------------------------------------------------------
-- Player buffs (names, rebuilt per scan)
------------------------------------------------------------------------
local have = {}

local function ScanBuffs()
	wipe(have)
	for i = 1, 40 do
		local name
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local a = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
			name = a and a.name
		else
			name = _G.UnitBuff("player", i)
		end
		if not name then break end
		have[name] = true
	end
end

local function HasAny(group)
	for _, id in ipairs(group.buffs) do
		local n = GetSpellName(id)
		if n and have[n] then return true end
	end
	return false
end

-- Diagnostics: /run NitexEssentials.ForeverAuras()
function NE.ForeverAuras()
	for i = 1, 40 do
		local name, id
		if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
			local a = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
			if a then name, id = a.name, a.spellId end
		else
			local r = { _G.UnitBuff("player", i) }
			name, id = r[1], r[10]
		end
		if not name then break end
		NE:Print("%s (%s)", name, tostring(id))
	end
end

------------------------------------------------------------------------
-- Display: a centered row of icons. Buff icons are secure buttons that cast the
-- spell on yourself; the campfire icon is display only. Secure frames are only
-- touched out of combat (the row is hidden on PLAYER_REGEN_DISABLED, before lockdown).
------------------------------------------------------------------------
local ICON, GAP = 40, 8
local row, buttons, camp

local function SavePoint()
	local p, _, rp, x, y = row:GetPoint()
	DB().point = { p, rp, x, y }
end

local function Restore()
	row:ClearAllPoints()
	local pt = DB().point
	if pt then
		row:SetPoint(pt[1], _G.UIParent, pt[2], pt[3], pt[4])
	else
		row:SetPoint("CENTER", _G.UIParent, "CENTER", 0, 180)
	end
end

local function DragStart()
	if IsShiftKeyDown() and not InCombatLockdown() then row:StartMoving() end
end

local function DragStop()
	row:StopMovingOrSizing()
	SavePoint()
end

local function ShowTooltip(self)
	if not self.spellId then return end
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetSpellByID(self.spellId)
	GameTooltip:Show()
end

local function HideTooltip()
	GameTooltip:Hide()
end

local function Icon(b)
	local T = NE.Theme
	b:SetSize(ICON, ICON)
	T.Skin(b, T.colors.bg, T.colors.accent)
	b.tex = b:CreateTexture(nil, "ARTWORK")
	b.tex:SetPoint("TOPLEFT", 1, -1)
	b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
	b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", DragStart)
	b:SetScript("OnDragStop", DragStop)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", HideTooltip)
	b:Hide()
	return b
end

local function GetRow()
	if row then return row end
	local tpl = NE.Theme.BACKDROP_TEMPLATE
	row = CreateFrame("Frame", "NitexForeverReminders", _G.UIParent)
	row:SetSize(ICON, ICON)
	row:SetMovable(true)
	row:SetClampedToScreen(true)
	buttons = {}
	for i = 1, 2 do
		local b = Icon(CreateFrame("Button", nil, row, tpl and ("SecureActionButtonTemplate, " .. tpl) or "SecureActionButtonTemplate"))
		b:RegisterForClicks("AnyUp", "AnyDown") -- the template filters by ActionButtonUseKeyDown
		b:SetAttribute("type", "spell")
		b:SetAttribute("unit", "player")
		buttons[i] = b
	end
	camp = Icon(CreateFrame("Frame", nil, row, tpl))
	camp:EnableMouse(true)
	Restore()
	row:Hide()
	return row
end

local list, shown, used = {}, 0, 0

-- Out of combat only (sets secure attributes).
local function AddSpell(spellId)
	used = used + 1
	local b = buttons[used]
	b.spellId = spellId
	b.tex:SetTexture(GetSpellTexture(spellId))
	b:SetAttribute("spell", GetSpellName(spellId))
	shown = shown + 1
	list[shown] = b
end

local function AddCamp()
	camp.spellId = CAMPFIRE_ICON_SPELL
	camp.tex:SetTexture(GetSpellTexture(CAMPFIRE_ICON_SPELL))
	shown = shown + 1
	list[shown] = camp
end

local function Layout()
	for i = used + 1, #buttons do buttons[i]:Hide() end
	camp:SetShown(list[shown] == camp)
	if shown == 0 then return row:Hide() end
	row:SetWidth(shown * ICON + (shown - 1) * GAP)
	for i = 1, shown do
		local b = list[i]
		b:ClearAllPoints()
		b:SetPoint("LEFT", row, "LEFT", (i - 1) * (ICON + GAP), 0)
		b:Show()
	end
	row:Show()
end

------------------------------------------------------------------------
-- Check
------------------------------------------------------------------------
local class = select(2, UnitClass("player"))

-- Camp buffs are unknown by name; any buff gained while "Campfire Nearby" is up and
-- that was not there before counts as picked up. Reset when the campfire is gone.
local campBaseline, campGot = nil, false

local function CampfireMissing()
	if not have[CAMPFIRE_NEARBY] then
		campBaseline, campGot = nil, false
		return false
	end
	if campGot then return false end
	if not campBaseline then
		campBaseline = {}
		for n in pairs(have) do campBaseline[n] = true end
		return true
	end
	for n in pairs(have) do
		if not campBaseline[n] and not CAMP_IGNORE[n] then campGot = true; return false end
	end
	return true
end

local function Check()
	if not S.active then return end
	local db = DB()
	if InCombatLockdown() then return end -- secure buttons are locked; shown again on PLAYER_REGEN_ENABLED
	GetRow()
	shown, used = 0, 0
	if UnitIsDeadOrGhost("player") or (UnitOnTaxi and UnitOnTaxi("player")) then
		return Layout()
	end
	ScanBuffs()
	if db.classBuff then
		local g = CLASS_BUFF[class]
		local id = KnownSpell(g)
		if id and not HasAny(g) then AddSpell(id) end
	end
	if db.selfBuff then
		local g = SELF_BUFF[class]
		local id = KnownSpell(g)
		if id and not HasAny(g) then AddSpell(id) end
	end
	if db.campfire and CampfireMissing() then
		AddCamp()
	end
	Layout()
end

------------------------------------------------------------------------
-- Events (aura changes batched to one check per 0.2s)
------------------------------------------------------------------------
local events, pending

local function Flush()
	pending = false
	Check()
end

local function Queue()
	if not pending then
		pending = true
		C_Timer.After(0.2, Flush)
	end
end

local function OnEvent(_, event)
	if event == "PLAYER_REGEN_DISABLED" then
		if row then row:Hide() end
	else
		Queue()
	end
end

local EVENTS = {
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED",
	"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST",
}

function S:Apply()
	if not events then return end
	events:UnregisterAllEvents()
	local db = DB()
	if db.classBuff or db.selfBuff or db.campfire then
		for _, e in ipairs(EVENTS) do
			pcall(events.RegisterEvent, events, e)
		end
		events:RegisterUnitEvent("UNIT_AURA", "player")
		if row and not InCombatLockdown() then Restore() end
		Check()
	elseif row and not InCombatLockdown() then
		row:Hide()
	end
end

function S:OnEnable()
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	self:Apply()
end

function S:OnDisable()
	if events then events:UnregisterAllEvents() end
	pending = false
	campBaseline, campGot = nil, false
	if row and not InCombatLockdown() then row:Hide() end
end
