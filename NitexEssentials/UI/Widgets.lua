-- Nitex Essentials: themed widgets. Created only when the options UI is built.
local _, NE = ...

local UI, T = NE.UI, NE.Theme
local C = T.colors
local CreateFrame, unpack, max = CreateFrame, unpack, math.max
local TPL = T.BACKDROP_TEMPLATE

function UI.Frame(parent, bg, border, name)
	local f = CreateFrame("Frame", name, parent, TPL)
	T.Skin(f, bg, border)
	return f
end

function UI.Text(parent, font, text, color)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(T.Font(font))
	fs:SetJustifyH("LEFT")
	if color then fs:SetTextColor(unpack(color)) end
	if text then fs:SetText(text) end
	return fs
end

function UI.Separator(parent)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(unpack(C.border))
	line:SetHeight(1)
	return line
end

-- Button styles: "primary", "secondary" (default), "danger".
local BUTTON_STYLES = {
	primary   = { bg = C.accent, bgHi = C.accentHi, bd = C.accent, bdHi = C.accentHi, fg = C.bg },
	secondary = { bg = C.panel, bgHi = C.hover, bd = C.border, bdHi = C.borderHi, fg = C.text },
	danger    = { bg = C.panel, bgHi = C.hover, bd = C.dangerBd, bdHi = C.danger, fg = C.danger },
}

local function PaintButton(self)
	local s = BUTTON_STYLES[self.style]
	local hot = self.hover and self:IsEnabled()
	self:SetBackdropColor(unpack(hot and s.bgHi or s.bg))
	self:SetBackdropBorderColor(unpack(hot and s.bdHi or s.bd))
	self:SetAlpha(self:IsEnabled() and 1 or 0.4)
end

function UI.Button(parent, text, width, style)
	local b = CreateFrame("Button", nil, parent, TPL)
	b:SetSize(width or 90, 24)
	T.Skin(b)
	b.style = BUTTON_STYLES[style] and style or "secondary"
	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(T.Font("label"))
	fs:SetPoint("CENTER")
	fs:SetTextColor(unpack(BUTTON_STYLES[b.style].fg))
	fs:SetText(text)
	b.label = fs
	b.Paint = PaintButton
	b:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
	b:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
	b:SetScript("OnEnable", PaintButton)
	b:SetScript("OnDisable", PaintButton)
	b:Paint()
	return b
end

-- Square on/off switch. onChange(self, checked) fires on user clicks only.
local function PaintToggle(self)
	local on = self.checked
	self:SetBackdropColor(unpack(on and C.accent or C.hover))
	self:SetBackdropBorderColor(unpack((on and C.accent) or (self.hover and C.accent) or C.borderHi))
	self.knob:SetColorTexture(unpack(on and C.bg or C.off))
	self.knob:ClearAllPoints()
	self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
	self:SetAlpha(self:IsEnabled() and 1 or 0.4)
end

function UI.Toggle(parent, onChange)
	local t = CreateFrame("Button", nil, parent, TPL)
	t:SetSize(34, 18)
	T.Skin(t)
	t.knob = t:CreateTexture(nil, "OVERLAY")
	t.knob:SetSize(12, 12)
	t.checked = false
	function t:SetChecked(on)
		self.checked = on and true or false
		PaintToggle(self)
	end
	function t:GetChecked()
		return self.checked
	end
	t:SetScript("OnClick", function(self)
		self:SetChecked(not self.checked)
		if onChange then onChange(self, self.checked) end
	end)
	t:SetScript("OnEnter", function(self) self.hover = true; PaintToggle(self) end)
	t:SetScript("OnLeave", function(self) self.hover = false; PaintToggle(self) end)
	t:SetScript("OnEnable", PaintToggle)
	t:SetScript("OnDisable", PaintToggle)
	PaintToggle(t)
	return t
end

function UI.EditBox(parent, width)
	local e = CreateFrame("EditBox", nil, parent, TPL)
	e:SetSize(width or 200, 24)
	T.Skin(e, C.bg)
	e:SetFontObject(T.Font("label"))
	e:SetTextInsets(8, 8, 0, 0)
	e:SetAutoFocus(false)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(C.accent)) end)
	e:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(C.border)) end)
	return e
end

-- Dropdown: one shared popup list for all dropdowns.
local ITEM_H = 22
local list

local function GetList()
	if list then return list end
	list = CreateFrame("Frame", nil, UIParent, TPL)
	T.Skin(list, C.panel, C.borderHi)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetClampedToScreen(true)
	list:Hide()
	list.items = {}
	-- Closes on any outside click; the event is only registered while the list is open.
	list:SetScript("OnEvent", function(self)
		if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then
			self:Hide()
		end
	end)
	list:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	list:SetScript("OnHide", function(self)
		self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		self.owner = nil
	end)
	return list
end

local function ItemOnClick(self)
	local l = self:GetParent()
	local fn = l.onSelect
	l:Hide()
	if fn then fn(self.value) end
end

local function GetItem(l, i)
	local b = l.items[i]
	if b then return b end
	b = CreateFrame("Button", nil, l)
	b:SetHeight(ITEM_H)
	local hl = b:CreateTexture(nil, "BACKGROUND")
	hl:SetAllPoints()
	hl:SetColorTexture(unpack(C.hover))
	b:SetHighlightTexture(hl)
	b.text = UI.Text(b, "label")
	b.text:SetPoint("LEFT", 8, 0)
	b.text:SetPoint("RIGHT", -8, 0)
	b.text:SetWordWrap(false)
	b:SetScript("OnClick", ItemOnClick)
	l.items[i] = b
	return b
end

-- getItems() -> { { text = string, value = any, selected = bool }, ... }
function UI.Dropdown(parent, width, getItems, onSelect)
	local d = CreateFrame("Button", nil, parent, TPL)
	d:SetSize(width or 200, 24)
	T.Skin(d, C.bg)

	d.text = UI.Text(d, "label")
	d.text:SetPoint("LEFT", 8, 0)
	d.text:SetPoint("RIGHT", -22, 0)
	d.text:SetWordWrap(false)

	local arrow = d:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -6, 0)
	arrow:SetRotation(-math.pi / 2)
	arrow:SetVertexColor(unpack(C.textDim))

	function d:SetValue(text, dim)
		self.text:SetText(text or "")
		self.text:SetTextColor(unpack(dim and C.textDim or C.text))
	end

	d:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(C.borderHi)) end)
	d:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(C.border)) end)
	d:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
	d:SetScript("OnDisable", function(self) self:SetAlpha(0.4) end)
	d:SetScript("OnClick", function(self)
		local l = GetList()
		if l:IsShown() and l.owner == self then
			l:Hide()
			return
		end
		local items = getItems()
		local w = max(self:GetWidth(), 120)
		for i, item in ipairs(items) do
			local b = GetItem(l, i)
			b.value = item.value
			b.text:SetText(item.text)
			b.text:SetTextColor(unpack(item.selected and C.accent or C.text))
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", 1, -2 - (i - 1) * ITEM_H)
			b:SetPoint("TOPRIGHT", -1, -2 - (i - 1) * ITEM_H)
			b:Show()
		end
		for i = #items + 1, #l.items do
			l.items[i]:Hide()
		end
		l:Hide()
		l.owner = self
		l.onSelect = onSelect
		l:SetSize(w, 4 + #items * ITEM_H)
		l:ClearAllPoints()
		l:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
		if #items > 0 then
			l:Show()
			l.owner = self
		end
	end)
	d:SetScript("OnHide", function(self)
		if list and list.owner == self then list:Hide() end
	end)
	return d
end

-- Horizontal slider with the value on the right. onChange(self, value) fires on user input only.
function UI.Slider(parent, width, minV, maxV, step, onChange)
	if type(maxV) == "function" then maxV = maxV() end
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width or 160, 18)

	local s = CreateFrame("Slider", nil, holder, TPL)
	s:SetPoint("LEFT")
	s:SetPoint("RIGHT", -60, 0)
	s:SetHeight(6)
	T.Skin(s, C.hover, C.borderHi)
	s:SetOrientation("HORIZONTAL")
	s:SetMinMaxValues(minV, maxV)
	s:SetValueStep(step or 1)
	if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
	s:EnableMouseWheel(false)
	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetSize(8, 14)
	thumb:SetColorTexture(unpack(C.accent))
	s:SetThumbTexture(thumb)

	-- Value box: type a number and press Enter (clamped to the range, rounded to the step).
	local value = UI.EditBox(holder, 52)
	value:SetHeight(18)
	value:SetPoint("RIGHT")
	value:SetJustifyH("RIGHT")
	value:SetTextInsets(4, 4, 0, 0)
	value:SetNumeric(false)

	local silent = false
	local st = step or 1
	local function Round(v)
		return math.floor(v / st + 0.5) * st
	end

	s:SetScript("OnValueChanged", function(_, v)
		v = Round(v)
		if not value:HasFocus() then value:SetText(v) end
		if not silent and onChange then onChange(holder, v) end
	end)

	local function Commit(self)
		local v = tonumber(self:GetText())
		if v then
			v = Round(math.min(maxV, math.max(minV, v)))
			s:SetValue(v) -- fires OnValueChanged -> onChange when the value changes
		end
		self:SetText(Round(s:GetValue()))
		self:ClearFocus()
	end
	value:SetScript("OnEnterPressed", Commit)
	value:SetScript("OnEscapePressed", function(self)
		self:SetText(Round(s:GetValue()))
		self:ClearFocus()
	end)

	function holder:SetValue(v)
		silent = true
		s:SetValue(v)
		value:SetText(v)
		silent = false
	end
	function holder:SetEnabled(on)
		s:EnableMouse(on)
		value:EnableMouse(on)
		if not on then value:ClearFocus() end
		self:SetAlpha(on and 1 or 0.4)
	end
	return holder
end

-- Small square button with an arrow. dir: "up" or "down".
function UI.ArrowButton(parent, dir, onClick)
	local b = CreateFrame("Button", nil, parent, TPL)
	b:SetSize(18, 18)
	T.Skin(b)
	local tex = b:CreateTexture(nil, "OVERLAY")
	tex:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	tex:SetSize(10, 10)
	tex:SetPoint("CENTER")
	tex:SetRotation(dir == "up" and math.pi / 2 or -math.pi / 2)
	tex:SetVertexColor(unpack(C.textDim))
	b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(C.accent)) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(C.border)) end)
	b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
	b:SetScript("OnDisable", function(self) self:SetAlpha(0.3) end)
	b:SetScript("OnClick", onClick)
	return b
end
