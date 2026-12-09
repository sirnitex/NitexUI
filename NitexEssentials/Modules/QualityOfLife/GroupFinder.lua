-- Nitex Essentials: Quality of Life > Group Finder (quick sign up, auto role check).
-- Quick sign up hooks the application dialog once; the hook checks its live setting.
local _, NE = ...

local M = NE:GetModule("qol")
local _G, CreateFrame, IsShiftKeyDown, C_Timer, pcall = _G, CreateFrame, IsShiftKeyDown, C_Timer, pcall

local S = M:NewSub("groupfinder", {
	name = "Group Finder",
	desc = "Faster sign up and role checks.",
	defaults = { quickSignup = false, autoRole = false },
})

S.options = {
	{ key = "quickSignup", name = "Quick sign up", desc = "Signs up to premade groups at once. Shift + click opens the note dialog." },
	{ key = "autoRole", name = "Auto accept role check", desc = "Accepts role checks with the roles you last picked." },
}

local function Want(key)
	return S.active and M:SubDB("groupfinder")[key] == true
end

------------------------------------------------------------------------
-- Quick sign up (Retail): click Sign Up as soon as the dialog opens, unless Shift is held.
-- Runs inside the same click, so the hardware event requirement is met.
------------------------------------------------------------------------
local signupHooked

local function OnDialogShow(dialog)
	if not Want("quickSignup") or IsShiftKeyDown() then return end
	local button = dialog.SignUpButton
	if button and button:IsEnabled() then button:Click() end
end

local function HookSignup()
	local dialog = _G.LFGListApplicationDialog
	if signupHooked or not dialog then return end
	signupHooked = true
	dialog:HookScript("OnShow", OnDialogShow)
end

------------------------------------------------------------------------
-- Auto role check
------------------------------------------------------------------------
local GetLFGRoles, CompleteLFGRoleCheck = _G.GetLFGRoles, _G.CompleteLFGRoleCheck

local function AcceptLFG()
	if not Want("autoRole") or not GetLFGRoles or not CompleteLFGRoleCheck then return end
	local _, tank, healer, dps = GetLFGRoles()
	if tank or healer or dps then CompleteLFGRoleCheck(true) end
end

-- Role poll from the group leader: keep the assigned role, else the last LFG pick, else spec.
local function PollRole()
	local role = _G.UnitGroupRolesAssigned and _G.UnitGroupRolesAssigned("player")
	if role and role ~= "NONE" then return role end
	if GetLFGRoles then
		local _, tank, healer, dps = GetLFGRoles()
		if tank then return "TANK" elseif healer then return "HEALER" elseif dps then return "DAMAGER" end
	end
	local getSpec = _G.GetSpecialization or (_G.C_SpecializationInfo and _G.C_SpecializationInfo.GetSpecialization)
	local getRole = _G.GetSpecializationRole or (_G.C_SpecializationInfo and _G.C_SpecializationInfo.GetSpecializationRole)
	local spec = getSpec and getSpec()
	return spec and getRole and getRole(spec) or nil
end

local function AcceptPoll()
	if not Want("autoRole") or not _G.UnitSetRole then return end
	local role = PollRole()
	if not role then return end
	_G.UnitSetRole("player", role)
	local popup = _G.RolePollPopup
	if popup and popup:IsShown() then
		if _G.StaticPopupSpecial_Hide then _G.StaticPopupSpecial_Hide(popup) else popup:Hide() end
	end
end

------------------------------------------------------------------------
local events

-- Deferred one frame so Blizzard's popup has handled the event first.
local function OnEvent(_, event)
	if event == "LFG_ROLE_CHECK_SHOW" then
		C_Timer.After(0, AcceptLFG)
	elseif event == "ROLE_POLL_BEGIN" then
		C_Timer.After(0, AcceptPoll)
	elseif event == "ADDON_LOADED" then
		HookSignup()
		if signupHooked then events:UnregisterEvent("ADDON_LOADED") end
	end
end

local function SafeRegister(frame, event)
	pcall(frame.RegisterEvent, frame, event) -- event may not exist on every client
end

function S:Apply()
	if Want("quickSignup") then HookSignup() end
	if not events then return end
	events:UnregisterAllEvents()
	-- The dialog may belong to load-on-demand UI: hook it once it exists.
	if Want("quickSignup") and not signupHooked and _G.C_LFGList then
		events:RegisterEvent("ADDON_LOADED")
	end
	if Want("autoRole") then
		SafeRegister(events, "LFG_ROLE_CHECK_SHOW")
		SafeRegister(events, "ROLE_POLL_BEGIN")
	end
end

function S:OnEnable()
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	self:Apply()
end

function S:OnDisable()
	if events then events:UnregisterAllEvents() end
end
