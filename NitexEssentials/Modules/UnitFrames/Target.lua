-- Nitex Essentials: Unit Frames > Target.
local _, NE = ...

local M = NE:GetModule("unitframes")
local CreateFrame = CreateFrame

local S = M:NewSub("target", {
	name = "Target",
	desc = "Target frame tweaks.",
	defaults = { classColor = false, hideRepColor = false },
})

S.options = {
	M.CLASS_COLOR_OPTION,
	{ key = "hideRepColor", name = "Hide reputation color", desc = "Colored bar behind the name." },
}

local function Want(key)
	return S.active and NE.db.modules.unitframes.sub.target[key] == true
end

local function TargetUnit()
	return TargetFrame.unit or "target"
end

local function RepColor()
	return M.Path(TargetFrame, "TargetFrameContent", "TargetFrameContentMain", "ReputationColor")
		or TargetFrame.nameBackground or _G.TargetFrameNameBackground
end

local function RepCheck() return Want("hideRepColor") end

local events
local function OnEvent()
	M.PaintBar(M.GetHealthBar(TargetFrame))
end

local repHidden

function S:Apply()
	if not TargetFrame then return end

	-- Class color
	local cc = M.WantClassColor(self)
	M.SetClassColor(M.GetHealthBar(TargetFrame), TargetUnit, cc)
	if cc then
		if not events then
			events = CreateFrame("Frame")
			events:SetScript("OnEvent", OnEvent)
		end
		events:RegisterEvent("PLAYER_TARGET_CHANGED")
	elseif events then
		events:UnregisterAllEvents()
	end

	-- Reputation color
	local rep = RepColor()
	if rep then
		if Want("hideRepColor") then
			M.Suppress(rep, RepCheck)
			rep:Hide()
			repHidden = true
		elseif repHidden then
			repHidden = false
			rep:Show()
		end
	end
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
