-- Nitex Essentials: Unit Frames > Player.
local _, NE = ...

local M = NE:GetModule("unitframes")
local hooksecurefunc, ipairs, _G = hooksecurefunc, ipairs, _G

local P = M:NewSub("player", {
	name = "Player",
	desc = "Player frame tweaks.",
	defaults = { classColor = false, hideClassResources = false, hideTotems = false, hideHitText = false, hideRestZzz = false, hideRestGlow = false },
})

P.options = {
	M.CLASS_COLOR_OPTION,
	{ key = "hideClassResources", name = "Hide class resources", desc = "Combo points, runes, holy power etc. Off needs a reload." },
	{ key = "hideTotems", name = "Hide totem frame", desc = "Totem bar under the player frame." },
	{ key = "hideHitText", name = "Hide damage text", desc = "Damage and heal numbers on the portrait." },
	{ key = "hideRestZzz", name = "Hide resting Zzz", desc = "Zzz icon while resting." },
	{ key = "hideRestGlow", name = "Hide resting glow", desc = "Yellow glow while resting." },
}

local function Want(key)
	return P.active and NE.db.modules.unitframes.sub.player[key] == true
end

------------------------------------------------------------------------
-- Class color (follows PlayerFrame.unit, so vehicles get Blizzard's color back)
------------------------------------------------------------------------
local function PlayerUnit()
	return PlayerFrame.unit or "player"
end

local artHooked
local function Repaint()
	M.PaintBar(M.GetHealthBar(PlayerFrame))
end

------------------------------------------------------------------------
-- Class resources (events are unregistered; only a reload brings them back)
------------------------------------------------------------------------
local RESOURCE_FRAMES = {
	"RogueComboPointBarFrame", "DruidComboPointBarFrame", "ComboPointPlayerFrame", "ComboFrame",
	"PaladinPowerBarFrame", "WarlockPowerFrame", "MonkHarmonyBarFrame", "MonkStaggerBar",
	"MageArcaneChargesFrame", "EssencePlayerFrame", "RuneFrame", "DemonHunterSoulFragmentsBar",
}
local killed

local function ResourceCheck(f)
	if not killed then return false end
	f:UnregisterAllEvents()
	return true
end

local function Kill(f)
	if not f or not f.UnregisterAllEvents then return end
	M.Suppress(f, ResourceCheck)
	f:UnregisterAllEvents()
	f:Hide()
end

local function KillResources()
	killed = true
	for _, name in ipairs(RESOURCE_FRAMES) do
		Kill(_G[name])
	end
	Kill(PlayerFrame.classPowerBar)
end

------------------------------------------------------------------------
-- Hit text, resting Zzz and resting glow
------------------------------------------------------------------------
local function HitText()
	return PlayerFrame.feedbackText or _G.PlayerHitIndicator
end

local function RestZzz()
	return M.Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentContextual", "PlayerRestLoop") or _G.PlayerRestIcon
end

local function StatusTexture()
	return M.Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain", "StatusTexture") or _G.PlayerStatusTexture
end

local function HitCheck() return Want("hideHitText") end
local function TotemCheck() return Want("hideTotems") end
local function ZzzCheck() return Want("hideRestZzz") end
local function GlowCheck() return Want("hideRestGlow") end

-- The status texture is shared with the red combat glow: only hide the yellow resting one.
local function StatusCheck(t)
	if not Want("hideRestGlow") then return false end
	local _, g = t:GetVertexColor()
	return g > 0.5
end

local zzzHidden, glowHidden, totemsHidden


------------------------------------------------------------------------
function P:Apply()
	if not PlayerFrame then return end

	-- Class color
	local cc = M.WantClassColor(self)
	M.SetClassColor(M.GetHealthBar(PlayerFrame), PlayerUnit, cc)
	if cc and not artHooked then
		artHooked = true
		if PlayerFrame_ToPlayerArt then hooksecurefunc("PlayerFrame_ToPlayerArt", Repaint) end
		if PlayerFrame_ToVehicleArt then hooksecurefunc("PlayerFrame_ToVehicleArt", Repaint) end
	end

	-- Class resources
	if Want("hideClassResources") then
		if not killed then KillResources() end
	elseif killed then
		NE:RequestReload()
	end

	-- Totem frame
	local totems = _G.TotemFrame
	if totems then
		if Want("hideTotems") then
			M.Suppress(totems, TotemCheck)
			totems:Hide()
			totemsHidden = true
		elseif totemsHidden then
			totemsHidden = false -- Blizzard shows it again on its next totem update
		end
	end

	-- Damage text
	local hit = HitText()
	if hit and Want("hideHitText") then
		M.Suppress(hit, HitCheck)
		hit:Hide()
	end

	-- Resting Zzz and glow
	local zzz, status, glow = RestZzz(), StatusTexture(), _G.PlayerRestGlow
	local hideZzz, hideGlow = Want("hideRestZzz"), Want("hideRestGlow")
	if zzz and hideZzz then
		M.Suppress(zzz, ZzzCheck)
		zzz:Hide()
	end
	if hideGlow then
		if status then
			M.Suppress(status, StatusCheck)
			if StatusCheck(status) then status:Hide() end
		end
		if glow then
			M.Suppress(glow, GlowCheck)
			glow:Hide()
		end
	end
	-- Blizzard's update functions are never called from here (taint): what we stopped
	-- hiding comes back on Blizzard's next status update, or after a reload.
	local restore = (zzzHidden and not hideZzz) or (glowHidden and not hideGlow)
	zzzHidden, glowHidden = hideZzz, hideGlow
	if restore then NE:RequestReload() end
end

function P:OnEnable()
	self:Apply()
end

function P:OnDisable()
	self:Apply()
end
