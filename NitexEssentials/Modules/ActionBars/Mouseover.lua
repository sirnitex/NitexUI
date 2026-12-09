-- Nitex Essentials: Action Bars > Mouseover. Each chosen bar is hidden (alpha 0) until the
-- mouse is over the bar or one of its buttons. Only alpha is touched (allowed in combat,
-- no taint). Bars also show while dragging an action (grid shown) and in Edit Mode.
-- HookScript cannot be removed: every hook checks its live setting first.
local _, NE = ...

local M = NE:GetModule("actionbars")
local _G, ipairs, pairs, CreateFrame = _G, ipairs, pairs, CreateFrame

local S = M:NewSub("mouseover", {
	name = "Mouseover",
	desc = "Show a bar only while the mouse is over it.",
	defaults = {
		main = false, bottomLeft = false, bottomRight = false, right = false, left = false,
		bar5 = false, bar6 = false, bar7 = false, stance = false, pet = false,
	},
})

-- frames: candidate bar names (first that exists wins; Retail first, then Classic-era names).
-- buttons: button name prefix (prefix .. 1..12).
local BARS = {
	{ key = "main", name = "Action Bar 1", desc = "The main action bar.", frames = { "MainActionBar", "MainMenuBar" }, buttons = "ActionButton" },
	{ key = "bottomLeft", name = "Action Bar 2", desc = "Bottom left bar.", frames = { "MultiBarBottomLeft" }, buttons = "MultiBarBottomLeftButton" },
	{ key = "bottomRight", name = "Action Bar 3", desc = "Bottom right bar.", frames = { "MultiBarBottomRight" }, buttons = "MultiBarBottomRightButton" },
	{ key = "right", name = "Action Bar 4", desc = "Right bar.", frames = { "MultiBarRight" }, buttons = "MultiBarRightButton" },
	{ key = "left", name = "Action Bar 5", desc = "Second right bar (left of bar 4).", frames = { "MultiBarLeft" }, buttons = "MultiBarLeftButton" },
	{ key = "bar5", name = "Action Bar 6", desc = "Extra bar (Retail only).", frames = { "MultiBar5" }, buttons = "MultiBar5Button" },
	{ key = "bar6", name = "Action Bar 7", desc = "Extra bar (Retail only).", frames = { "MultiBar6" }, buttons = "MultiBar6Button" },
	{ key = "bar7", name = "Action Bar 8", desc = "Extra bar (Retail only).", frames = { "MultiBar7" }, buttons = "MultiBar7Button" },
	{ key = "stance", name = "Stance Bar", desc = "Stances, forms, auras and stealth.", frames = { "StanceBar", "StanceBarFrame", "ShapeshiftBarFrame" }, buttons = "StanceButton" },
	{ key = "pet", name = "Pet Bar", desc = "Pet action buttons.", frames = { "PetActionBar", "PetActionBarFrame" }, buttons = "PetActionButton" },
}

S.options = {}
for i, b in ipairs(BARS) do
	S.options[i] = { key = b.key, name = b.name, desc = b.desc }
end

local byFrame = {}   -- [hooked frame] = bar entry
local barFrame = {}  -- [bar entry] = resolved bar frame
local gridShown, editMode

local function Want(bar)
	return S.active and M:SubDB("mouseover")[bar.key] == true
end

local function Resolve(bar)
	local f = barFrame[bar]
	if f then return f end
	for _, name in ipairs(bar.frames) do
		f = _G[name]
		if f then
			barFrame[bar] = f
			return f
		end
	end
end

local function IsOver(bar, f)
	if f:IsMouseOver() then return true end
	for i = 1, 12 do
		local b = _G[bar.buttons .. i]
		if not b then break end
		if b:IsVisible() and b:IsMouseOver() then return true end
	end
	return false
end

local function Update(bar)
	local f = Resolve(bar)
	if not f then return end
	if not Want(bar) or gridShown or editMode or IsOver(bar, f) then
		f:SetAlpha(1)
	else
		f:SetAlpha(0)
	end
end

local function UpdateAll()
	for _, bar in ipairs(BARS) do
		Update(bar)
	end
end

local function OnEnter(self)
	local bar = byFrame[self]
	if bar and Want(bar) then
		local f = Resolve(bar)
		if f then f:SetAlpha(1) end
	end
end

local function OnLeave(self)
	local bar = byFrame[self]
	if bar and Want(bar) then Update(bar) end
end

local function OnShow(self)
	local bar = byFrame[self]
	if bar and Want(bar) then Update(bar) end
end

local function Hook(frame, bar)
	if not frame or byFrame[frame] then return end
	byFrame[frame] = bar
	frame:HookScript("OnEnter", OnEnter)
	frame:HookScript("OnLeave", OnLeave)
end

-- Hooks are installed lazily, only for bars that are switched on.
local function HookBar(bar)
	local f = Resolve(bar)
	if not f or byFrame[f] then return end
	Hook(f, bar)
	f:HookScript("OnShow", OnShow)
	for i = 1, 12 do
		local b = _G[bar.buttons .. i]
		if not b then break end
		Hook(b, bar)
	end
end

local editHooked

local function HookEditMode()
	local em = _G.EditModeManagerFrame
	if editHooked or not em then return end
	editHooked = true
	em:HookScript("OnShow", function()
		editMode = true
		if S.active then UpdateAll() end
	end)
	em:HookScript("OnHide", function()
		editMode = nil
		if S.active then UpdateAll() end
	end)
	editMode = em:IsShown() or nil
end

------------------------------------------------------------------------
local events

local function OnEvent(_, event)
	if event == "ACTIONBAR_SHOWGRID" then
		gridShown = true
	elseif event == "ACTIONBAR_HIDEGRID" then
		gridShown = nil
	end
	UpdateAll()
end

function S:Apply()
	if self.active then
		HookEditMode()
		for _, bar in ipairs(BARS) do
			if Want(bar) then HookBar(bar) end
		end
	end
	UpdateAll()
end

function S:OnEnable()
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	events:RegisterEvent("PLAYER_ENTERING_WORLD")
	events:RegisterEvent("ACTIONBAR_SHOWGRID")
	events:RegisterEvent("ACTIONBAR_HIDEGRID")
	self:Apply()
end

function S:OnDisable()
	if events then events:UnregisterAllEvents() end
	gridShown = nil
	-- Restore every bar we may have faded.
	for _, f in pairs(barFrame) do
		f:SetAlpha(1)
	end
end
