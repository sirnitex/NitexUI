-- Nitex Essentials: Interface > Character Panel.
-- Item level, enchant and gems next to every equipped item, and the exact (decimal) average
-- item level from the API. Optional on the inspect frame. Events are only registered while
-- the character/inspect paper doll is visible; updates are coalesced into one timer.
local _, NE = ...

local M = NE:GetModule("interface")
local _G, ipairs, pairs, format, tonumber, strmatch, gsub, wipe = _G, ipairs, pairs, string.format, tonumber, string.match, string.gsub, wipe
local CreateFrame, hooksecurefunc, GetInventoryItemLink, GetInventoryItemQuality = CreateFrame, hooksecurefunc, GetInventoryItemLink, GetInventoryItemQuality
local C_Timer, C_Item, C_TooltipInfo, C_PaperDollInfo = C_Timer, C_Item, C_TooltipInfo, C_PaperDollInfo

local S = M:NewSub("character", {
	name = "Character Panel",
	desc = "Item level, enchants and gems on the character panel.",
	defaults = { inspect = false },
})

S.options = {
	{ key = "inspect", name = "Inspect frame", desc = "Show the same info when inspecting other players." },
}

-- { slot name, inventory slot id, text direction (1 = right of the button, -1 = left) }
local SLOTS = {
	{ "Head", 1, 1 }, { "Neck", 2, 1 }, { "Shoulder", 3, 1 }, { "Back", 15, 1 }, { "Chest", 5, 1 },
	{ "Shirt", 4, 1 }, { "Tabard", 19, 1 }, { "Wrist", 9, 1 },
	{ "Hands", 10, -1 }, { "Waist", 6, -1 }, { "Legs", 7, -1 }, { "Feet", 8, -1 },
	{ "Finger0", 11, -1 }, { "Finger1", 12, -1 }, { "Trinket0", 13, -1 }, { "Trinket1", 14, -1 },
	{ "MainHand", 16, -1 }, { "SecondaryHand", 17, 1 }, { "Ranged", 18, 1 },
}
local NO_ILVL = { [4] = true, [19] = true } -- shirt, tabard
local MAX_GEMS = 4
local ENCHANT_COLOR = { 0.12, 1, 0.12 }
local MISSING_COLOR = { 0.85, 0.33, 0.31 }
local ENCHANT_WIDTH = 120
-- Retail (Midnight) enchantable slots; off hand only when it is a weapon.
local ENCHANTABLE = { [1] = true, [3] = true, [5] = true, [7] = true, [8] = true, [11] = true, [12] = true, [16] = true, [17] = "weapon" }

local function Want(key)
	return S.active and M:SubDB("character")[key] == true
end

------------------------------------------------------------------------
-- API wrappers (feature-checked for Retail / Classic Era)
------------------------------------------------------------------------
local GetDetailedItemLevelInfo = (C_Item and C_Item.GetDetailedItemLevelInfo) or _G.GetDetailedItemLevelInfo
local GetItemQualityColor = (C_Item and C_Item.GetItemQualityColor) or _G.GetItemQualityColor
local GetItemIconByID = (C_Item and C_Item.GetItemIconByID) or _G.GetItemIcon
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local LINE = Enum and Enum.TooltipDataLineType
local LINE_ENCHANT = LINE and LINE.ItemEnchantmentPermanent
local LINE_SOCKET = LINE and LINE.GemSocket

-- "Enchanted: %s" -> "^Enchanted: (.+)$"
local ENCHANT_PATTERN
if _G.ENCHANTED_TOOLTIP_LINE then
	local p = gsub(_G.ENCHANTED_TOOLTIP_LINE, "([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	p = gsub(p, "%%s", "(.+)")
	ENCHANT_PATTERN = "^" .. p .. "$"
end

local function ItemLevel(unit, slot, link)
	if unit == "player" and C_Item and C_Item.GetCurrentItemLevel and ItemLocation then
		local loc = ItemLocation:CreateFromEquipmentSlot(slot)
		if loc and loc:IsValid() then
			local lvl = C_Item.GetCurrentItemLevel(loc)
			if lvl then return lvl end
		end
	end
	if GetDetailedItemLevelInfo then
		local lvl = GetDetailedItemLevelInfo(link)
		if lvl then return lvl end
	end
	return GetItemInfo and select(4, GetItemInfo(link))
end

-- "Enchant Shoulders - Stat & Stat" -> "Stat & Stat"; drops texture/atlas markup.
local function ShortEnchant(text)
	text = gsub(text, "|A.-|a", "")
	text = gsub(text, "|T.-|t", "")
	text = gsub(text, "^Enchant [^%-]-%- ", "")
	text = gsub(text, "^%s+", "")
	return text
end

-- Fills gems (array of { icon, empty }) and returns the enchant text (or nil).
local function ScanItem(unit, slot, link, gems)
	wipe(gems)
	local enchant
	local data = C_TooltipInfo and C_TooltipInfo.GetInventoryItem and C_TooltipInfo.GetInventoryItem(unit, slot)
	if data and data.lines then
		for _, line in ipairs(data.lines) do
			local text = line.leftText
			if LINE_SOCKET and line.type == LINE_SOCKET then
				if #gems < MAX_GEMS then
					if line.gemIcon then
						gems[#gems + 1] = line.gemIcon
					else
						gems[#gems + 1] = "Interface\\ItemSocketingFrame\\UI-EmptySocket-" .. (line.socketType or "Prismatic")
					end
				end
			elseif not enchant and text and ((LINE_ENCHANT and line.type == LINE_ENCHANT) or (ENCHANT_PATTERN and strmatch(text, ENCHANT_PATTERN))) then
				enchant = ShortEnchant(ENCHANT_PATTERN and strmatch(text, ENCHANT_PATTERN) or text)
			end
		end
		return enchant, true
	end
	-- No tooltip data API: filled gems from the item link (fields 3-6).
	local s = strmatch(link, "item:([%-%d:]+)")
	if s and GetItemIconByID then
		local i = 0
		for field in (s .. ":"):gmatch("([^:]*):") do
			i = i + 1
			if i > 6 then break end
			local id = i >= 3 and tonumber(field)
			if id and id > 0 then
				gems[#gems + 1] = GetItemIconByID(id)
			end
		end
	end
end

------------------------------------------------------------------------
-- Overlays (one per slot button, created on first use)
------------------------------------------------------------------------
local overlays = { player = {}, inspect = {} } -- [set][slotId] = overlay
local gemBuf = {}

-- Layout per slot (inner side, toward the model):
--   row 1: item level, then gem icons
--   row 2: enchant (shortened) or "Missing enchant"
local function CreateOverlay(button, dir)
	local o = {}
	local font = STANDARD_TEXT_FONT -- Blizzard's default on the paper doll
	local side, anchor, x = "LEFT", "TOPRIGHT", 6
	if dir < 0 then side, anchor, x = "RIGHT", "TOPLEFT", -6 end
	local corner = "TOP" .. side

	o.ilvl = button:CreateFontString(nil, "OVERLAY")
	o.ilvl:SetFont(font, 12, "OUTLINE")
	o.ilvl:SetPoint(corner, button, anchor, x, -3)

	o.gems = {}
	local prev = o.ilvl
	for i = 1, MAX_GEMS do
		local g = button:CreateTexture(nil, "OVERLAY")
		g:SetSize(12, 12)
		g:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		if dir > 0 then
			g:SetPoint("LEFT", prev, "RIGHT", i == 1 and 4 or 2, 0)
		else
			g:SetPoint("RIGHT", prev, "LEFT", i == 1 and -4 or -2, 0)
		end
		g:Hide()
		o.gems[i] = g
		prev = g
	end

	-- Width keeps the left and right columns from meeting over the model.
	o.ench = button:CreateFontString(nil, "OVERLAY")
	o.ench:SetFont(font, 10, "OUTLINE")
	o.ench:SetWidth(ENCHANT_WIDTH)
	o.ench:SetWordWrap(false)
	o.ench:SetJustifyH(side)
	o.ench:SetPoint(corner, button, anchor, x, -19)
	return o
end

local function HideOverlay(o)
	o.ilvl:SetText("")
	o.ench:SetText("")
	for i = 1, MAX_GEMS do o.gems[i]:Hide() end
end

local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
local WEAPON_CLASS = Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2

-- Only on Retail (tooltip data available); the list is for the current expansion.
local function CanEnchant(id, link)
	local rule = ENCHANTABLE[id]
	if rule ~= "weapon" then return rule == true end
	if not GetItemInfoInstant then return false end
	local _, _, _, _, _, classID = GetItemInfoInstant(link)
	return classID == WEAPON_CLASS
end

local function UpdateSlot(set, prefix, unit, info)
	local button = _G[prefix .. info[1] .. "Slot"]
	if not button then return end
	local id = info[2]
	local o = overlays[set][id]
	if not o then
		o = CreateOverlay(button, info[3])
		overlays[set][id] = o
	end
	local link = unit and GetInventoryItemLink(unit, id)
	if not link then
		HideOverlay(o)
		return
	end

	local lvl = not NO_ILVL[id] and ItemLevel(unit, id, link)
	if lvl and lvl > 1 then
		local q = GetInventoryItemQuality(unit, id)
		local r, g, b = 1, 1, 1
		if q and GetItemQualityColor then r, g, b = GetItemQualityColor(q) end
		o.ilvl:SetTextColor(r, g, b)
		o.ilvl:SetText(lvl)
	else
		o.ilvl:SetText("")
	end

	local enchant, scanned = ScanItem(unit, id, link, gemBuf)
	if enchant and enchant ~= "" then
		o.ench:SetTextColor(ENCHANT_COLOR[1], ENCHANT_COLOR[2], ENCHANT_COLOR[3])
		o.ench:SetText(enchant)
	elseif scanned and CanEnchant(id, link) then
		o.ench:SetTextColor(MISSING_COLOR[1], MISSING_COLOR[2], MISSING_COLOR[3])
		o.ench:SetText("Missing enchant")
	else
		o.ench:SetText("")
	end
	for i = 1, MAX_GEMS do
		local tex = gemBuf[i]
		local g = o.gems[i]
		if tex then
			g:SetTexture(tex)
			g:Show()
		else
			g:Hide()
		end
	end
end

local function HideSet(set)
	for _, o in pairs(overlays[set]) do HideOverlay(o) end
end

------------------------------------------------------------------------
-- Average item level
------------------------------------------------------------------------
local GetAverageItemLevel = _G.GetAverageItemLevel
local charLabel, inspectLabel

local function Label(parent, anchor)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(STANDARD_TEXT_FONT, 14, "OUTLINE")
	local c = NE.Theme.colors.accent
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetPoint("TOP", anchor, "TOP", 0, -6)
	return fs
end

-- Retail: rewrite Blizzard's item level stat with decimals.
local function OnSetItemLevel(statFrame, unit)
	if not S.active or unit ~= "player" or not GetAverageItemLevel or not statFrame.Value then return end
	local _, equipped = GetAverageItemLevel()
	if equipped then statFrame.Value:SetText(format("%.2f", equipped)) end
end

local statsHooked
local function UpdateCharacterAverage()
	if _G.PaperDollFrame_SetItemLevel then
		if not statsHooked then
			statsHooked = true
			hooksecurefunc("PaperDollFrame_SetItemLevel", OnSetItemLevel)
		end
		-- Rewrite the visible value directly; Blizzard's own refresh goes through the hook.
		-- (Never call PaperDollFrame_UpdateStats from here: it taints the character frame.)
		local stat = _G.CharacterStatsPane and _G.CharacterStatsPane.ItemLevelFrame
		if stat and _G.PaperDollFrame:IsVisible() then OnSetItemLevel(stat, "player") end
		return
	end
	-- Classic Era: own label on the model.
	if not GetAverageItemLevel then return end
	if not charLabel then
		charLabel = Label(_G.PaperDollFrame, _G.CharacterModelFrame or _G.PaperDollFrame)
	end
	local _, equipped = GetAverageItemLevel()
	charLabel:SetText(S.active and equipped and format("Item Level %.2f", equipped) or "")
end

local function UpdateInspectAverage(unit)
	local api = C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel
	if not api then return end
	if not inspectLabel then
		local pdf = _G.InspectPaperDollFrame
		local view = pdf.ViewButton or _G.InspectPaperDollFrameViewButton
		inspectLabel = Label(pdf, _G.InspectModelFrame or pdf)
		if view then
			-- Top right, next to "View in Dressing Room".
			inspectLabel:ClearAllPoints()
			inspectLabel:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
			inspectLabel:SetPoint("LEFT", view, "RIGHT", 10, 0)
		end
	end
	local lvl = unit and Want("inspect") and api(unit)
	inspectLabel:SetText(lvl and lvl > 0 and format("iLvl %.2f", lvl) or "")
end

------------------------------------------------------------------------
-- Updates and events
------------------------------------------------------------------------
local ev
local pendingChar, pendingInspect, timerQueued

local function CharVisible()
	return S.active and _G.PaperDollFrame and _G.PaperDollFrame:IsVisible()
end

local function InspectVisible()
	return Want("inspect") and _G.InspectPaperDollFrame and _G.InspectPaperDollFrame:IsVisible()
end

local function InspectUnit()
	return _G.InspectFrame and _G.InspectFrame.unit
end

local function UpdateCharacter()
	for _, info in ipairs(SLOTS) do UpdateSlot("player", "Character", "player", info) end
	UpdateCharacterAverage()
end

local function UpdateInspect()
	local unit = InspectUnit()
	for _, info in ipairs(SLOTS) do UpdateSlot("inspect", "Inspect", unit, info) end
	UpdateInspectAverage(unit)
end

local function RunPending()
	timerQueued = false
	if pendingChar and CharVisible() then UpdateCharacter() end
	if pendingInspect and InspectVisible() then UpdateInspect() end
	pendingChar, pendingInspect = false, false
end

local function Queue(char, inspect)
	pendingChar = pendingChar or char
	pendingInspect = pendingInspect or inspect
	if not timerQueued then
		timerQueued = true
		C_Timer.After(0.1, RunPending)
	end
end

local function SetEvents()
	local c, i = CharVisible(), InspectVisible()
	local function Reg(event, on)
		-- pcall: not every event exists on Classic Era.
		pcall(on and ev.RegisterEvent or ev.UnregisterEvent, ev, event)
	end
	Reg("PLAYER_EQUIPMENT_CHANGED", c)
	Reg("UNIT_INVENTORY_CHANGED", c)
	Reg("SOCKET_INFO_UPDATE", c)
	Reg("INSPECT_READY", i)
	Reg("GET_ITEM_INFO_RECEIVED", c or i)
end

local HookInspect

local function OnEvent(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == "Blizzard_InspectUI" then
			ev:UnregisterEvent("ADDON_LOADED")
			HookInspect()
		end
	elseif event == "INSPECT_READY" then
		Queue(false, true)
	elseif event == "GET_ITEM_INFO_RECEIVED" then
		Queue(true, true)
	elseif event ~= "UNIT_INVENTORY_CHANGED" or arg1 == "player" then
		Queue(true, false)
	end
end

local function OnCharShow()
	if not S.active then return end
	SetEvents()
	UpdateCharacter()
end

local function OnInspectShow()
	if not S.active then return end
	SetEvents()
	if InspectVisible() then UpdateInspect() end
end

local function OnHide()
	if S.active then SetEvents() end
end

local charHooked, inspectHooked

function HookInspect()
	local f = _G.InspectPaperDollFrame
	if inspectHooked or not f then return end
	inspectHooked = true
	f:HookScript("OnShow", OnInspectShow)
	f:HookScript("OnHide", OnHide)
end

function S:Apply()
	if not ev then
		ev = CreateFrame("Frame")
		ev:SetScript("OnEvent", OnEvent)
	end
	if not self.active then
		ev:UnregisterAllEvents()
		HideSet("player")
		HideSet("inspect")
		if charLabel then charLabel:SetText("") end
		if inspectLabel then inspectLabel:SetText("") end
		-- Blizzard's own item level text comes back on its next stats refresh.
		return
	end

	if not charHooked and _G.PaperDollFrame then
		charHooked = true
		_G.PaperDollFrame:HookScript("OnShow", OnCharShow)
		_G.PaperDollFrame:HookScript("OnHide", OnHide)
	end
	if _G.InspectPaperDollFrame then
		HookInspect()
	elseif not inspectHooked then
		ev:RegisterEvent("ADDON_LOADED")
	end

	SetEvents()
	if CharVisible() then UpdateCharacter() end
	if InspectVisible() then
		UpdateInspect()
	else
		HideSet("inspect")
		if inspectLabel then inspectLabel:SetText("") end
	end
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
