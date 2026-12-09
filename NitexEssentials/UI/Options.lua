-- Nitex Essentials: main options window. Built on first open; pages are built on first view.
-- While hidden it does no work (UI refreshes are deferred until it is shown).
local _, NE = ...

local UI, T = NE.UI, NE.Theme
local C = T.colors
local CreateFrame, unpack, ipairs, max, strlower, tinsert = CreateFrame, unpack, ipairs, math.max, string.lower, table.insert

local W, H = 820, 560
local HEADER_H, FOOTER_H, SIDEBAR_W, ROW_H, PAD = 48, 40, 200, 32, 16
local CONTENT_W = W - SIDEBAR_W - 10

local frame, scroll, thumb, footerProfile, reloadButton
local rows, pages = {}, {}
local current
local dirty = false

------------------------------------------------------------------------
-- Generic page for regular modules (master toggle + submodule cards)
------------------------------------------------------------------------
local function BuildModulePage(m, page)
	local y = -PAD
	local title = UI.Text(page, "title", m.name)
	title:SetPoint("TOPLEFT", PAD, y)

	local master = UI.Toggle(page, function(_, on) NE:SetModuleEnabled(m.key, on) end)
	master:SetPoint("TOPRIGHT", -PAD, y - 2)
	local masterLabel = UI.Text(page, "label", "Module")
	masterLabel:SetPoint("RIGHT", master, "LEFT", -8, 0)
	local count = UI.Text(page, "small")
	count:SetPoint("RIGHT", masterLabel, "LEFT", -12, 0)
	y = y - 26

	if m.desc then
		local desc = UI.Text(page, "small", m.desc)
		desc:SetPoint("TOPLEFT", PAD, y)
		desc:SetPoint("TOPRIGHT", -PAD, y)
		y = y - 18
	end

	local sep = UI.Separator(page)
	sep:SetPoint("TOPLEFT", PAD, y - 6)
	sep:SetPoint("TOPRIGHT", -PAD, y - 6)
	y = y - 20

	local cards = {}
	for i, s in ipairs(m.subs) do
		local card = UI.Frame(page, C.panel, C.border)
		card:SetPoint("TOPLEFT", PAD, y)
		card:SetPoint("TOPRIGHT", -PAD, y)
		card:SetHeight(52)
		local name = UI.Text(card, "label", s.name)
		name:SetPoint("TOPLEFT", 12, -10)
		if s.desc then
			local d = UI.Text(card, "small", s.desc)
			d:SetPoint("TOPLEFT", 12, -29)
			d:SetPoint("TOPRIGHT", -60, -29)
			d:SetWordWrap(false)
		end
		card.toggle = UI.Toggle(card, function(_, on) NE:SetSubEnabled(m.key, s.key, on) end)
		card.toggle:SetPoint("RIGHT", -12, 0)
		cards[i] = card
		y = y - 60
	end
	if #m.subs == 0 then
		local none = UI.Text(page, "small", "No submodules yet.")
		none:SetPoint("TOPLEFT", PAD, y)
		y = y - 20
	end
	page:SetHeight(-y + PAD)

	function page.Refresh()
		local db = NE.db.modules[m.key]
		local on = db.enabled == true
		master:SetChecked(on)
		local active = 0
		for i, s in ipairs(m.subs) do
			local subOn = db.sub[s.key].enabled == true
			if subOn then active = active + 1 end
			local card = cards[i]
			card.toggle:SetChecked(subOn)
			card.toggle:SetEnabled(on)
			card:SetAlpha(on and 1 or 0.5)
		end
		count:SetText(#m.subs > 0 and (active .. " / " .. #m.subs .. " active") or "")
	end
end

------------------------------------------------------------------------
-- Scrolling
------------------------------------------------------------------------
local function UpdateThumb()
	local range = scroll:GetVerticalScrollRange()
	if range <= 0 then
		thumb:Hide()
		return
	end
	local h = scroll:GetHeight()
	local size = max(24, h * h / (h + range))
	thumb:SetHeight(size)
	thumb:ClearAllPoints()
	thumb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 4, -(scroll:GetVerticalScroll() / range) * (h - size))
	thumb:Show()
end

------------------------------------------------------------------------
-- Sidebar
------------------------------------------------------------------------
local function PaintRow(row)
	local sel = row.module == current
	row.bar:SetShown(sel)
	if sel then
		row.bg:SetColorTexture(unpack(C.hover))
		row.bg:Show()
	elseif row.hover then
		row.bg:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], 0.5)
		row.bg:Show()
	else
		row.bg:Hide()
	end
	local m = row.module
	local on = m.core or NE.db.modules[m.key].enabled
	row.text:SetTextColor(unpack((sel or on) and C.text or C.textDim))
	if row.toggle then row.toggle:SetChecked(on) end
end

local function Select(m)
	if current and pages[current] then pages[current]:Hide() end
	current = m
	local page = pages[m]
	if not page then
		page = CreateFrame("Frame", nil, scroll)
		page:SetWidth(CONTENT_W)
		page:SetHeight(1)
		if m.BuildPage then m:BuildPage(page) else BuildModulePage(m, page) end
		pages[m] = page
	end
	scroll:SetScrollChild(page)
	page:Show()
	if page.Refresh then page.Refresh() end
	scroll:SetVerticalScroll(0)
	for _, row in ipairs(rows) do PaintRow(row) end
	UpdateThumb()
end

local function Filter(query)
	query = strlower(query or "")
	local y = -32
	for _, row in ipairs(rows) do
		local m, match = row.module, query == ""
		if not match then
			match = strlower(m.name):find(query, 1, true) ~= nil
			for _, s in ipairs(m.subs) do
				if match then break end
				match = strlower(s.name):find(query, 1, true) ~= nil
			end
		end
		row:SetShown(match)
		if match then
			row:SetPoint("TOPLEFT", 1, y)
			row:SetPoint("TOPRIGHT", -1, y)
			y = y - ROW_H
		end
	end
end

local function BuildRow(parent, m)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(ROW_H)
	row.module = m
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.bar = row:CreateTexture(nil, "ARTWORK")
	row.bar:SetColorTexture(unpack(C.accent))
	row.bar:SetPoint("TOPLEFT")
	row.bar:SetPoint("BOTTOMLEFT")
	row.bar:SetWidth(2)
	row.text = UI.Text(row, "label", m.name)
	row.text:SetPoint("LEFT", 14, 0)
	row.text:SetPoint("RIGHT", m.core and -10 or -52, 0)
	row.text:SetWordWrap(false)
	if not m.core then
		row.toggle = UI.Toggle(row, function(_, on) NE:SetModuleEnabled(m.key, on) end)
		row.toggle:SetPoint("RIGHT", -10, 0)
	end
	row:SetScript("OnClick", function(self) Select(self.module) end)
	row:SetScript("OnEnter", function(self) self.hover = true; PaintRow(self) end)
	row:SetScript("OnLeave", function(self) self.hover = false; PaintRow(self) end)
	return row
end

------------------------------------------------------------------------
-- Refresh (deferred while hidden)
------------------------------------------------------------------------
local function RefreshUI()
	if not frame:IsShown() then
		dirty = true
		return
	end
	dirty = false
	for _, row in ipairs(rows) do PaintRow(row) end
	local page = current and pages[current]
	if page and page.Refresh then page.Refresh() end
	footerProfile:SetText(NE.profileName)
	reloadButton:SetShown(NE.reloadNeeded and true or false)
	UpdateThumb()
end

------------------------------------------------------------------------
-- Build
------------------------------------------------------------------------
local function CloseButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(28, 28)
	local lines = {}
	for i, angle in ipairs({ math.pi / 4, -math.pi / 4 }) do
		local l = b:CreateTexture(nil, "ARTWORK")
		l:SetColorTexture(1, 1, 1, 1)
		l:SetSize(14, 2)
		l:SetPoint("CENTER")
		l:SetRotation(angle)
		l:SetVertexColor(unpack(C.textDim))
		lines[i] = l
	end
	local function Tint(color)
		for _, l in ipairs(lines) do l:SetVertexColor(unpack(color)) end
	end
	b:SetScript("OnEnter", function() Tint(C.text) end)
	b:SetScript("OnLeave", function() Tint(C.textDim) end)
	return b
end

local function Build()
	frame = UI.Frame(UIParent, C.bg, C.border, "NitexEssentialsOptions")
	-- Stay fully visible when the UI opacity setting fades UIParent.
	if frame.SetIgnoreParentAlpha then frame:SetIgnoreParentAlpha(true) end
	frame:SetSize(W, H)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	frame:Hide()
	tinsert(UISpecialFrames, "NitexEssentialsOptions")

	-- Header
	local header = UI.Frame(frame, C.panel, C.border)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_H)
	header:EnableMouse(true)
	header:RegisterForDrag("LeftButton")
	header:SetScript("OnDragStart", function() frame:StartMoving() end)
	header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

	local logo = header:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.LOGO)
	logo:SetVertexColor(unpack(C.accent))
	logo:SetSize(26, 26)
	logo:SetPoint("LEFT", 14, 0)
	local title = UI.Text(header, "heading", "NITEX")
	title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
	local sub = UI.Text(header, "small", "ESSENTIALS")
	sub:SetPoint("LEFT", title, "RIGHT", 6, 0)
	local ver = UI.Text(header, "small", "v" .. NE.version)
	ver:SetPoint("LEFT", sub, "RIGHT", 8, 0)

	local close = CloseButton(header)
	close:SetPoint("RIGHT", -8, 0)
	close:SetScript("OnClick", function() frame:Hide() end)

	local search = UI.EditBox(header, 200)
	search:SetPoint("RIGHT", close, "LEFT", -8, 0)
	local placeholder = UI.Text(search, "small", "Search modules...")
	placeholder:SetPoint("LEFT", 8, 0)
	search:SetScript("OnTextChanged", function(self)
		local text = self:GetText()
		placeholder:SetShown(text == "")
		Filter(text)
	end)

	-- Sidebar
	local sidebar = UI.Frame(frame, C.panel, C.border)
	sidebar:SetPoint("TOPLEFT", 0, -(HEADER_H - 1))
	sidebar:SetPoint("BOTTOMLEFT", 0, FOOTER_H - 1)
	sidebar:SetWidth(SIDEBAR_W)
	local label = UI.Text(sidebar, "small", "MODULES")
	label:SetPoint("TOPLEFT", 14, -12)
	for i, m in ipairs(NE.modules) do
		rows[i] = BuildRow(sidebar, m)
	end
	Filter("")

	-- Content
	scroll = CreateFrame("ScrollFrame", nil, frame)
	scroll:SetPoint("TOPLEFT", SIDEBAR_W, -HEADER_H)
	scroll:SetPoint("BOTTOMRIGHT", -10, FOOTER_H)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange()
		local v = self:GetVerticalScroll() - delta * 48
		if v < 0 then v = 0 elseif v > range then v = range end
		self:SetVerticalScroll(v)
	end)
	scroll:SetScript("OnVerticalScroll", UpdateThumb)
	scroll:SetScript("OnScrollRangeChanged", UpdateThumb)
	thumb = frame:CreateTexture(nil, "OVERLAY")
	thumb:SetColorTexture(unpack(C.borderHi))
	thumb:SetWidth(3)
	thumb:Hide()

	-- Footer
	local footer = UI.Frame(frame, C.panel, C.border)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER_H)
	local pl = UI.Text(footer, "small", "Profile:")
	pl:SetPoint("LEFT", 14, 0)
	footerProfile = UI.Text(footer, "label", "", C.accent)
	footerProfile:SetPoint("LEFT", pl, "RIGHT", 6, 0)
	local hint = UI.Text(footer, "small", "All features are off by default  ·  /nitex")
	hint:SetPoint("CENTER")
	reloadButton = UI.Button(footer, "Reload UI", 96, "primary")
	reloadButton:SetPoint("RIGHT", -12, 0)
	reloadButton:SetScript("OnClick", function() ReloadUI() end)
	reloadButton:Hide()

	frame:SetScript("OnShow", function()
		if dirty then RefreshUI() end
	end)

	NE:On("PROFILE_CHANGED", RefreshUI)
	NE:On("PROFILES_UPDATED", RefreshUI)
	NE:On("MODULE_CHANGED", RefreshUI)
	NE:On("RELOAD_NEEDED", RefreshUI)

	if NE.modules[1] then Select(NE.modules[1]) end
	dirty = true
end

function NE:ToggleOptions(show)
	if show == nil then show = not (frame and frame:IsShown()) end
	-- Never opens in combat (closing is always allowed).
	if show and InCombatLockdown() then
		self:Print("Options can't be opened in combat.")
		return
	end
	if not frame then Build() end
	frame:SetShown(show)
	if show then frame:Raise() end
end

------------------------------------------------------------------------
-- Entry in Blizzard's settings (opens the Nitex window)
------------------------------------------------------------------------
function NE:RegisterSettingsCategory()
	local panel = CreateFrame("Frame")
	panel.name = "Nitex Essentials"
	-- The button is created the first time the category is viewed.
	panel:SetScript("OnShow", function(self)
		self:SetScript("OnShow", nil)
		local open = CreateFrame("Button", nil, self, "UIPanelButtonTemplate")
		open:SetSize(220, 26)
		open:SetPoint("TOPLEFT", 16, -16)
		open:SetText("Open Nitex Essentials")
		-- Settings is left open: HideUIPanel from addon code taints the UI panel manager
		-- (and with it CharacterFrame & co). Our window is raised above it instead.
		open:SetScript("OnClick", function()
			NE:ToggleOptions(true)
		end)
	end)

	if Settings and Settings.RegisterCanvasLayoutCategory then
		local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
		Settings.RegisterAddOnCategory(category)
	elseif InterfaceOptions_AddCategory then
		InterfaceOptions_AddCategory(panel)
	end
end
