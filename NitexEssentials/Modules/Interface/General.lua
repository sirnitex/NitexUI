-- Nitex Essentials: Interface > General (hide the bag bar and the micro menu, experience
-- bar on mouseover).
-- While the micro menu is hidden, the queue status eye (Retail) is reparented to UIParent
-- and can be moved with Shift + drag. Its position is saved per profile.
local _, NE = ...

local M = NE:GetModule("interface")
local _G, ipairs, hooksecurefunc, IsShiftKeyDown = _G, ipairs, hooksecurefunc, IsShiftKeyDown

local S = M:NewSub("general", {
	name = "General",
	desc = "Hide the bag bar and the micro menu, fade the experience bar.",
	defaults = { hideBags = false, hideMicroMenu = false, xpMouseover = false, queuePoint = false },
})

S.options = {
	{ key = "hideBags", name = "Hide bag bar", desc = "Hides the bag buttons next to the action bars." },
	{ key = "hideMicroMenu", name = "Hide micro menu", desc = "Shift + drag the queue eye to move it. Turning off needs a reload." },
	{ key = "xpMouseover", name = "Experience bar on mouseover", desc = "Shows the experience and reputation bars only while the mouse is over them." },
}

local CLASSIC_BAGS = { "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "KeyRingButton" }
local CLASSIC_MICRO = { "CharacterMicroButton", "SpellbookMicroButton", "TalentMicroButton", "QuestLogMicroButton", "SocialsMicroButton", "WorldMapMicroButton", "LFGMicroButton", "MainMenuMicroButton", "HelpMicroButton" }

local function Want(key)
	return S.active and M:SubDB("general")[key] == true
end

local function Frames(retail, names)
	if retail then return { retail } end
	local list = {}
	for _, n in ipairs(_G.MICRO_BUTTONS and names == CLASSIC_MICRO and _G.MICRO_BUTTONS or names) do
		local f = _G[n]
		if f then list[#list + 1] = f end
	end
	return list
end

local function BagFrames() return Frames(_G.BagsBar, CLASSIC_BAGS) end
local function MicroFrames() return Frames(_G.MicroMenuContainer or _G.MicroMenu, CLASSIC_MICRO) end

local function BagCheck() return Want("hideBags") end
local function MicroCheck() return Want("hideMicroMenu") end

local hidden = {} -- [frame] = true while hidden by us

local function SetHidden(frames, hide, check)
	for _, f in ipairs(frames) do
		if hide then
			M.Suppress(f, check)
			if f:IsShown() then hidden[f] = true end
			f:Hide()
		elseif hidden[f] then
			hidden[f] = nil
			f:Show()
		end
	end
end

------------------------------------------------------------------------
-- Queue status eye (Retail)
------------------------------------------------------------------------
local queueSetup, queuePlacing, queueEvents

local function PlaceQueue()
	local q = _G.QueueStatusButton
	local p = M:SubDB("general").queuePoint
	if not q or queuePlacing or q.neMoving or not Want("hideMicroMenu") or type(p) ~= "table" then return end
	queuePlacing = true
	if q:GetParent() ~= UIParent then q:SetParent(UIParent) end
	q:ClearAllPoints()
	q:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	queuePlacing = nil
end

local function OnDragStart(self)
	if Want("hideMicroMenu") and IsShiftKeyDown() then
		self.neMoving = true
		self:StartMoving()
	end
end

local function OnDragStop(self)
	if not self.neMoving then return end
	self:StopMovingOrSizing()
	if self.SetUserPlaced then self:SetUserPlaced(false) end
	local point, _, relPoint, x, y = self:GetPoint(1)
	self.neMoving = nil
	if point then M:SubDB("general").queuePoint = { point, relPoint, x, y } end
	PlaceQueue()
end

local function SetupQueue()
	local q = _G.QueueStatusButton
	if not q then return end
	if not queueSetup then
		queueSetup = true
		q:SetMovable(true)
		q:SetClampedToScreen(true)
		q:RegisterForDrag("LeftButton")
		q:HookScript("OnDragStart", OnDragStart)
		q:HookScript("OnDragStop", OnDragStop)
		-- Blizzard re-anchors the eye to the micro menu (layout, Edit Mode, queue updates):
		-- put the saved position back whenever it does.
		if q.UpdatePosition then hooksecurefunc(q, "UpdatePosition", PlaceQueue) end
		hooksecurefunc(q, "SetPoint", PlaceQueue)
		hooksecurefunc(q, "SetParent", PlaceQueue)
	end
	-- Keep the eye visible when its container is hidden.
	if q:GetParent() ~= UIParent then q:SetParent(UIParent) end
	PlaceQueue()
end

local function QueueEvents(on)
	if on then
		if not queueEvents then
			queueEvents = CreateFrame("Frame")
			queueEvents:SetScript("OnEvent", function() C_Timer.After(0, SetupQueue) end)
		end
		queueEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
		if C_EditMode then queueEvents:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED") end
	elseif queueEvents then
		queueEvents:UnregisterAllEvents()
	end
end

------------------------------------------------------------------------
-- Experience bar on mouseover: alpha only (no taint). Retail: the status tracking
-- containers (XP, reputation, honor). Classic era: the XP and reputation watch bars.
------------------------------------------------------------------------
local XP_FRAMES = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager", "MainMenuExpBar", "ReputationWatchBar" }
local xpHooked = {} -- [frame] = true
local xpRoots

local function XPRoots()
	if xpRoots then return xpRoots end
	local list = {}
	-- Prefer the two Retail containers; fall back to the manager or the Classic bars.
	if _G.MainStatusTrackingBarContainer then
		list[1] = _G.MainStatusTrackingBarContainer
		list[2] = _G.SecondaryStatusTrackingBarContainer
	elseif _G.StatusTrackingBarManager then
		list[1] = _G.StatusTrackingBarManager
	else
		list[1] = _G.MainMenuExpBar
		list[2] = _G.ReputationWatchBar
	end
	xpRoots = {}
	for i = 1, 2 do
		if list[i] then xpRoots[#xpRoots + 1] = list[i] end
	end
	return xpRoots
end

local function XPOver()
	for _, f in ipairs(XPRoots()) do
		if f:IsVisible() and f:IsMouseOver() then return true end
	end
	return false
end

local xpSetting -- true while we set the alpha ourselves

local function XPSet(a)
	xpSetting = true
	for _, f in ipairs(XPRoots()) do f:SetAlpha(a) end
	xpSetting = nil
end

local function XPUpdate()
	XPSet((Want("xpMouseover") and not XPOver()) and 0 or 1)
end

local function XPEnter()
	if Want("xpMouseover") then XPSet(1) end
end

local function XPLeave()
	if Want("xpMouseover") then XPUpdate() end
end

-- Blizzard resets the containers' alpha after load and on bar changes: put ours back.
local function XPOnAlpha()
	if not xpSetting and Want("xpMouseover") then XPUpdate() end
end

local function XPHook(f, depth)
	if not f or xpHooked[f] then return end
	xpHooked[f] = true
	f:HookScript("OnEnter", XPEnter)
	f:HookScript("OnLeave", XPLeave)
	if depth > 0 then
		for _, child in ipairs({ f:GetChildren() }) do
			XPHook(child, depth - 1)
		end
	end
end

local xpRootHooked

local function XPHookRoots()
	for _, f in ipairs(XPRoots()) do XPHook(f, 2) end
	if xpRootHooked then return end
	xpRootHooked = true
	for _, f in ipairs(XPRoots()) do
		hooksecurefunc(f, "SetAlpha", XPOnAlpha)
		f:HookScript("OnShow", XPOnAlpha)
	end
end

local xpTouched, xpEvents

local function ApplyXP()
	if Want("xpMouseover") then
		-- Bars are mouse-enabled children; hook two levels down (container > bar > overlay).
		XPHookRoots()
		xpTouched = true
		XPUpdate()
		-- Re-check once the world (and Blizzard's bar layout) is ready.
		xpEvents = xpEvents or CreateFrame("Frame")
		xpEvents:SetScript("OnEvent", XPOnAlpha)
		xpEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
	else
		if xpEvents then xpEvents:UnregisterAllEvents() end
		if xpTouched then
			xpTouched = nil
			XPUpdate()
		end
	end
end

------------------------------------------------------------------------
local microWasHidden

function S:Apply()
	SetHidden(BagFrames(), Want("hideBags"), BagCheck)
	ApplyXP()

	local micro = Want("hideMicroMenu")
	SetHidden(MicroFrames(), micro, MicroCheck)
	if micro then
		microWasHidden = true
		SetupQueue()
		QueueEvents(true)
	else
		QueueEvents(false)
	end
	if not micro and microWasHidden then
		-- Blizzard re-anchors the queue eye and micro buttons on a fresh load.
		microWasHidden = false
		NE:RequestReload()
	end
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
