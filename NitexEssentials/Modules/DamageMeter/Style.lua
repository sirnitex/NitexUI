-- Nitex Essentials: Damage Meter > Style.
-- Slug outline: re-applies each meter font string's own font with "OUTLINE, SLUG" (no shadow),
-- only on the bar text (names and values), not the window header. Originals are remembered per font string and restored when off.
-- Hide timer: the "[0:42]" combat timer in the header. Blizzard keeps writing it, so the font
-- string is hidden and pinned to 1px width (the type dropdown is anchored to its right edge).
local _, NE = ...

local M = NE:GetModule("damagemeter")
local setmetatable, hooksecurefunc = setmetatable, hooksecurefunc

local S = M:NewSub("style", {
	name = "Style",
	desc = "Font and header tweaks for the meter windows.",
	defaults = { slugOutline = false, hideTimer = false },
})

S.options = {
	{ key = "slugOutline", name = "Slug outline", desc = "Crisp outlined bar text (Slug renderer). The header is left as is." },
	{ key = "hideTimer", name = "Hide combat timer", desc = "Hides the combat timer in the window header." },
}

local SLUG = "OUTLINE, SLUG"

local function Want(key)
	return S.active and NE.db.modules.damagemeter.sub.style[key] == true
end

------------------------------------------------------------------------
-- Slug outline
------------------------------------------------------------------------
local orig = setmetatable({}, { __mode = "k" }) -- [fontString] = { flags, sx, sy }

local function Outline(fs, on)
	if not fs or not fs.SetFont then return end
	local path, size, flags = fs:GetFont()
	if not path then return end
	local o = orig[fs]
	if on then
		if o and flags == SLUG then return end
		if not o then
			local sx, sy = fs:GetShadowOffset()
			o = { flags = flags or "", sx = sx, sy = sy }
			orig[fs] = o
		end
		fs:SetFont(path, size, SLUG)
		fs:SetShadowOffset(0, 0)
	elseif o then
		fs:SetFont(path, size, o.flags)
		fs:SetShadowOffset(o.sx or 0, o.sy or 0)
		orig[fs] = nil
	end
end

local function OutlineEntry(e, on)
	Outline(e:GetName(), on)
	Outline(e:GetValue(), on)
end

local function OutlineWindow(win, on)
	for _, e in win:EnumerateEntryFrames() do OutlineEntry(e, on) end
	local lp = win:GetLocalPlayerEntry()
	if lp then OutlineEntry(lp, on) end
	local sw = win:GetSourceWindow()
	if sw then
		for _, e in sw:EnumerateEntryFrames() do OutlineEntry(e, on) end
	end
end

------------------------------------------------------------------------
-- Combat timer
------------------------------------------------------------------------
local timerHidden = setmetatable({}, { __mode = "k" })

local function Timer(win)
	local fs = win:GetSessionTimerFontString()
	if not fs then return end
	if Want("hideTimer") then
		if not timerHidden[fs] then
			timerHidden[fs] = true
			fs:Hide()
			fs:SetWidth(1)
		end
	elseif timerHidden[fs] then
		timerHidden[fs] = nil
		fs:SetWidth(0) -- 0 = size to text again
		fs:Show()
	end
end

------------------------------------------------------------------------
-- Hooks: catch entry frames the first time Blizzard initializes them.
------------------------------------------------------------------------
local hookedWindows = setmetatable({}, { __mode = "k" })

local function OnInitEntry(_, e)
	if Want("slugOutline") then OutlineEntry(e, true) end
end

local function OnSourceRefresh(sw)
	if not Want("slugOutline") then return end
	for _, e in sw:EnumerateEntryFrames() do OutlineEntry(e, true) end
end

local function Refresh(win)
	OutlineWindow(win, Want("slugOutline"))
	Timer(win)
end

local function OnWindow(win)
	if not hookedWindows[win] and win.InitEntry then
		hookedWindows[win] = true
		hooksecurefunc(win, "InitEntry", OnInitEntry)
		local sw = win.GetSourceWindow and win:GetSourceWindow()
		if sw and sw.Refresh then hooksecurefunc(sw, "Refresh", OnSourceRefresh) end
	end
	Refresh(win)
end

function S:Apply()
	if not M.SUPPORTED then return end
	M.ForEachWindow(Refresh)
end

function S:OnEnable()
	if not M.SUPPORTED then return end
	M.WatchWindows(self, OnWindow)
	self:Apply()
end

function S:OnDisable()
	if not M.SUPPORTED then return end
	M.UnwatchWindows(self)
	self:Apply()
end
