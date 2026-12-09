-- Nitex Essentials: Unit Frames (tweaks for Blizzard's player, target and focus frames).
-- Shared helpers for the submodules in this folder. Hooks are installed lazily, the first
-- time a feature is turned on, and every hook checks its live setting before acting
-- (hooksecurefunc cannot be removed, so a disabled feature returns immediately).
local _, NE = ...

local hooksecurefunc, UnitIsPlayer, UnitClass = hooksecurefunc, UnitIsPlayer, UnitClass
local ipairs, select = ipairs, select

local M = NE:NewModule("unitframes", {
	name = "Unit Frames",
	desc = "Tweaks for Blizzard's player, target and focus frames.",
	order = 20,
})

-- Module-wide options (Global tab; hidden while empty).
M.options = {}

function M:DB()
	return NE.db.modules.unitframes
end

-- Shared option row for each frame's tab.
M.CLASS_COLOR_OPTION = { key = "classColor", name = "Class color health bar", desc = "Players are colored by class." }

-- Class color used to be one module-wide setting: copy it to every frame once.
function M:Migrate()
	local db = self:DB()
	if db.classColor == nil then return end
	if db.classColor == true then
		for _, s in ipairs(self.subs) do
			local sdb = db.sub[s.key]
			if sdb then sdb.classColor = true end
		end
	end
	db.classColor = nil
end

-- True when the submodule is active and its classColor option is on.
function M.WantClassColor(sub)
	if not sub.active then return false end
	M:Migrate()
	return NE.db.modules.unitframes.sub[sub.key].classColor == true
end

-- Safe nested lookup: M.Path(PlayerFrame, "PlayerFrameContent", "PlayerFrameContentMain")
function M.Path(obj, ...)
	for i = 1, select("#", ...) do
		if not obj then return nil end
		obj = obj[select(i, ...)]
	end
	return obj
end

function M.GetHealthBar(frame)
	if not frame then return nil end
	return frame.healthbar
		or M.Path(frame, "PlayerFrameContent", "PlayerFrameContentMain", "HealthBarsContainer", "HealthBar")
		or M.Path(frame, "TargetFrameContent", "TargetFrameContentMain", "HealthBarsContainer", "HealthBar")
end

-- Re-applies every active submodule (module-wide option or profile changed).
function M:ApplyAll()
	self:Migrate()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)

------------------------------------------------------------------------
-- Suppress: keeps a region hidden while check(region) returns true.
------------------------------------------------------------------------
local checks = {}

local function OnShow(obj)
	local check = checks[obj]
	if check and check(obj) then obj:Hide() end
end

local function OnSetShown(obj, shown)
	if shown then OnShow(obj) end
end

function M.Suppress(obj, check)
	if not obj or checks[obj] then return end
	checks[obj] = check
	hooksecurefunc(obj, "Show", OnShow)
	if obj.SetShown then hooksecurefunc(obj, "SetShown", OnSetShown) end
end

------------------------------------------------------------------------
-- Class colored health bars
-- Blizzard's own color is remembered from its SetStatusBarColor calls and restored
-- for non-player units or when the feature is turned off.
------------------------------------------------------------------------
local bars = {} -- [bar] = { unit = fn, on = bool, colored = bool, r, g, b, desat }
local busy

local issecretvalue = issecretvalue
local function IsSecret(v)
	return issecretvalue ~= nil and issecretvalue(v)
end

local function ClassColor(unit)
	if not unit then return end
	local isPlayer = UnitIsPlayer(unit)
	if IsSecret(isPlayer) or not isPlayer then return end
	local _, class = UnitClass(unit)
	if IsSecret(class) then return end
	local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if c then return c.r, c.g, c.b end
end

local function Paint(bar)
	local st = bars[bar]
	local r, g, b
	if st.on then r, g, b = ClassColor(st.unit()) end
	local tex = bar:GetStatusBarTexture()
	busy = true
	if r then
		if not st.colored then
			st.colored = true
			st.desat = tex and tex:IsDesaturated() or false
		end
		if tex then tex:SetDesaturated(true) end
		bar:SetStatusBarColor(r, g, b)
	elseif st.colored then
		st.colored = false
		if tex then tex:SetDesaturated(st.desat) end
		bar:SetStatusBarColor(st.r, st.g, st.b)
	end
	busy = false
end

local function OnSetColor(bar, r, g, b)
	if busy then return end
	local st = bars[bar]
	st.r, st.g, st.b = r, g, b
	if st.on then Paint(bar) end
end

-- unitFn returns the unit currently shown on the bar.
function M.SetClassColor(bar, unitFn, on)
	if not bar then return end
	local st = bars[bar]
	if not st then
		if not on then return end
		local r, g, b = bar:GetStatusBarColor()
		st = { unit = unitFn, r = r, g = g, b = b }
		bars[bar] = st
		hooksecurefunc(bar, "SetStatusBarColor", OnSetColor)
	end
	st.on = on and true or false
	Paint(bar)
end

function M.PaintBar(bar)
	if bar and bars[bar] then Paint(bar) end
end
