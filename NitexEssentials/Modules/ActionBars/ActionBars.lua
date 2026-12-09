-- Nitex Essentials: Action Bars (per-bar behaviour for the Blizzard action bars).
local _, NE = ...

local ipairs = ipairs

local M = NE:NewModule("actionbars", {
	name = "Action Bars",
	desc = "Tweaks for the Blizzard action bars.",
	order = 22,
})

M.options = {}

function M:DB()
	return NE.db.modules.actionbars
end

function M:SubDB(key)
	return NE.db.modules.actionbars.sub[key]
end

function M:ApplyAll()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)
