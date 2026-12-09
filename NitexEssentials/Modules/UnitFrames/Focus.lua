-- Nitex Essentials: Unit Frames > Focus. No-op on clients without a FocusFrame.
local _, NE = ...

local M = NE:GetModule("unitframes")
local CreateFrame, _G = CreateFrame, _G

local S = M:NewSub("focus", {
	name = "Focus",
	desc = "Focus frame tweaks.",
	defaults = { classColor = false, hideAuras = false },
})

S.options = {
	M.CLASS_COLOR_OPTION,
	{ key = "hideAuras", name = "Hide focus auras", desc = "Buffs and debuffs on the focus frame." },
}

local function Want(key)
	return S.active and NE.db.modules.unitframes.sub.focus[key] == true
end

local function FocusUnit()
	return FocusFrame.unit or "focus"
end

------------------------------------------------------------------------
-- Auras: Retail keeps every focus aura in one container frame; older clients use
-- named buttons. The Show hook keeps them hidden when Blizzard re-shows them.
------------------------------------------------------------------------
local function AuraCheck() return Want("hideAuras") end

local function AuraContainer()
	return M.Path(FocusFrame, "TargetFrameContent", "TargetFrameContentContextual", "Auras")
end

local function SetAurasHidden(hide)
	local box = AuraContainer()
	if box then
		if hide then
			M.Suppress(box, AuraCheck)
			box:Hide()
		else
			box:Show()
		end
		return
	end
	if not hide then return end -- named buttons come back on the next aura update
	for i = 1, 40 do
		local b, d = _G["FocusFrameBuff" .. i], _G["FocusFrameDebuff" .. i]
		if not b and not d then break end
		if b then M.Suppress(b, AuraCheck); b:Hide() end
		if d then M.Suppress(d, AuraCheck); d:Hide() end
	end
end

------------------------------------------------------------------------
-- Class color event (registered only while class colors are on)
------------------------------------------------------------------------
local events
local function OnEvent()
	M.PaintBar(M.GetHealthBar(FocusFrame))
end

local aurasHidden

function S:Apply()
	if not FocusFrame then return end

	-- Class color
	local cc = M.WantClassColor(self)
	M.SetClassColor(M.GetHealthBar(FocusFrame), FocusUnit, cc)
	if cc then
		if not events then
			events = CreateFrame("Frame")
			events:SetScript("OnEvent", OnEvent)
		end
		events:RegisterEvent("PLAYER_FOCUS_CHANGED")
	elseif events then
		events:UnregisterAllEvents()
	end

	-- Auras
	if Want("hideAuras") then
		SetAurasHidden(true)
		aurasHidden = true
	elseif aurasHidden then
		aurasHidden = false
		SetAurasHidden(false)
	end
end

function S:OnEnable()
	self:Apply()
end

function S:OnDisable()
	self:Apply()
end
