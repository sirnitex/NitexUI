-- Nitex Essentials: General > UI opacity. Sets UIParent's alpha (1-100 %). Alpha is not
-- protected, so this is safe in combat. At 100 the UI is left untouched.
local _, NE = ...

local _G, UIParent = _G, UIParent

NE.defaults.general.uiAlpha = 100

local touched

function NE:GetUIAlpha()
	local v = tonumber(self.db.general.uiAlpha)
	if not v then return 100 end
	if v < 1 then return 1 end
	if v > 100 then return 100 end
	return v
end

-- The minimap's map render disappears when its effective alpha is below 1, so the
-- minimap ignores UIParent's alpha while the UI is faded.
local function KeepMinimap(on)
	local m = _G.Minimap
	if m and m.SetIgnoreParentAlpha then m:SetIgnoreParentAlpha(on) end
end

function NE:UpdateUIAlpha()
	local v = self:GetUIAlpha()
	if v < 100 then
		touched = true
		KeepMinimap(true)
		UIParent:SetAlpha(v / 100)
	elseif touched then
		touched = nil
		UIParent:SetAlpha(1)
		KeepMinimap(false)
	end
end

NE:On("PROFILE_CHANGED", function() NE:UpdateUIAlpha() end)
