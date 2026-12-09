-- Nitex Essentials: General > Profiles section.
-- New, switch, duplicate, rename, reset, copy from, delete, import and export.
local _, NE = ...

local ipairs = ipairs
local General = NE:GetModule("general")

local LABEL_W = 116
local ROW_GAP = 36

function General:BuildProfiles(page, y)
	local UI, T = NE.UI, NE.Theme
	local C = T.colors
	local PAD = 16

	local card = UI.Frame(page, C.panel, C.border)
	card:SetPoint("TOPLEFT", PAD, y)
	card:SetPoint("TOPRIGHT", -PAD, y)

	local title = UI.Text(card, "heading", "Profiles")
	title:SetPoint("TOPLEFT", 14, -14)
	local desc = UI.Text(card, "small", "Profiles are shared by all characters. Each character remembers its own active profile.")
	desc:SetPoint("TOPLEFT", 14, -36)

	local yy = -66
	local function Row(text)
		local l = UI.Text(card, "label", text, C.textDim)
		l:SetPoint("TOPLEFT", 14, yy - 5)
		local rowY = yy
		yy = yy - ROW_GAP
		return 14 + LABEL_W, rowY
	end
	local function Separator()
		local s = UI.Separator(card)
		s:SetPoint("TOPLEFT", 14, yy + 6)
		s:SetPoint("TOPRIGHT", -14, yy + 6)
		yy = yy - 12
	end

	local copySource, deleteTarget

	local function ProfileItems(excludeActive, selected)
		local items = {}
		for _, name in ipairs(NE:GetProfileList()) do
			if not (excludeActive and name == NE.profileName) then
				items[#items + 1] = { text = name, value = name, selected = name == selected }
			end
		end
		return items
	end

	local function Result(ok, msg)
		return ok, msg
	end

	-- Active profile
	local x, ry = Row("Active profile")
	local active = UI.Dropdown(card, 240, function()
		return ProfileItems(false, NE.profileName)
	end, function(name)
		NE:SetProfile(name)
	end)
	active:SetPoint("TOPLEFT", x, ry)
	local charText = UI.Text(card, "small")
	charText:SetPoint("LEFT", active, "RIGHT", 12, 0)
	charText:SetWidth(190)
	charText:SetWordWrap(false)

	-- Manage (acts on the active profile)
	x, ry = Row("Manage")
	local newBtn = UI.Button(card, "New", 80, "primary")
	newBtn:SetPoint("TOPLEFT", x, ry)
	local dupBtn = UI.Button(card, "Duplicate", 90)
	dupBtn:SetPoint("LEFT", newBtn, "RIGHT", 8, 0)
	local renameBtn = UI.Button(card, "Rename", 80)
	renameBtn:SetPoint("LEFT", dupBtn, "RIGHT", 8, 0)
	local resetBtn = UI.Button(card, "Reset", 80, "danger")
	resetBtn:SetPoint("LEFT", renameBtn, "RIGHT", 8, 0)

	newBtn:SetScript("OnClick", function()
		UI.Prompt({
			title = "New profile",
			text = "Creates a new profile with your current settings and switches to it.",
			input = true,
			acceptText = "Create",
			onAccept = function(value)
				local ok, res = NE:NewProfile(value)
				if ok then NE:Print("Created and switched to profile '%s'.", res) end
				return Result(ok, res)
			end,
		})
	end)

	dupBtn:SetScript("OnClick", function()
		local src = NE.profileName
		UI.Prompt({
			title = "Duplicate profile",
			text = "Creates a copy of '" .. src .. "'. You stay on the current profile.",
			input = true,
			default = src .. " copy",
			acceptText = "Duplicate",
			onAccept = function(value)
				local ok, res = NE:DuplicateProfile(src, value)
				if ok then NE:Print("Duplicated '%s' as '%s'.", src, res) end
				return Result(ok, res)
			end,
		})
	end)

	renameBtn:SetScript("OnClick", function()
		local old = NE.profileName
		UI.Prompt({
			title = "Rename profile",
			text = "New name for '" .. old .. "'.",
			input = true,
			default = old,
			acceptText = "Rename",
			onAccept = function(value)
				return Result(NE:RenameProfile(old, value))
			end,
		})
	end)

	resetBtn:SetScript("OnClick", function()
		UI.Prompt({
			title = "Reset profile",
			text = "Reset '" .. NE.profileName .. "' to default settings? Everything will be turned off. This cannot be undone.",
			acceptText = "Reset",
			style = "danger",
			onAccept = function()
				return Result(NE:ResetProfile())
			end,
		})
	end)

	Separator()

	-- Copy from
	x, ry = Row("Copy from")
	local copyDD = UI.Dropdown(card, 240, function()
		return ProfileItems(true, copySource)
	end, function(name)
		copySource = name
		page.Refresh()
	end)
	copyDD:SetPoint("TOPLEFT", x, ry)
	local copyBtn = UI.Button(card, "Copy", 80)
	copyBtn:SetPoint("LEFT", copyDD, "RIGHT", 8, 0)
	copyBtn:SetScript("OnClick", function()
		local src, dst = copySource, NE.profileName
		if not src then return end
		UI.Prompt({
			title = "Copy settings",
			text = "Overwrite all settings in '" .. dst .. "' with the settings from '" .. src .. "'?",
			acceptText = "Copy",
			style = "danger",
			onAccept = function()
				local ok, err = NE:CopyProfile(src)
				if ok then
					NE:Print("Copied '%s' into '%s'.", src, dst)
					copySource = nil
				end
				return Result(ok, err)
			end,
		})
	end)

	-- Delete
	x, ry = Row("Delete")
	local deleteDD = UI.Dropdown(card, 240, function()
		return ProfileItems(true, deleteTarget)
	end, function(name)
		deleteTarget = name
		page.Refresh()
	end)
	deleteDD:SetPoint("TOPLEFT", x, ry)
	local deleteBtn = UI.Button(card, "Delete", 80, "danger")
	deleteBtn:SetPoint("LEFT", deleteDD, "RIGHT", 8, 0)
	deleteBtn:SetScript("OnClick", function()
		local name = deleteTarget
		if not name then return end
		UI.Prompt({
			title = "Delete profile",
			text = "Delete '" .. name .. "'? This cannot be undone.",
			acceptText = "Delete",
			style = "danger",
			onAccept = function()
				local ok, err = NE:DeleteProfile(name)
				if ok then
					NE:Print("Deleted profile '%s'.", name)
					deleteTarget = nil
				end
				return Result(ok, err)
			end,
		})
	end)

	Separator()

	-- Share
	x, ry = Row("Share")
	local importBtn = UI.Button(card, "Import", 80)
	importBtn:SetPoint("TOPLEFT", x, ry)
	local exportBtn = UI.Button(card, "Export", 80)
	exportBtn:SetPoint("LEFT", importBtn, "RIGHT", 8, 0)

	exportBtn:SetScript("OnClick", function()
		UI.TextDialog({
			title = "Export profile: " .. NE.profileName,
			text = NE:ExportProfile(),
			hint = "Press Ctrl+C to copy the text, then share it.",
			readOnly = true,
		})
	end)

	importBtn:SetScript("OnClick", function()
		UI.TextDialog({
			title = "Import profile",
			hint = "Paste a Nitex Essentials profile string (Ctrl+V).",
			acceptText = "Next",
			onAccept = function(str)
				local ok, payload = NE:DecodeProfileString(str)
				if not ok then return false, payload end
				local suggested = payload.name
				if NE:ProfileExists(suggested) then suggested = suggested .. " (imported)" end
				UI.Prompt({
					title = "Name the imported profile",
					text = "The profile is added to your list. Switch to it under Active profile.",
					input = true,
					default = suggested,
					acceptText = "Import",
					onAccept = function(value)
						local added, res = NE:AddProfile(value, payload.data)
						if added then NE:Print("Imported profile '%s'.", res) end
						return Result(added, res)
					end,
				})
				return true
			end,
		})
	end)

	card:SetHeight(-yy + 4)

	local function Refresh()
		local multiple = #NE:GetProfileList() > 1
		if copySource and (copySource == NE.profileName or not NE:ProfileExists(copySource)) then copySource = nil end
		if deleteTarget and (deleteTarget == NE.profileName or not NE:ProfileExists(deleteTarget)) then deleteTarget = nil end

		active:SetValue(NE.profileName)
		charText:SetText("Character: " .. NE:GetCharKey())
		copyDD:SetValue(copySource or "Select profile...", not copySource)
		copyDD:SetEnabled(multiple)
		copyBtn:SetEnabled(copySource ~= nil)
		deleteDD:SetValue(deleteTarget or "Select profile...", not deleteTarget)
		deleteDD:SetEnabled(multiple)
		deleteBtn:SetEnabled(deleteTarget ~= nil)
	end

	return y - (-yy + 4), Refresh
end
