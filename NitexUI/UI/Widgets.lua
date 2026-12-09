-- Small widget set built only from Blizzard frame types. No OnUpdate anywhere:
-- hover effects use OnEnter/OnLeave, everything else is event driven.

local _, NUI = ...
local T, UI = NUI.Theme, NUI.UI

function UI.Backdrop(frame, bg, border)
	frame:SetBackdrop({ bgFile = T.flat, edgeFile = T.flat, edgeSize = 1 })
	frame:SetBackdropColor(unpack(bg))
	frame:SetBackdropBorderColor(unpack(border))
end

function UI.Panel(parent, bg, border)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	UI.Backdrop(f, bg or T.panel, border or T.borderDim)
	return f
end

function UI.Text(parent, size, color, text, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(T.font, size or 12, "")
	local c = color or T.text
	fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
	fs:SetJustifyH(justify or "LEFT")
	if text then fs:SetText(text) end
	return fs
end

function UI.Divider(parent)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetColorTexture(T.border[1], T.border[2], T.border[3], 0.45)
	t:SetHeight(1)
	return t
end

-- Button. style = "danger" gives the dark red look used for Reload UI / Delete.
function UI.Button(parent, label, width, height, onClick, style)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(width or 100, height or 26)
	local base = (style == "danger") and T.red or T.field
	local hover = (style == "danger") and T.redHover or T.hover
	local edge = (style == "danger") and { 0.55, 0.20, 0.12, 1 } or T.border
	UI.Backdrop(b, base, edge)
	b.label = UI.Text(b, 12, T.gold, label, "CENTER")
	b.label:SetPoint("CENTER")
	b:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(hover)) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(base)) end)
	if onClick then b:SetScript("OnClick", onClick) end
	function b:SetLabel(text) self.label:SetText(text) end
	return b
end

-- Checkbox with a label to its right. onChange(checked) fires on user clicks only.
function UI.Checkbox(parent, label, onChange, size)
	size = size or 20
	local cb = CreateFrame("Button", nil, parent, "BackdropTemplate")
	cb:SetSize(size, size)
	UI.Backdrop(cb, T.field, T.border)
	cb.tick = cb:CreateTexture(nil, "OVERLAY")
	cb.tick:SetColorTexture(T.gold[1], T.gold[2], T.gold[3], 1)
	cb.tick:SetPoint("TOPLEFT", 4, -4)
	cb.tick:SetPoint("BOTTOMRIGHT", -4, 4)
	cb.tick:Hide()
	cb.label = UI.Text(cb, 12, T.text, label)
	cb.label:SetPoint("LEFT", cb, "RIGHT", 10, 0)
	cb:SetHitRectInsets(0, -(cb.label:GetStringWidth() + 12), 0, 0)
	cb.checked = false
	function cb:SetChecked(v)
		self.checked = v and true or false
		self.tick:SetShown(self.checked)
	end
	function cb:GetChecked() return self.checked end
	cb:SetScript("OnClick", function(self)
		self:SetChecked(not self.checked)
		if onChange then onChange(self.checked) end
	end)
	return cb
end

function UI.EditBox(parent, width, height, maxLetters)
	local e = CreateFrame("EditBox", nil, parent, "BackdropTemplate")
	e:SetSize(width, height or 26)
	UI.Backdrop(e, T.field, T.borderDim)
	e:SetFont(T.font, 12, "")
	e:SetTextColor(T.text[1], T.text[2], T.text[3], 1)
	e:SetTextInsets(8, 8, 0, 0)
	e:SetAutoFocus(false)
	e:SetMaxLetters(maxLetters or 0)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:HookScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(unpack(T.border)) end)
	e:HookScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(unpack(T.borderDim)) end)
	return e
end
