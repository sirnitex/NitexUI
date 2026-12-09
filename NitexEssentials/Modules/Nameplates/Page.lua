-- Nitex Essentials: Nameplates options page (built on first view).
-- Layout: header, a tab per area (Global if it has options + one per submodule), one section of
-- option rows each. Options with color = true get a swatch bound to <key>Color.
local _, NE = ...

local M = NE:GetModule("nameplates")
local CreateFrame, ipairs, unpack, ShowUIPanel = CreateFrame, ipairs, unpack, ShowUIPanel

local PAD, ROW, TAB_H = 16, 44, 32

local function Changed()
	NE:Fire("MODULE_CHANGED", M.key)
end

------------------------------------------------------------------------
-- Building blocks
------------------------------------------------------------------------
-- Accent heading with a separator underneath. Returns the new y and the heading.
local function Section(UI, C, parent, y, text)
	local h = UI.Text(parent, "heading", text, C.accent)
	h:SetPoint("TOPLEFT", 0, y)
	local line = UI.Separator(parent)
	line:SetPoint("TOPLEFT", 0, y - 24)
	line:SetPoint("TOPRIGHT", 0, y - 24)
	return y - 28, h
end

------------------------------------------------------------------------
-- Color swatch (opens Blizzard's color picker)
------------------------------------------------------------------------
local function OpenPicker(c, onPick)
	local pr, pg, pb = c.r, c.g, c.b
	local function Pick()
		onPick(ColorPickerFrame:GetColorRGB())
	end
	local function Cancel()
		onPick(pr, pg, pb)
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({ r = pr, g = pg, b = pb, hasOpacity = false, swatchFunc = Pick, cancelFunc = Cancel })
	else -- older clients
		ColorPickerFrame:Hide()
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame.func, ColorPickerFrame.cancelFunc = Pick, Cancel
		ColorPickerFrame.previousValues = { pr, pg, pb }
		ColorPickerFrame:SetColorRGB(pr, pg, pb)
		ColorPickerFrame:Show()
	end
end

local function PaintSwatch(self)
	local C = NE.Theme.colors
	self:SetBackdropBorderColor(unpack((self.hover and self:IsEnabled()) and C.accent or C.borderHi))
	self:SetAlpha(self:IsEnabled() and 1 or 0.4)
end

-- getColor() returns the live { r, g, b } table; onPick(r, g, b) stores a new color.
local function Swatch(parent, getColor, onPick)
	local T = NE.Theme
	local b = CreateFrame("Button", nil, parent, T.BACKDROP_TEMPLATE)
	b:SetSize(28, 18)
	T.Skin(b)
	b.fill = b:CreateTexture(nil, "OVERLAY")
	b.fill:SetPoint("TOPLEFT", 3, -3)
	b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
	function b:Refresh()
		local c = getColor()
		self.fill:SetColorTexture(c.r, c.g, c.b)
	end
	b:SetScript("OnClick", function(self)
		OpenPicker(getColor(), function(r, g, bl)
			onPick(r, g, bl)
			self:Refresh()
		end)
	end)
	b:SetScript("OnEnter", function(self) self.hover = true; PaintSwatch(self) end)
	b:SetScript("OnLeave", function(self) self.hover = false; PaintSwatch(self) end)
	b:SetScript("OnEnable", PaintSwatch)
	b:SetScript("OnDisable", PaintSwatch)
	PaintSwatch(b)
	return b
end

-- Label + description on the left, (swatch +) toggle on the right. Returns toggle, swatch, new y.
local function Row(UI, parent, y, opt, onChange, getColor, onPick)
	local label = UI.Text(parent, "label", opt.name)
	label:SetPoint("TOPLEFT", 0, y - 8)
	local t = UI.Toggle(parent, onChange)
	t:SetPoint("TOPRIGHT", 0, y - 13)
	local sw
	if opt.color then
		sw = Swatch(parent, getColor, onPick)
		sw:SetPoint("RIGHT", t, "LEFT", -12, 0)
	end
	if opt.desc then
		local d = UI.Text(parent, "small", opt.desc)
		d:SetPoint("TOPLEFT", 0, y - 26)
		d:SetPoint("TOPRIGHT", sw and -92 or -52, y - 26)
		d:SetWordWrap(false)
	end
	return t, sw, y - ROW
end

-- One row per option. getDB() returns the table holding the option values.
-- Returns toggles, swatches (sparse), new y.
local function Options(UI, parent, y, opts, getDB, onChange)
	local toggles, swatches = {}, {}
	for i, opt in ipairs(opts) do
		local ckey = opt.key .. "Color"
		toggles[i], swatches[i], y = Row(UI, parent, y, opt,
			function(_, on) getDB()[opt.key] = on; onChange() end,
			function() return getDB()[ckey] end,
			function(r, g, b)
				local c = getDB()[ckey]
				c.r, c.g, c.b = r, g, b
				onChange()
			end)
	end
	return toggles, swatches, y
end

------------------------------------------------------------------------
-- Tabs
------------------------------------------------------------------------
local function PaintTab(tab)
	local C = NE.Theme.colors
	tab.text:SetTextColor(unpack((tab.selected or tab.hover) and C.accent or C.textDim))
	tab.bar:SetShown(tab.selected)
end

local function Tab(UI, C, parent, text)
	local tab = CreateFrame("Button", nil, parent)
	tab.text = UI.Text(tab, "label", text)
	tab.text:SetPoint("CENTER", 0, 1)
	tab:SetSize(tab.text:GetStringWidth() + 36, TAB_H)
	tab.bar = tab:CreateTexture(nil, "OVERLAY")
	tab.bar:SetColorTexture(unpack(C.accent))
	tab.bar:SetPoint("BOTTOMLEFT")
	tab.bar:SetPoint("BOTTOMRIGHT")
	tab.bar:SetHeight(2)
	tab:SetScript("OnEnter", function(self) self.hover = true; PaintTab(self) end)
	tab:SetScript("OnLeave", function(self) self.hover = false; PaintTab(self) end)
	return tab
end

------------------------------------------------------------------------
-- Page
------------------------------------------------------------------------
function M:BuildPage(page)
	local UI, C = NE.UI, NE.Theme.colors
	local y = -PAD

	-- Header
	local title = UI.Text(page, "title", self.name)
	title:SetPoint("TOPLEFT", PAD, y)
	local master = UI.Toggle(page, function(_, on) NE:SetModuleEnabled(M.key, on) end)
	master:SetPoint("TOPRIGHT", -PAD, y - 2)
	local masterLabel = UI.Text(page, "label", "Module")
	masterLabel:SetPoint("RIGHT", master, "LEFT", -8, 0)
	local count = UI.Text(page, "small")
	count:SetPoint("RIGHT", masterLabel, "LEFT", -12, 0)
	local desc = UI.Text(page, "small", self.desc)
	desc:SetPoint("TOPLEFT", PAD, y - 24)
	y = y - 48

	-- Tab strip
	local strip = CreateFrame("Frame", nil, page)
	strip:SetPoint("TOPLEFT", PAD, y)
	strip:SetPoint("TOPRIGHT", -PAD, y)
	strip:SetHeight(TAB_H)
	local base = UI.Separator(strip)
	base:SetPoint("BOTTOMLEFT")
	base:SetPoint("BOTTOMRIGHT")
	y = y - TAB_H - 20
	local contentTop = y

	local tabs, panels = {}, {}

	local function Panel(name)
		local panel = CreateFrame("Frame", nil, page)
		panel:SetPoint("TOPLEFT", PAD, contentTop)
		panel:SetPoint("TOPRIGHT", -PAD, contentTop)
		panel:Hide()
		local tab = Tab(UI, C, strip, name)
		local prev = tabs[#tabs]
		if prev then
			tab:SetPoint("LEFT", prev, "RIGHT", 0, 0)
		else
			tab:SetPoint("BOTTOMLEFT")
		end
		tabs[#tabs + 1] = tab
		panels[#panels + 1] = panel
		tab.panel = panel
		return panel
	end

	local function Select(tab)
		for _, t in ipairs(tabs) do
			t.selected = t == tab
			t.panel:SetShown(t.selected)
			PaintTab(t)
		end
		page:SetHeight(-contentTop + tab.panel:GetHeight() + PAD)
	end

	-- Global tab (only when the module has global options)
	local globalToggles, globalSwatches = {}, {}
	if #self.options > 0 then
		local global = Panel("Global")
		local gy
		globalToggles, globalSwatches, gy = Options(UI, global, Section(UI, C, global, 0, "Global"), self.options,
			function() return M:DB() end,
			function()
				M:ApplyAll()
				Changed()
			end)
		global:SetHeight(-gy)
	end

	-- One tab per submodule: enable row first, then its options
	local subUI = {}
	for i, s in ipairs(self.subs) do
		local panel = Panel(s.name)
		local py, heading = Section(UI, C, panel, 0, s.name)
		-- Submodule switch sits right next to the heading.
		local enable = UI.Toggle(panel, function(_, on) NE:SetSubEnabled(M.key, s.key, on) end)
		enable:SetPoint("LEFT", heading, "RIGHT", 12, 0)
		local toggles, swatches
		toggles, swatches, py = Options(UI, panel, py, s.options or {},
			function() return M:DB().sub[s.key] end,
			function()
				if s.active then s:Apply() end
				Changed()
			end)
		panel:SetHeight(-py)
		subUI[i] = { enable = enable, toggles = toggles, swatches = swatches }
	end

	for _, tab in ipairs(tabs) do
		tab:SetScript("OnClick", Select)
	end
	Select(tabs[1])

	function page.Refresh()
		local db = M:DB()
		local on = db.enabled == true
		master:SetChecked(on)
		for i, opt in ipairs(M.options) do
			globalToggles[i]:SetChecked(db[opt.key] == true)
			globalToggles[i]:SetEnabled(on)
			local sw = globalSwatches[i]
			if sw then sw:Refresh(); sw:SetEnabled(on) end
		end
		local active = 0
		for i, s in ipairs(M.subs) do
			local sdb = db.sub[s.key]
			local subOn = sdb.enabled == true
			if subOn then active = active + 1 end
			local ui = subUI[i]
			ui.enable:SetChecked(subOn)
			ui.enable:SetEnabled(on)
			for j, opt in ipairs(s.options or {}) do
				ui.toggles[j]:SetChecked(sdb[opt.key] == true)
				ui.toggles[j]:SetEnabled(on and subOn)
				local sw = ui.swatches[j]
				if sw then sw:Refresh(); sw:SetEnabled(on and subOn) end
			end
		end
		for _, panel in ipairs(panels) do
			panel:SetAlpha(on and 1 or 0.5)
		end
		count:SetText(active .. " / " .. #M.subs .. " active")
	end
end
