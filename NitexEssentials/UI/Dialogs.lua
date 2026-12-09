-- Nitex Essentials: themed modal dialogs (prompt/confirm and multi-line text).
-- Both are created on first use and reused.
local _, NE = ...

local UI, T = NE.UI, NE.Theme
local C = T.colors
local CreateFrame, unpack, tinsert = CreateFrame, unpack, table.insert

local PAD = 16

local function Base(name, width)
	local f = UI.Frame(UIParent, C.bg, C.borderHi, name)
	f:SetWidth(width)
	f:SetPoint("CENTER", 0, 80)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:Hide()
	tinsert(UISpecialFrames, name)

	f.title = UI.Text(f, "heading")
	f.title:SetPoint("TOPLEFT", PAD, -PAD)
	f.title:SetPoint("TOPRIGHT", -PAD, -PAD)

	f.error = UI.Text(f, "small", nil, C.danger)
	f.error:SetPoint("BOTTOMLEFT", PAD, PAD + 34)
	f.error:SetPoint("BOTTOMRIGHT", -PAD, PAD + 34)

	f.accept = UI.Button(f, "OK", 96, "primary")
	f.accept:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	f.cancel = UI.Button(f, "Cancel", 96)
	f.cancel:SetPoint("RIGHT", f.accept, "LEFT", -8, 0)
	f.cancel:SetScript("OnClick", function() f:Hide() end)

	function f:SetAcceptStyle(text, style)
		local s = style or "primary"
		self.accept.style = s
		self.accept.label:SetText(text or "OK")
		self.accept.label:SetTextColor(unpack(s == "danger" and C.danger or (s == "primary" and C.bg or C.text)))
		self.accept:Paint()
	end

	function f:Submit()
		local value = self.GetValue and self:GetValue()
		local ok, err = true, nil
		if self.onAccept then ok, err = self.onAccept(value) end
		if ok then
			self:Hide()
		else
			self.error:SetText(err or "Something went wrong.")
		end
	end
	f.accept:SetScript("OnClick", function() f:Submit() end)
	return f
end

-- opts: title, text, input (bool), default, acceptText, style ("primary"/"danger"), onAccept(value) -> ok, err
local prompt
function UI.Prompt(opts)
	if not prompt then
		prompt = Base("NitexEssentialsPrompt", 380)
		prompt.text = UI.Text(prompt, "small")
		prompt.text:SetPoint("TOPLEFT", prompt.title, "BOTTOMLEFT", 0, -8)
		prompt.text:SetPoint("TOPRIGHT", prompt.title, "BOTTOMRIGHT", 0, -8)
		prompt.text:SetWordWrap(true)
		prompt.input = UI.EditBox(prompt, 380 - PAD * 2)
		prompt.input:SetPoint("TOPLEFT", prompt.text, "BOTTOMLEFT", 0, -12)
		prompt.input:SetScript("OnEnterPressed", function() prompt:Submit() end)
		prompt.input:SetScript("OnEscapePressed", function() prompt:Hide() end)
		prompt.GetValue = function(self) return self.input:GetText() end
	end
	local p = prompt
	p.onAccept = opts.onAccept
	p.title:SetText(opts.title or "")
	p.text:SetText(opts.text or "")
	p.error:SetText("")
	p:SetAcceptStyle(opts.acceptText, opts.style)
	p.input:SetShown(opts.input and true or false)
	p.input:SetText(opts.default or "")

	local h = PAD + 18 + 8 + p.text:GetStringHeight() + 12 + (opts.input and 36 or 0) + 14 + 10 + 24 + PAD
	p:SetHeight(h)
	p:Show()
	p:Raise()
	if opts.input then
		p.input:SetFocus()
		p.input:HighlightText()
	end
end

-- opts: title, text, hint, readOnly, acceptText, onAccept(text) -> ok, err
local textDialog
function UI.TextDialog(opts)
	if not textDialog then
		local f = Base("NitexEssentialsTextDialog", 480)
		f:SetHeight(320)

		local box = UI.Frame(f, C.panel, C.border)
		box:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -10)
		box:SetPoint("TOPRIGHT", f.title, "BOTTOMRIGHT", 0, -10)
		box:SetHeight(180)

		local scroll = CreateFrame("ScrollFrame", nil, box)
		scroll:SetPoint("TOPLEFT", 8, -6)
		scroll:SetPoint("BOTTOMRIGHT", -8, 6)
		scroll:EnableMouseWheel(true)

		local edit = CreateFrame("EditBox", nil, scroll)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject(T.Font("small"))
		edit:SetTextColor(unpack(C.text))
		edit:SetWidth(480 - PAD * 2 - 16)
		scroll:SetScrollChild(edit)

		scroll:SetScript("OnMouseWheel", function(self, delta)
			local range = self:GetVerticalScrollRange()
			local v = self:GetVerticalScroll() - delta * 40
			if v < 0 then v = 0 elseif v > range then v = range end
			self:SetVerticalScroll(v)
		end)
		edit:SetScript("OnCursorChanged", function(self, _, y, _, h)
			local top, height = -y, scroll:GetHeight()
			local cur = scroll:GetVerticalScroll()
			if top < cur then
				scroll:SetVerticalScroll(top)
			elseif top + h > cur + height then
				scroll:SetVerticalScroll(top + h - height)
			end
		end)
		edit:SetScript("OnEscapePressed", function() f:Hide() end)
		edit:SetScript("OnTextChanged", function(self, userInput)
			if userInput and f.readOnly then
				self:SetText(f.fixedText or "")
				self:HighlightText()
			end
		end)
		box:EnableMouse(true)
		box:SetScript("OnMouseDown", function() edit:SetFocus() end)

		f.hint = UI.Text(f, "small")
		f.hint:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8)
		f.hint:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -8)

		f.edit = edit
		f.GetValue = function(self) return self.edit:GetText() end
		textDialog = f
	end
	local f = textDialog
	f.readOnly = opts.readOnly
	f.fixedText = opts.text
	f.onAccept = opts.onAccept
	f.title:SetText(opts.title or "")
	f.hint:SetText(opts.hint or "")
	f.error:SetText("")
	f.edit:SetText(opts.text or "")
	if opts.readOnly then
		f:SetAcceptStyle("Close", "secondary")
		f.cancel:Hide()
	else
		f:SetAcceptStyle(opts.acceptText or "OK", "primary")
		f.cancel:Show()
	end
	f:Show()
	f:Raise()
	f.edit:SetFocus()
	f.edit:HighlightText()
end
