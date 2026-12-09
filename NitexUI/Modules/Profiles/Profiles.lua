-- Profiles page: switch, create, copy, reset, delete, export and import.
-- The logic lives in Core/Profiles.lua; this file is only the page.

local _, NUI = ...
local T, UI = NUI.Theme, NUI.UI

local VISIBLE_ROWS = 5
local ROW_H = 24

local M = NUI:NewModule("Profiles", {
	title = "Profiles",
	desc = "Each character uses one profile. Make several, switch between them, or share one as a text string.",
	order = 1,
	alwaysOn = true,
	noDefaults = true,
})

function M:BuildOptions(page)
	local offset = 0

	-- Status line ---------------------------------------------------------------
	local head = UI.Text(page, 13, T.gold, "Profiles")
	head:SetPoint("TOPLEFT", 0, 0)
	local status = UI.Text(page, 11, T.grey, "", "RIGHT")
	status:SetPoint("TOPRIGHT", 0, -2)
	status:SetWidth(380)
	local function SetStatus(msg, isError)
		status:SetText(msg or "")
		status:SetTextColor(unpack(isError and T.error or T.green))
	end
	local function Result(ok, err, successMsg)
		if ok then SetStatus(successMsg) else SetStatus(err, true) end
		return ok
	end

	-- List ------------------------------------------------------------------------
	local list = UI.Panel(page, T.field, T.borderDim)
	list:SetPoint("TOPLEFT", 0, -22)
	list:SetPoint("TOPRIGHT", 0, -22)
	list:SetHeight(VISIBLE_ROWS * ROW_H + 4)
	list:EnableMouseWheel(true)

	local more = UI.Text(list, 10, T.dim, "scroll for more", "RIGHT")
	more:SetPoint("BOTTOMRIGHT", -8, 4)

	local rows = {}
	for i = 1, VISIBLE_ROWS do
		local r = CreateFrame("Button", nil, list)
		r:SetHeight(ROW_H)
		r:SetPoint("TOPLEFT", 2, -2 - (i - 1) * ROW_H)
		r:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * ROW_H)
		r.bg = r:CreateTexture(nil, "BACKGROUND")
		r.bg:SetAllPoints()
		r.name = UI.Text(r, 12, T.text, "")
		r.name:SetPoint("LEFT", 10, 0)
		r.tag = UI.Text(r, 11, T.green, "", "RIGHT")
		r.tag:SetPoint("RIGHT", -10, 0)
		r:SetScript("OnEnter", function(self) if self.profile ~= NUI.profileName then self.bg:SetColorTexture(unpack(T.hover)) end end)
		r:SetScript("OnLeave", function(self) if self.profile ~= NUI.profileName then self.bg:SetColorTexture(0, 0, 0, 0) end end)
		r:SetScript("OnClick", function(self)
			if self.profile and self.profile ~= NUI.profileName then
				local target = self.profile
				if Result(NUI:SwitchProfile(target)) then SetStatus("Switched to " .. target .. ".") end
			end
		end)
		rows[i] = r
	end

	local function RefreshList()
		local names = NUI:GetProfileNames()
		local maxOffset = math.max(0, #names - VISIBLE_ROWS)
		offset = math.min(math.max(offset, 0), maxOffset)
		more:SetShown(#names > VISIBLE_ROWS)
		for i, r in ipairs(rows) do
			local name = names[offset + i]
			r.profile = name
			if name then
				local active = (name == NUI.profileName)
				r.name:SetText(name)
				r.name:SetTextColor(unpack(active and T.gold or T.text))
				r.tag:SetText(active and "active" or "")
				r.bg:SetColorTexture(unpack(active and T.selected or { 0, 0, 0, 0 }))
				r:Show()
			else
				r:Hide()
			end
		end
	end
	list:SetScript("OnMouseWheel", function(_, delta)
		offset = offset - delta
		RefreshList()
	end)

	-- Create / copy -----------------------------------------------------------------
	local nameBox = UI.EditBox(page, 170, 26, 32)
	nameBox:SetPoint("TOPLEFT", 0, -(22 + VISIBLE_ROWS * ROW_H + 14))
	local nameHint = UI.Text(nameBox, 12, T.grey, "New profile name")
	nameHint:SetPoint("LEFT", 8, 0)
	nameBox:SetScript("OnTextChanged", function(self) nameHint:SetShown(self:GetText() == "") end)

	local newBtn = UI.Button(page, "New", 70, 26, function()
		if Result(NUI:CreateProfile(nameBox:GetText(), false)) then
			SetStatus("Created " .. NUI.profileName .. " with default settings.")
			nameBox:SetText("")
		end
	end)
	newBtn:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
	local copyBtn = UI.Button(page, "Copy current", 100, 26, function()
		local from = NUI.profileName
		if Result(NUI:CreateProfile(nameBox:GetText(), true)) then
			SetStatus("Copied " .. from .. " to " .. NUI.profileName .. ".")
			nameBox:SetText("")
		end
	end)
	copyBtn:SetPoint("LEFT", newBtn, "RIGHT", 8, 0)

	-- Reset / delete (second click confirms) -------------------------------------------
	local function ConfirmButton(label, action)
		local b
		local token = 0
		b = UI.Button(page, label, 140, 26, function(self)
			if self.armed then
				self.armed = false
				token = token + 1
				self:SetLabel(label)
				action()
			else
				self.armed = true
				token = token + 1
				local mine = token
				self:SetLabel("Click again to confirm")
				C_Timer.After(3, function()
					if b.armed and token == mine then
						b.armed = false
						b:SetLabel(label)
					end
				end)
			end
		end, "danger")
		return b
	end
	local resetBtn = ConfirmButton("Reset profile", function()
		NUI:ResetProfile()
		SetStatus("Profile reset to defaults.")
	end)
	resetBtn:SetPoint("TOPLEFT", nameBox, "BOTTOMLEFT", 0, -10)
	local delBtn = ConfirmButton("Delete profile", function()
		local gone = NUI.profileName
		if Result(NUI:DeleteProfile(gone)) then SetStatus("Deleted " .. gone .. ".") end
	end)
	delBtn:SetPoint("LEFT", resetBtn, "RIGHT", 8, 0)

	-- Share -------------------------------------------------------------------------
	local div = UI.Divider(page)
	div:SetPoint("TOPLEFT", resetBtn, "BOTTOMLEFT", 0, -14)
	div:SetWidth(466)
	local shareHead = UI.Text(page, 13, T.gold, "Share")
	shareHead:SetPoint("TOPLEFT", div, "BOTTOMLEFT", 0, -10)

	local exportBtn = UI.Button(page, "Export", 80, 26)
	exportBtn:SetPoint("TOPLEFT", shareHead, "BOTTOMLEFT", 0, -10)
	local exportBox = UI.EditBox(page, 378, 26, 0)
	exportBox:SetPoint("LEFT", exportBtn, "RIGHT", 8, 0)
	exportBtn:SetScript("OnClick", function()
		local str, err = NUI:ExportProfile()
		if str then
			exportBox:SetText(str)
			exportBox:SetFocus()
			exportBox:HighlightText()
			SetStatus("Press Ctrl+C to copy the string.")
		else
			SetStatus(err, true)
		end
	end)

	local importBtn = UI.Button(page, "Import", 80, 26)
	importBtn:SetPoint("TOPLEFT", exportBtn, "BOTTOMLEFT", 0, -10)
	local importName = UI.EditBox(page, 110, 26, 32)
	importName:SetPoint("LEFT", importBtn, "RIGHT", 8, 0)
	local importNameHint = UI.Text(importName, 12, T.grey, "Name")
	importNameHint:SetPoint("LEFT", 8, 0)
	importName:SetScript("OnTextChanged", function(self) importNameHint:SetShown(self:GetText() == "") end)
	local importBox = UI.EditBox(page, 260, 26, 0)
	importBox:SetPoint("LEFT", importName, "RIGHT", 8, 0)
	local importHint = UI.Text(importBox, 12, T.grey, "Paste a profile string")
	importHint:SetPoint("LEFT", 8, 0)
	importBox:SetScript("OnTextChanged", function(self) importHint:SetShown(self:GetText() == "") end)
	importBtn:SetScript("OnClick", function()
		if Result(NUI:ImportProfile(importName:GetText(), importBox:GetText())) then
			SetStatus("Imported and switched to " .. NUI.profileName .. ".")
			importName:SetText("")
			importBox:SetText("")
		end
	end)

	if not NUI:CanShareProfiles() then
		exportBtn:Disable()
		importBtn:Disable()
		SetStatus("Sharing is not available on this game client.", true)
	end

	page.RefreshList = RefreshList
end

function M:Refresh(page)
	page.RefreshList()
end
