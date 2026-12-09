-- Nitex Essentials: Interface > Data Bar.
-- A movable bar (Blizzard tooltip look) with info elements in a user-defined order.
-- Moved in Edit Mode (Retail) or while "Unlock" is on; snaps to the screen and to Edit Mode
-- frames. Events are registered only for enabled elements; a 1s ticker runs only while
-- FPS, latency or the clock is shown. With "Mouseover" the bar is invisible (alpha 0) until
-- the mouse is over it; only then does the bar take mouse input.
local _, NE = ...

local M = NE:GetModule("interface")
local _G, ipairs, pairs, format, floor, abs, concat, wipe = _G, ipairs, pairs, string.format, math.floor, math.abs, table.concat, wipe
local CreateFrame, GetFramerate, GetNetStats, GetMoney, date = CreateFrame, GetFramerate, GetNetStats, GetMoney, date
local GetInventoryItemDurability, C_Timer = GetInventoryItemDurability, C_Timer

local S = M:NewSub("databar", {
	name = "Data Bar",
	desc = "A movable bar with FPS, latency, gold, durability and more.",
	defaults = {
		unlock = false,
		mouseover = false,
		width = 400,
		height = 24,
		anchor = "TOP", x = 0, y = -8,
		order = "",
		elements = {
			fps = false, ms = false, durability = false, gold = false, bags = false,
			ilvl = false, currency = false, clock = false, guild = false, friends = false,
		},
	},
})

S.options = {
	{ key = "unlock", name = "Unlock", desc = "Drag the bar without Edit Mode. Snaps to the screen and Edit Mode frames." },
	{ key = "mouseover", name = "Mouseover", desc = "Hide the bar until the mouse is over it." },
}

S.SIZE = {
	-- max may be a function (evaluated when the options page is built).
	{ key = "width", name = "Width", desc = "Bar width in pixels (up to the screen width).", min = 50, max = function() return math.floor(UIParent:GetWidth()) end, step = 1 },
	{ key = "height", name = "Height", desc = "Bar height in pixels.", min = 10, max = 100, step = 1 },
}

S.ELEMENTS = {
	{ key = "fps", name = "FPS", desc = "Frames per second." },
	{ key = "ms", name = "Latency", desc = "World latency in ms." },
	{ key = "durability", name = "Durability", desc = "Most worn equipped item." },
	{ key = "gold", name = "Gold", desc = "Gold on this character." },
	{ key = "bags", name = "Bag space", desc = "Free bag slots." },
	{ key = "ilvl", name = "Item level", desc = "Average equipped item level." },
	{ key = "currency", name = "Currencies", desc = "Currencies tracked on the backpack." },
	{ key = "clock", name = "Clock", desc = "Local time." },
	{ key = "guild", name = "Guild", desc = "Guild members online." },
	{ key = "friends", name = "Friends", desc = "Friends online (WoW and Battle.net)." },
}

local known = {}
for _, e in ipairs(S.ELEMENTS) do known[e.key] = true end

local function DB()
	return M:SubDB("databar")
end

------------------------------------------------------------------------
-- Order (stored as "fps,ms,..." so profile defaults never merge into it)
------------------------------------------------------------------------
local orderCache, orderSource = {}, nil

function S.GetOrder()
	local src = DB().order
	if src == orderSource then return orderCache end
	orderSource = src
	wipe(orderCache)
	local seen = {}
	for key in (src .. ","):gmatch("([^,]*),") do
		if known[key] and not seen[key] then
			seen[key] = true
			orderCache[#orderCache + 1] = key
		end
	end
	for _, e in ipairs(S.ELEMENTS) do
		if not seen[e.key] then orderCache[#orderCache + 1] = e.key end
	end
	return orderCache
end

function S.MoveElement(key, delta)
	local order = S.GetOrder()
	for i, k in ipairs(order) do
		if k == key then
			local j = i + delta
			if j < 1 or j > #order then return end
			local copy = {}
			for n, v in ipairs(order) do copy[n] = v end
			copy[i], copy[j] = copy[j], copy[i]
			DB().order = concat(copy, ",")
			return
		end
	end
end

------------------------------------------------------------------------
-- Element values
------------------------------------------------------------------------
local DIM = "|cff9aa3b2"
local GOLD_ICON = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local C_Container, C_CurrencyInfo, C_FriendList, C_GuildInfo = C_Container, C_CurrencyInfo, C_FriendList, C_GuildInfo
local GetFreeSlots = (C_Container and C_Container.GetContainerNumFreeSlots) or _G.GetContainerNumFreeSlots
local GetBackpackCurrency = (C_CurrencyInfo and C_CurrencyInfo.GetBackpackCurrencyInfo) or _G.GetBackpackCurrencyInfo
local BreakUp = _G.BreakUpLargeNumbers or tostring

local last = {} -- last numeric value per ticker element (skip unchanged SetText)

local VALUE = {}

function VALUE.fps()
	local v = floor(GetFramerate() + 0.5)
	if last.fps == v then return end
	last.fps = v
	return v .. DIM .. " fps|r"
end

function VALUE.ms()
	local _, _, _, world = GetNetStats()
	if last.ms == world then return end
	last.ms = world
	return world .. DIM .. " ms|r"
end

function VALUE.clock()
	local v = date("%H:%M")
	if last.clock == v then return end
	last.clock = v
	return v
end

function VALUE.gold()
	return BreakUp(floor(GetMoney() / 10000)) .. GOLD_ICON
end

-- Lowest current/max among equipped items with durability.
function VALUE.durability()
	local low
	for slot = 1, 19 do
		local cur, max = GetInventoryItemDurability(slot)
		if cur and max and max > 0 then
			local pct = cur / max
			if not low or pct < low then low = pct end
		end
	end
	if not low then return DIM .. "Dur|r -" end
	local color = low <= 0.25 and "|cffd9534f" or low <= 0.5 and "|cffe6b84a" or "|cffe8e6e1"
	return color .. floor(low * 100) .. "%|r" .. DIM .. " dur|r"
end

function VALUE.bags()
	if not GetFreeSlots then return "" end
	local free = 0
	for bag = 0, _G.NUM_BAG_SLOTS or 4 do
		free = free + (GetFreeSlots(bag) or 0)
	end
	return free .. DIM .. " bags|r"
end

function VALUE.ilvl()
	if not _G.GetAverageItemLevel then return "" end
	local _, equipped = _G.GetAverageItemLevel()
	return format("%.2f", equipped or 0) .. DIM .. " ilvl|r"
end

function VALUE.currency()
	if not GetBackpackCurrency then return "" end
	local parts = {}
	for i = 1, _G.MAX_WATCHED_TOKENS or 3 do
		local info = GetBackpackCurrency(i)
		if not info then break end
		local icon, qty = info.iconFileID, info.quantity
		if icon and qty then
			parts[#parts + 1] = BreakUp(qty) .. "|T" .. icon .. ":0:0:2:0|t"
		end
	end
	return #parts > 0 and concat(parts, "  ") or DIM .. "No currencies|r"
end

function VALUE.guild()
	if not _G.IsInGuild() then return DIM .. "No guild|r" end
	local _, online = _G.GetNumGuildMembers()
	return (online or 0) .. DIM .. " guild|r"
end

function VALUE.friends()
	local n = 0
	if C_FriendList and C_FriendList.GetNumOnlineFriends then
		n = C_FriendList.GetNumOnlineFriends() or 0
	end
	if _G.BNGetNumFriends then
		local _, bnOnline = _G.BNGetNumFriends()
		n = n + (bnOnline or 0)
	end
	return n .. DIM .. " friends|r"
end

local EVENTS = {
	durability = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED" },
	gold = { "PLAYER_MONEY" },
	bags = { "BAG_UPDATE_DELAYED" },
	ilvl = { "PLAYER_EQUIPMENT_CHANGED", "PLAYER_AVG_ITEM_LEVEL_UPDATE" },
	currency = { "CURRENCY_DISPLAY_UPDATE" },
	guild = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE" },
	friends = { "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE" },
}
local TICKER = { fps = true, ms = true, clock = true }

------------------------------------------------------------------------
-- Frame
------------------------------------------------------------------------
local bar, mover, ticker
local texts = {}   -- [key] = FontString
local visible = {} -- ordered keys currently shown
local byEvent = {} -- [event] = { keys }
local editMode = false

local function SetText(key)
	local fs = texts[key]
	local v = fs and VALUE[key]()
	if v then fs:SetText(v) end
end

local function Tick()
	for _, key in ipairs(visible) do
		if TICKER[key] then SetText(key) end
	end
end

local function OnEvent(_, event)
	if event == "PLAYER_ENTERING_WORLD" then
		for _, key in ipairs(visible) do SetText(key) end
		return
	end
	local keys = byEvent[event]
	if keys then
		for _, key in ipairs(keys) do SetText(key) end
	end
end

-- Mouseover: hidden unless the mouse is over the bar (always shown in Edit Mode / Unlock).
local function UpdateAlpha()
	if not bar then return end
	local db = DB()
	local fade = S.active and db.mouseover == true and not (editMode or db.unlock == true)
	bar:EnableMouse(fade)
	bar:SetAlpha((not fade or bar:IsMouseOver()) and 1 or 0)
end

local function CreateBar()
	local tpl = "TooltipBackdropTemplate"
	local hasTpl = C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(tpl)
	bar = CreateFrame("Frame", "NitexEssentialsDataBar", UIParent, hasTpl and tpl or NE.Theme.BACKDROP_TEMPLATE)
	if not hasTpl and bar.SetBackdrop then
		bar:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		bar:SetBackdropColor(0.06, 0.06, 0.1, 0.9)
		bar:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
	end
	bar:SetFrameStrata("MEDIUM")
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)
	bar:SetScript("OnEvent", OnEvent)
	bar:SetScript("OnEnter", function(self) self:SetAlpha(1) end)
	bar:SetScript("OnLeave", UpdateAlpha)
end

local function GetText(key)
	local fs = texts[key]
	if not fs then
		fs = bar:CreateFontString(nil, "OVERLAY")
		fs:SetFont(STANDARD_TEXT_FONT, 12, "")
		fs:SetTextColor(0.910, 0.902, 0.882)
		fs:SetJustifyH("CENTER")
		fs:SetWordWrap(false)
		texts[key] = fs
	end
	return fs
end

local function Place()
	local db = DB()
	bar:ClearAllPoints()
	bar:SetPoint(db.anchor or "TOP", UIParent, db.anchor or "TOP", db.x or 0, db.y or 0)
end

------------------------------------------------------------------------
-- Moving and snapping
------------------------------------------------------------------------
local SNAP = 10

local function Rect(f)
	local l, r, b, t = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop()
	if not (l and r and b and t) then return end
	local s = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return l * s, r * s, b * s, t * s
end

-- Smallest offset (within SNAP) that aligns one of ours to one of theirs.
local function Best(cur, ...)
	for i = 1, select("#", ...), 2 do
		local d = select(i + 1, ...) - select(i, ...)
		if abs(d) <= SNAP and (not cur or abs(d) < abs(cur)) then cur = d end
	end
	return cur
end

local function SnapEnabled()
	local emf = _G.EditModeManagerFrame
	if editMode and emf and emf.IsSnapEnabled then return emf:IsSnapEnabled() end
	return true
end

local function SaveAndSnap()
	local l, r, b, t = Rect(bar)
	if not l then return end
	local W, H = UIParent:GetWidth(), UIParent:GetHeight()
	if SnapEnabled() then
		local cx, cy = (l + r) / 2, (b + t) / 2
		-- Screen: edges and center.
		local dx = Best(nil, l, 0, r, W, cx, W / 2)
		local dy = Best(nil, b, 0, t, H, cy, H / 2)
		-- Edit Mode frames: edge to edge, edge alignment and center, when close on the other axis.
		local emf = _G.EditModeManagerFrame
		local frames = emf and emf.registeredSystemFrames
		if frames then
			for _, f in ipairs(frames) do
				if f ~= bar and f:IsVisible() then
					local fl, fr, fb, ft = Rect(f)
					if fl then
						if b <= ft + SNAP and t >= fb - SNAP then
							dx = Best(dx, l, fr, r, fl, l, fl, r, fr, cx, (fl + fr) / 2)
						end
						if l <= fr + SNAP and r >= fl - SNAP then
							dy = Best(dy, b, ft, t, fb, b, fb, t, ft, cy, (fb + ft) / 2)
						end
					end
				end
			end
		end
		l, r, b, t = l + (dx or 0), r + (dx or 0), b + (dy or 0), t + (dy or 0)
	end
	local db = DB()
	db.anchor = "CENTER"
	db.x = floor((l + r) / 2 - W / 2 + 0.5)
	db.y = floor((b + t) / 2 - H / 2 + 0.5)
	Place()
end

local function CreateMover()
	mover = CreateFrame("Frame", nil, bar)
	mover:SetAllPoints()
	mover:SetFrameLevel(bar:GetFrameLevel() + 10)
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	local fill = mover:CreateTexture(nil, "OVERLAY")
	fill:SetAllPoints()
	fill:SetColorTexture(0.25, 0.55, 1, 0.35)
	local label = mover:CreateFontString(nil, "OVERLAY")
	label:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
	label:SetPoint("CENTER")
	label:SetText("Nitex Data Bar")
	mover:SetScript("OnDragStart", function() bar:StartMoving() end)
	mover:SetScript("OnDragStop", function()
		bar:StopMovingOrSizing()
		if bar.SetUserPlaced then bar:SetUserPlaced(false) end
		SaveAndSnap()
	end)
end

------------------------------------------------------------------------
-- Build / apply
------------------------------------------------------------------------
local function Layout()
	local db = DB()
	bar:SetSize(db.width, db.height)
	for _, fs in pairs(texts) do fs:Hide() end
	wipe(visible)
	for _, key in ipairs(S.GetOrder()) do
		if db.elements[key] then visible[#visible + 1] = key end
	end
	local n = #visible
	if n == 0 then return end
	local pad = 6
	local w = (db.width - pad * 2) / n
	for i, key in ipairs(visible) do
		local fs = GetText(key)
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", bar, "LEFT", pad + (i - 1) * w, 0)
		fs:SetWidth(w)
		fs:Show()
	end
end

local function Register()
	bar:UnregisterAllEvents()
	wipe(byEvent)
	local tick = false
	for _, key in ipairs(visible) do
		if TICKER[key] then tick = true end
		for _, event in ipairs(EVENTS[key] or {}) do
			local list = byEvent[event]
			if not list then
				list = {}
				byEvent[event] = list
				pcall(bar.RegisterEvent, bar, event) -- some events don't exist on Classic Era
			end
			list[#list + 1] = key
		end
	end
	if #visible > 0 then bar:RegisterEvent("PLAYER_ENTERING_WORLD") end
	if byEvent.GUILD_ROSTER_UPDATE and _G.IsInGuild() then
		if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif _G.GuildRoster then _G.GuildRoster() end
	end
	if tick and not ticker then
		ticker = C_Timer.NewTicker(1, Tick)
	elseif not tick and ticker then
		ticker:Cancel()
		ticker = nil
	end
end

local function UpdateMover()
	local show = S.active and (editMode or DB().unlock == true)
	if show and not mover then CreateMover() end
	if mover then mover:SetShown(show) end
	bar:SetShown(S.active and (#visible > 0 or show))
	UpdateAlpha()
end

-- Edit Mode (Retail): callbacks only while the submodule is active.
local function OnEditEnter() editMode = true; UpdateMover() end
local function OnEditExit() editMode = false; UpdateMover() end
local editRegistered

local function SetEditCallbacks(on)
	local reg = _G.EventRegistry
	if not reg or not _G.EditModeManagerFrame or editRegistered == on then return end
	editRegistered = on
	if on then
		reg:RegisterCallback("EditMode.Enter", OnEditEnter, S)
		reg:RegisterCallback("EditMode.Exit", OnEditExit, S)
		local emf = _G.EditModeManagerFrame
		editMode = emf.IsEditModeActive and emf:IsEditModeActive() or false
	else
		reg:UnregisterCallback("EditMode.Enter", S)
		reg:UnregisterCallback("EditMode.Exit", S)
		editMode = false
	end
end

function S:Apply()
	if not self.active then
		if bar then
			bar:UnregisterAllEvents()
			bar:Hide()
		end
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		SetEditCallbacks(false)
		return
	end
	if not bar then CreateBar() end
	SetEditCallbacks(true)
	wipe(last)
	Place()
	Layout()
	Register()
	for _, key in ipairs(visible) do SetText(key) end
	UpdateMover()
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
