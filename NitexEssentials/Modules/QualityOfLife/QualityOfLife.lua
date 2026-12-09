-- Nitex Essentials: Quality of Life (hide UI noise, group finder and merchant automation).
-- hooksecurefunc/HookScript cannot be removed: every hook checks its live setting first.
local _, NE = ...

local ipairs = ipairs

local M = NE:NewModule("qol", {
	name = "Quality of Life",
	desc = "Hide UI noise and automate group finder and merchant chores.",
	order = 30,
})

M.options = {}

function M:DB()
	return NE.db.modules.qol
end

function M:SubDB(key)
	return NE.db.modules.qol.sub[key]
end

function M:ApplyAll()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)
