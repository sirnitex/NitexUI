-- Nitex Essentials: Interface options page (built on first view).
-- Layout: header, a tab per submodule, one section of option rows each. The Data Bar tab
-- adds size sliders and an ordered element list (toggle + move up/down).
local _, NE = ...

local M = NE:GetModule("interface")
local CreateFrame, ipairs, unpack = CreateFrame, ipairs, unpack

local PAD, ROW, TAB_H = 16, 44, 32
local DataBarExtras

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

-- Label + description on the left, toggle on the right. Returns toggle, new y.
local function Row(UI, parent, y, name, desc, onChange)
	local label = UI.Text(parent, "label", name)
	label:SetPoint("TOPLEFT", 0, y - 8)
	if desc then
		local d = UI.Text(parent, "small", desc)
		d:SetPoint("TOPLEFT", 0, y - 26)
		d:SetPoint("TOPRIGHT", -52, y - 26)
		d:SetWordWrap(false)
	end
	local t = UI.Toggle(parent, onChange)
	t:SetPoint("TOPRIGHT", 0, y - 13)
	return t, y - ROW
end

-- One row per option. Returns toggles, new y.
local function Options(UI, parent, y, opts, onChange)
	local toggles = {}
	for i, opt in ipairs(opts) do
		toggles[i], y = Row(UI, parent, y, opt.name, opt.desc, function(_, on) onChange(opt, on) end)
	end
	return toggles, y
end

------------------------------------------------------------------------
-- Data Bar: size sliders + ordered element rows
------------------------------------------------------------------------
local function SliderRow(UI, parent, y, opt, onChange)
	local label = UI.Text(parent, "label", opt.name)
	label:SetPoint("TOPLEFT", 0, y - 8)
	local d = UI.Text(parent, "small", opt.desc)
	d:SetPoint("TOPLEFT", 0, y - 26)
	d:SetWordWrap(false)
	local slider = UI.Slider(parent, 260, opt.min, opt.max, opt.step, onChange)
	slider:SetPoint("TOPRIGHT", 0, y - 13)
	return slider, y - ROW
end

-- Returns refresh(sdb, enabled), new y.
DataBarExtras = function(UI, panel, y, s)
	local function Apply()
		if s.active then s:Apply() end
		Changed()
	end

	local sliders = {}
	for i, opt in ipairs(s.SIZE) do
		sliders[i], y = SliderRow(UI, panel, y, opt, function(_, v)
			M:DB().sub[s.key][opt.key] = v
			Apply()
		end)
	end

	-- Element rows are created once and re-anchored in the saved order on refresh.
	local top = y
	local rows = {}
	local refresh
	for _, e in ipairs(s.ELEMENTS) do
		local row = CreateFrame("Frame", nil, panel)
		row:SetHeight(ROW)
		row:SetPoint("LEFT")
		row:SetPoint("RIGHT")
		local label = UI.Text(row, "label", e.name)
		label:SetPoint("TOPLEFT", 0, -8)
		local d = UI.Text(row, "small", e.desc)
		d:SetPoint("TOPLEFT", 0, -26)
		d:SetWordWrap(false)
		row.toggle = UI.Toggle(row, function(_, on)
			M:DB().sub[s.key].elements[e.key] = on
			Apply()
		end)
		row.toggle:SetPoint("TOPRIGHT", 0, -13)
		row.down = UI.ArrowButton(row, "down", function()
			s.MoveElement(e.key, 1)
			Apply()
		end)
		row.down:SetPoint("RIGHT", row.toggle, "LEFT", -12, 0)
		row.up = UI.ArrowButton(row, "up", function()
			s.MoveElement(e.key, -1)
			Apply()
		end)
		row.up:SetPoint("RIGHT", row.down, "LEFT", -4, 0)
		rows[e.key] = row
	end
	y = top - #s.ELEMENTS * ROW

	function refresh(sdb, enabled)
		for i, opt in ipairs(s.SIZE) do
			sliders[i]:SetValue(sdb[opt.key])
			sliders[i]:SetEnabled(enabled)
		end
		local order = s.GetOrder()
		for i, key in ipairs(order) do
			local row = rows[key]
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, top - (i - 1) * ROW)
			row:SetPoint("TOPRIGHT", 0, top - (i - 1) * ROW)
			row.toggle:SetChecked(sdb.elements[key] == true)
			row.toggle:SetEnabled(enabled)
			row.up:SetEnabled(enabled and i > 1)
			row.down:SetEnabled(enabled and i < #order)
		end
	end
	return refresh, y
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

	-- One tab per submodule: enable row first, then its options
	local subUI = {}
	for i, s in ipairs(self.subs) do
		local panel = Panel(s.name)
		local py, heading = Section(UI, C, panel, 0, s.name)
		-- Submodule switch sits right next to the heading.
		local enable = UI.Toggle(panel, function(_, on) NE:SetSubEnabled(M.key, s.key, on) end)
		enable:SetPoint("LEFT", heading, "RIGHT", 12, 0)
		local toggles
		toggles, py = Options(UI, panel, py, s.options or {}, function(opt, on)
			M:DB().sub[s.key][opt.key] = on
			if s.active then s:Apply() end
			Changed()
		end)
		local extra
		if s.SIZE then extra, py = DataBarExtras(UI, panel, py, s) end
		panel:SetHeight(-py)
		subUI[i] = { enable = enable, toggles = toggles, extra = extra }
	end

	for _, tab in ipairs(tabs) do
		tab:SetScript("OnClick", Select)
	end
	Select(tabs[1])

	function page.Refresh()
		local db = M:DB()
		local on = db.enabled == true
		master:SetChecked(on)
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
			end
			if ui.extra then ui.extra(sdb, on and subOn) end
		end
		for _, panel in ipairs(panels) do
			panel:SetAlpha(on and 1 or 0.5)
		end
		count:SetText(active .. " / " .. #M.subs .. " active")
	end
end
