-- Options window, laid out like the owner's mock-up:
-- logo badge top-left, module list with search on the left, module page on the right,
-- hint + Defaults + Reload UI along the bottom.
-- Nothing here exists until the first /nitex. No OnUpdate; every page builds on first view.

local _, NUI = ...
local T, UI = NUI.Theme, NUI.UI

local WIN_W, WIN_H = 820, 580
local ROW_H = 34

local win
local rows = {}          -- module key -> sidebar row
local pages = {}         -- module key -> page frame (built lazily)
local selectedKey = "General"
local searchText = ""

local function SavePosition(frame)
	local point, _, relPoint, x, y = frame:GetPoint(1)
	local ui = NUI.global.ui
	ui.point, ui.relPoint, ui.x, ui.y = point, relPoint, x, y
end

-- Sidebar --------------------------------------------------------------------

local function LayoutRows()
	local y = -48
	for _, key in ipairs(NUI.moduleOrder) do
		local row = rows[key]
		local title = NUI.modules[key].title:lower()
		if searchText == "" or title:find(searchText, 1, true) then
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 10, y)
			row:Show()
			y = y - ROW_H
		else
			row:Hide()
		end
	end
end

local function UpdateRow(key)
	local row, m = rows[key], NUI.modules[key]
	local on = NUI:IsModuleEnabled(key)
	row.dot:SetColorTexture(unpack(on and T.green or T.dim))
	row.name:SetTextColor(unpack((key == selectedKey) and T.gold or (on and T.text or T.grey)))
	if m.alwaysOn then
		row.state:SetText("")
	else
		row.state:SetText(on and "On" or "Off")
		row.state:SetTextColor(unpack(on and T.green or T.dim))
	end
	if key == selectedKey then
		row.bg:SetColorTexture(unpack(T.selected))
		row.bg:Show()
	else
		row.bg:Hide()
	end
end

local function CreateRow(parent, key)
	local m = NUI.modules[key]
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(248, ROW_H - 4)
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetAllPoints()
	row.hl = row:CreateTexture(nil, "BACKGROUND")
	row.hl:SetAllPoints()
	row.hl:SetColorTexture(unpack(T.hover))
	row.hl:Hide()
	row.dot = row:CreateTexture(nil, "ARTWORK")
	row.dot:SetSize(7, 7)
	row.dot:SetPoint("LEFT", 12, 0)
	row.name = UI.Text(row, 13, T.text, m.title)
	row.name:SetPoint("LEFT", 30, 0)
	row.state = UI.Text(row, 11, T.dim, "", "RIGHT")
	row.state:SetPoint("RIGHT", -12, 0)
	row:SetScript("OnEnter", function(self) if key ~= selectedKey then self.hl:Show() end end)
	row:SetScript("OnLeave", function(self) self.hl:Hide() end)
	row:SetScript("OnClick", function() NUI:SelectModule(key) end)
	return row
end

-- Right-hand page ----------------------------------------------------------------

local function ShowPage(key)
	local m = NUI.modules[key]
	local page = pages[key]
	if not page then
		page = CreateFrame("Frame", nil, win.content)
		page:SetAllPoints()
		pages[key] = page
		if m.BuildOptions then m:BuildOptions(page) end
	end
	for k, p in pairs(pages) do
		if k ~= key then p:Hide() end
	end
	page:Show()
	-- A disabled module keeps its options visible but dimmed: they do nothing until it is turned on.
	page:SetAlpha((m.alwaysOn or NUI:IsModuleEnabled(key)) and 1 or 0.5)
	if m.Refresh then m:Refresh(page) end
end

function NUI:SelectModule(key)
	if not win or not self.modules[key] then return end
	selectedKey = key
	local m = self.modules[key]
	win.pageTitle:SetText(m.title)
	win.pageDesc:SetText(m.desc or "")
	win.enabled:SetShown(not m.alwaysOn)
	win.defaults:SetShown(not m.noDefaults)
	win.enabled:SetChecked(self:IsModuleEnabled(key))
	for k in pairs(rows) do UpdateRow(k) end
	ShowPage(key)
end

-- Re-read state into the visible widgets. full = also rebuild values on the open page.
function NUI:RefreshWindow()
	if not win then return end
	for k in pairs(rows) do UpdateRow(k) end
	local m = self.modules[selectedKey]
	win.enabled:SetChecked(self:IsModuleEnabled(selectedKey))
	if pages[selectedKey] then
		pages[selectedKey]:SetAlpha((m.alwaysOn or self:IsModuleEnabled(selectedKey)) and 1 or 0.5)
		if m.Refresh then m:Refresh(pages[selectedKey]) end
	end
	win.profileText:SetText("Profile: " .. tostring(self.profileName))
end

-- Window -------------------------------------------------------------------------

local function CreateWindow()
	local f = CreateFrame("Frame", "NitexUIWindow", UIParent, "BackdropTemplate")
	f:SetSize(WIN_W, WIN_H)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SavePosition(self)
	end)
	UI.Backdrop(f, T.bg, T.border)

	local ui = NUI.global.ui
	if ui.point then
		f:SetPoint(ui.point, UIParent, ui.relPoint or ui.point, ui.x or 0, ui.y or 0)
	else
		f:SetPoint("CENTER")
	end
	tinsert(UISpecialFrames, "NitexUIWindow") -- ESC closes it

	-- Logo badge: gold ring + logo, round where the client supports masks.
	local ring = f:CreateTexture(nil, "OVERLAY", nil, 1)
	ring:SetSize(76, 76)
	ring:SetPoint("TOPLEFT", -18, 18)
	ring:SetColorTexture(unpack(T.border))
	local logo = f:CreateTexture(nil, "OVERLAY", nil, 2)
	logo:SetSize(68, 68)
	logo:SetPoint("CENTER", ring, "CENTER")
	logo:SetTexture(T.logo)
	if f.CreateMaskTexture then
		local mask1 = f:CreateMaskTexture()
		mask1:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask1:SetAllPoints(ring)
		ring:AddMaskTexture(mask1)
		local mask2 = f:CreateMaskTexture()
		mask2:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask2:SetAllPoints(logo)
		logo:AddMaskTexture(mask2)
	end

	local title = UI.Text(f, 15, T.gold, "NitexUI")
	title:SetPoint("TOPLEFT", 74, -22)
	local ver = UI.Text(f, 11, T.grey, "v" .. NUI.version)
	ver:SetPoint("LEFT", title, "RIGHT", 10, -1)
	f.profileText = UI.Text(f, 11, T.grey, "", "RIGHT")
	f.profileText:SetPoint("TOPRIGHT", -56, -24)

	local close = UI.Button(f, "X", 26, 26, function() f:Hide() end, "danger")
	close:SetPoint("TOPRIGHT", -14, -14)

	-- Left panel: search + module list
	local left = UI.Panel(f)
	left:SetPoint("TOPLEFT", 16, -62)
	left:SetSize(268, WIN_H - 62 - 56)
	f.left = left

	local search = UI.EditBox(left, 248, 28, 40)
	search:SetPoint("TOPLEFT", 10, -10)
	local hint = UI.Text(search, 12, T.grey, "Search modules")
	hint:SetPoint("LEFT", 8, 0)
	search:SetScript("OnTextChanged", function(self)
		searchText = strtrim(self:GetText()):lower()
		hint:SetShown(self:GetText() == "")
		LayoutRows()
	end)

	for _, key in ipairs(NUI.moduleOrder) do
		rows[key] = CreateRow(left, key)
	end
	LayoutRows()

	-- Right panel: header, divider, page area
	local right = UI.Panel(f)
	right:SetPoint("TOPLEFT", 298, -62)
	right:SetPoint("BOTTOMRIGHT", -16, 56)

	f.pageTitle = UI.Text(right, 18, T.gold, "")
	f.pageTitle:SetPoint("TOPLEFT", 20, -18)
	f.pageDesc = UI.Text(right, 12, T.grey, "")
	f.pageDesc:SetPoint("TOPLEFT", 20, -52)
	f.pageDesc:SetWidth(466)
	f.pageDesc:SetWordWrap(true)
	f.pageDesc:SetJustifyV("TOP")
	f.pageDesc:SetHeight(32)

	f.enabled = UI.Checkbox(right, "Enabled", function(checked)
		NUI:SetModuleEnabled(selectedKey, checked)
	end, 22)
	f.enabled:SetPoint("TOPRIGHT", right, "TOPRIGHT", -78, -16)

	local div = UI.Divider(right)
	div:SetPoint("TOPLEFT", 20, -92)
	div:SetPoint("TOPRIGHT", -20, -92)

	f.content = CreateFrame("Frame", nil, right)
	f.content:SetPoint("TOPLEFT", 20, -104)
	f.content:SetPoint("BOTTOMRIGHT", -20, 16)

	-- Footer
	local foot = UI.Text(f, 11, T.grey, "Open with /nitex or the AddOns button on the minimap")
	foot:SetPoint("BOTTOMLEFT", 22, 24)

	local reload = UI.Button(f, "Reload UI", 100, 28, function() ReloadUI() end, "danger")
	reload:SetPoint("BOTTOMRIGHT", -16, 16)
	f.defaults = UI.Button(f, "Defaults", 100, 28, function() NUI:ResetModule(selectedKey) end, "danger")
	f.defaults:SetPoint("RIGHT", reload, "LEFT", -8, 0)

	f:SetScript("OnShow", function() NUI:RefreshWindow() end)
	return f
end

function NUI:ToggleWindow()
	if not self.global then return end
	if not win then
		win = CreateWindow()
		win:Hide()
		self:SelectModule(selectedKey)
	end
	if win:IsShown() then win:Hide() else win:Show() end
end
