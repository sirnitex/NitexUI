-- Nitex Essentials: Forever (features for WoW Forever only).
-- Not registered on any other client: no page, no settings, no events.
local _, NE = ...
if not NE.isForever then return end

local ipairs = ipairs

local M = NE:NewModule("forever", {
	name = "Forever",
	desc = "Threat percent and buff reminders for WoW Forever.",
	order = 40,
})

M.options = {}

function M:DB()
	return NE.db.modules.forever
end

function M:SubDB(key)
	return NE.db.modules.forever.sub[key]
end

function M:ApplyAll()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)
