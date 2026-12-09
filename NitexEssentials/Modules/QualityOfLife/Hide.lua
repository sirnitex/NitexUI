-- Nitex Essentials: Quality of Life > Hide (error messages, talking head, zone text,
-- housing decor alerts). Hooks are installed lazily and check their live setting first.
local _, NE = ...

local M = NE:GetModule("qol")
local _G, ipairs, pairs, type, hooksecurefunc, CreateFrame = _G, ipairs, pairs, type, hooksecurefunc, CreateFrame
local find, lower = string.find, string.lower

local S = M:NewSub("hide", {
	name = "Hide",
	desc = "Hide noisy Blizzard UI elements.",
	defaults = { errors = false, talkingHead = false, zoneText = false, housingAlerts = false },
})

S.options = {
	{ key = "errors", name = "Error messages", desc = "Hides red error text such as \"Not enough rage\" or \"Out of range\"." },
	{ key = "talkingHead", name = "Talking head", desc = "Hides the talking head popup. The voice line still plays." },
	{ key = "zoneText", name = "Zone text", desc = "Hides the zone and subzone names shown when you enter an area." },
	{ key = "housingAlerts", name = "Housing decor alerts", desc = "Hides the alert toasts for new housing decor." },
}

local function Want(key)
	return S.active and M:SubDB("hide")[key] == true
end

------------------------------------------------------------------------
-- Error messages: UIErrorsFrame stops listening to UI_ERROR_MESSAGE (info text stays).
------------------------------------------------------------------------
local errorsMuted

local function ApplyErrors()
	local f = _G.UIErrorsFrame
	if not f then return end
	if Want("errors") then
		if not errorsMuted and f:IsEventRegistered("UI_ERROR_MESSAGE") then
			f:UnregisterEvent("UI_ERROR_MESSAGE")
			errorsMuted = true
		end
	elseif errorsMuted then
		f:RegisterEvent("UI_ERROR_MESSAGE")
		errorsMuted = nil
	end
end

------------------------------------------------------------------------
-- Talking head (Retail): hide the frame after it starts; the voice keeps playing.
------------------------------------------------------------------------
local talkingHooked

local function HideTalkingHead(frame)
	if Want("talkingHead") then frame:Hide() end
end

local function ApplyTalkingHead()
	local f = _G.TalkingHeadFrame
	if not f or not f.PlayCurrent or not Want("talkingHead") then return end
	if not talkingHooked then
		talkingHooked = true
		hooksecurefunc(f, "PlayCurrent", HideTalkingHead)
	end
	if f:IsShown() then f:Hide() end
end

------------------------------------------------------------------------
-- Zone text
------------------------------------------------------------------------
local ZONE_FRAMES = { "ZoneTextFrame", "SubZoneTextFrame" }
local zoneHooked

local function HideZone(frame)
	if Want("zoneText") then frame:Hide() end
end

local function ApplyZoneText()
	if not Want("zoneText") then return end
	for _, name in ipairs(ZONE_FRAMES) do
		local f = _G[name]
		if f then
			if not zoneHooked then f:HookScript("OnShow", HideZone) end
			if f:IsShown() then f:Hide() end
		end
	end
	zoneHooked = true
end

------------------------------------------------------------------------
-- Housing decor alerts (Retail): mute AlertFrame subsystems whose template is housing/decor.
-- Subsystems can register late (load-on-demand UI), so we rescan on ADDON_LOADED.
------------------------------------------------------------------------
local muted = {} -- [subsystem] = original AddAlert

local function Noop() end

local function TemplateOf(sub)
	local t = sub.alertFrameTemplate
	local pool = sub.alertFramePool
	if not t and pool then
		t = pool.frameTemplate
		if not t and pool.GetTemplate then t = pool:GetTemplate() end
	end
	if not t and sub.frame and sub.frame.GetName then t = sub.frame:GetName() end
	return type(t) == "string" and lower(t) or nil
end

local function IsHousing(sub)
	local t = TemplateOf(sub)
	return t and (find(t, "housing", 1, true) or find(t, "decor", 1, true)) and true or false
end

local function ApplyHousing()
	local af = _G.AlertFrame
	local subs = af and af.alertFrameSubSystems
	if Want("housingAlerts") then
		if not subs then return end
		for _, sub in ipairs(subs) do
			if not muted[sub] and type(sub.AddAlert) == "function" and IsHousing(sub) then
				muted[sub] = sub.AddAlert
				sub.AddAlert = Noop
			end
		end
	else
		for sub, orig in pairs(muted) do
			sub.AddAlert = orig
			muted[sub] = nil
		end
	end
end

------------------------------------------------------------------------
local events

local function OnEvent()
	ApplyTalkingHead()
	ApplyHousing()
end

function S:Apply()
	ApplyErrors()
	ApplyTalkingHead()
	ApplyZoneText()
	ApplyHousing()
	-- Load-on-demand UI (talking head, alert subsystems): rescan only while those options are on.
	if not events then return end
	if Want("talkingHead") or Want("housingAlerts") then
		events:RegisterEvent("ADDON_LOADED")
	else
		events:UnregisterAllEvents()
	end
end

function S:OnEnable()
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	self:Apply()
end

function S:OnDisable()
	if events then events:UnregisterAllEvents() end
	self:Apply()
end
