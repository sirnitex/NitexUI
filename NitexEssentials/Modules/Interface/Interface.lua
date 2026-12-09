-- Nitex Essentials: Interface (tweaks for Blizzard's bars, character panel, minimap, tooltip
-- and an optional data bar). Shared helpers for the submodules in this folder.
-- hooksecurefunc/HookScript cannot be removed: every hook checks its live setting first.
local _, NE = ...

local hooksecurefunc, select, ipairs = hooksecurefunc, select, ipairs

local M = NE:NewModule("interface", {
	name = "Interface",
	desc = "Tweaks for Blizzard's bars, character panel, minimap and tooltip, plus a data bar.",
	order = 15,
})

M.options = {}

function M:DB()
	return NE.db.modules.interface
end

function M:SubDB(key)
	return NE.db.modules.interface.sub[key]
end

-- Safe nested lookup: M.Path(frame, "Child", "GrandChild")
function M.Path(obj, ...)
	for i = 1, select("#", ...) do
		if not obj then return nil end
		obj = obj[select(i, ...)]
	end
	return obj
end

function M:ApplyAll()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)

-- Addon font for in-game text; WoW's default where Expressway lacks glyphs.
function M.FontFile()
	local l = GetLocale()
	if l == "koKR" or l == "zhCN" or l == "zhTW" or l == "ruRU" then return STANDARD_TEXT_FONT end
	return NE.Theme.FONT
end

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
