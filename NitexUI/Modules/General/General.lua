-- General: the homepage. Always available, holds the basic housekeeping options.
-- Its one behavioural option (login message) is off by default and does nothing until ticked.

local _, NUI = ...
local T, UI = NUI.Theme, NUI.UI

local M = NUI:NewModule("General", {
	title = "General",
	desc = "Welcome to NitexUI. Pick a module on the left and tick Enabled to turn it on. Nothing runs until you do.",
	order = 0,
	alwaysOn = true,
	defaults = {
		loginMessage = false,
	},
})

function M:OnEnable(db)
	-- Only on the real login, not when switching profiles.
	if NUI.loggingIn and db.loginMessage then
		NUI:Print("v" .. NUI.version .. " loaded. Profile: " .. tostring(NUI.profileName) .. ". Type /nitex to open the settings.")
	end
end

local function CountEnabled()
	local on, total = 0, 0
	for _, key in ipairs(NUI.moduleOrder) do
		local m = NUI.modules[key]
		if not m.alwaysOn then
			total = total + 1
			if NUI:IsModuleEnabled(key) then on = on + 1 end
		end
	end
	return on, total
end

function M:BuildOptions(page)
	local y = 0
	local function Heading(text)
		local h = UI.Text(page, 13, T.gold, text)
		h:SetPoint("TOPLEFT", 0, -y)
		y = y + 24
	end

	Heading("Status")
	page.version = UI.Text(page, 12, T.text, "")
	page.version:SetPoint("TOPLEFT", 0, -y); y = y + 20
	page.profile = UI.Text(page, 12, T.text, "")
	page.profile:SetPoint("TOPLEFT", 0, -y); y = y + 20
	page.modules = UI.Text(page, 12, T.text, "")
	page.modules:SetPoint("TOPLEFT", 0, -y); y = y + 34

	Heading("Options")
	page.login = UI.Checkbox(page, "Show a message in chat when you log in", function(checked)
		NUI:GetModuleDB("General").loginMessage = checked
	end)
	page.login:SetPoint("TOPLEFT", 0, -y); y = y + 36

	local resetPos = UI.Button(page, "Reset window position", 170, 26, function()
		local ui = NUI.global.ui
		ui.point, ui.relPoint, ui.x, ui.y = nil, nil, nil, nil
		local w = _G.NitexUIWindow
		if w then
			w:ClearAllPoints()
			w:SetPoint("CENTER")
		end
	end)
	resetPos:SetPoint("TOPLEFT", 0, -y); y = y + 46

	Heading("Commands")
	local cmds = UI.Text(page, 12, T.grey,
		"/nitex                 open or close this window\n" ..
		"/nitex profile         show the active profile\n" ..
		"/nitex profile Name    switch to a profile")
	cmds:SetPoint("TOPLEFT", 0, -y)
	cmds:SetSpacing(4)
end

function M:Refresh(page)
	local db = NUI:GetModuleDB("General")
	page.login:SetChecked(db.loginMessage)
	page.version:SetText("Version: " .. NUI.version)
	page.profile:SetText("Active profile: " .. tostring(NUI.profileName))
	local on, total = CountEnabled()
	page.modules:SetText("Modules enabled: " .. on .. " of " .. total)
end
