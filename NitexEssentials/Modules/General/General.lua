-- Nitex Essentials: General (core page). Builds its page when opened; the minimap
-- button lives in Minimap.lua.
local _, NE = ...

local unpack = unpack

local General = NE:NewModule("general", {
	name = "General",
	desc = "Overview, minimap button, UI opacity and profiles.",
	order = 0,
	core = true,
})

function General:BuildPage(page)
	local UI, T = NE.UI, NE.Theme
	local C = T.colors
	local PAD = 16

	-- Welcome card
	local card = UI.Frame(page, C.panel, C.border)
	card:SetPoint("TOPLEFT", PAD, -PAD)
	card:SetPoint("TOPRIGHT", -PAD, -PAD)
	card:SetHeight(76)

	local logo = card:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.LOGO)
	logo:SetVertexColor(unpack(C.accent))
	logo:SetSize(44, 44)
	logo:SetPoint("LEFT", 16, 0)

	local title = UI.Text(card, "title", "Nitex Essentials")
	title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 14, -2)
	local ver = UI.Text(card, "small", "v" .. NE.version)
	ver:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
	local info = UI.Text(card, "small", "All modules are off by default. Turn on what you need in the sidebar.")
	info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)

	-- Minimap card
	local y = -PAD - 76 - PAD
	local mm = UI.Frame(page, C.panel, C.border)
	mm:SetPoint("TOPLEFT", PAD, y)
	mm:SetPoint("TOPRIGHT", -PAD, y)
	mm:SetHeight(60)
	local mmTitle = UI.Text(mm, "heading", "Minimap")
	mmTitle:SetPoint("TOPLEFT", 14, -14)
	local mmDesc = UI.Text(mm, "small", "Show a Nitex button on the minimap edge. Drag it to move it.")
	mmDesc:SetPoint("TOPLEFT", 14, -36)
	local mmToggle = UI.Toggle(mm, function(_, on)
		NE.db.general.minimap = on
		NE:UpdateMinimapButton()
	end)
	mmToggle:SetPoint("RIGHT", -14, 0)
	y = y - 60 - PAD

	-- UI opacity card
	local op = UI.Frame(page, C.panel, C.border)
	op:SetPoint("TOPLEFT", PAD, y)
	op:SetPoint("TOPRIGHT", -PAD, y)
	op:SetHeight(60)
	local opTitle = UI.Text(op, "heading", "UI opacity")
	opTitle:SetPoint("TOPLEFT", 14, -14)
	local opDesc = UI.Text(op, "small", "Opacity of the whole interface in percent (1-100).")
	opDesc:SetPoint("TOPLEFT", 14, -36)
	local opSlider = UI.Slider(op, 260, 1, 100, 1, function(_, v)
		NE.db.general.uiAlpha = v
		NE:UpdateUIAlpha()
	end)
	opSlider:SetPoint("RIGHT", -14, 0)
	y = y - 60 - PAD

	local refreshProfiles
	y, refreshProfiles = self:BuildProfiles(page, y)

	page:SetHeight(-y + PAD)
	function page.Refresh()
		mmToggle:SetChecked(NE.db.general.minimap == true)
		opSlider:SetValue(NE:GetUIAlpha())
		refreshProfiles()
	end
end
