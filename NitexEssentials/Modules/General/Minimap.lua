-- Nitex Essentials: General > minimap button. Off by default; created on first enable.
-- Position is an angle around the minimap (standard minimap-button placement).
local _, NE = ...

local CreateFrame, GetCursorPosition = CreateFrame, GetCursorPosition
local cos, sin, rad, deg, atan2 = math.cos, math.sin, math.rad, math.deg, math.atan2

NE.defaults.general = { minimap = false, minimapAngle = 225 }

local button

local function Place()
	local a = rad(NE.db.general.minimapAngle or 225)
	local r = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", cos(a) * r, sin(a) * r)
end

-- Runs only while the button is being dragged.
local function OnDragUpdate()
	local mx, my = Minimap:GetCenter()
	local scale = Minimap:GetEffectiveScale()
	local cx, cy = GetCursorPosition()
	NE.db.general.minimapAngle = deg(atan2(cy / scale - my, cx / scale - mx)) % 360
	Place()
end

local function ShowTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("|cffe6b84aNitex|r Essentials")
	GameTooltip:AddLine("Click to open options.", 0.604, 0.639, 0.698)
	GameTooltip:AddLine("Drag to move.", 0.604, 0.639, 0.698)
	GameTooltip:Show()
end

local function Create()
	local b = CreateFrame("Button", "NitexEssentialsMinimapButton", Minimap)
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("AnyUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	bg:SetSize(20, 20)
	bg:SetPoint("TOPLEFT", 7, -5)

	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(NE.Theme.LOGO)
	icon:SetVertexColor(0.902, 0.722, 0.290)
	icon:SetSize(17, 17)
	icon:SetPoint("TOPLEFT", 7, -6)

	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")

	b:SetScript("OnClick", function() NE:ToggleOptions() end)
	b:SetScript("OnDragStart", function(self)
		GameTooltip:Hide()
		self:SetScript("OnUpdate", OnDragUpdate)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", ShowTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

function NE:UpdateMinimapButton()
	if self.db.general.minimap then
		if not button then button = Create() end
		Place()
		button:Show()
	elseif button then
		button:SetScript("OnUpdate", nil)
		button:Hide()
	end
end

NE:On("PROFILE_CHANGED", function() NE:UpdateMinimapButton() end)
