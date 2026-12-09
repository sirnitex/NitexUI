-- Nitex Essentials: Damage Meter (tweaks for Blizzard's built-in damage meter, Retail 12.x).
-- Shared helpers for the submodules in this folder: session window discovery.
-- Blizzard_DamageMeter creates its windows lazily (DamageMeter:SetupSessionWindow), so each
-- submodule registers a window handler; the hook is installed once and every handler checks
-- its own live setting first (hooks cannot be removed).
local _, NE = ...

local _G, pairs, ipairs, next, setmetatable = _G, pairs, ipairs, next, setmetatable
local hooksecurefunc, CreateFrame = hooksecurefunc, CreateFrame
local C_AddOns = C_AddOns

local M = NE:NewModule("damagemeter", {
	name = "Damage Meter",
	desc = "Tweaks for Blizzard's built-in damage meter. Retail.",
	order = 28,
})

M.options = {}

-- Built-in meter exists on Retail 12.x only.
M.SUPPORTED = C_DamageMeter ~= nil

function M:DB()
	return NE.db.modules.damagemeter
end

function M:SubDB(key)
	return NE.db.modules.damagemeter.sub[key]
end

function M:ApplyAll()
	for _, s in ipairs(self.subs) do
		if s.active and s.Apply then s:Apply() end
	end
end

NE:On("PROFILE_CHANGED", function() M:ApplyAll() end)

------------------------------------------------------------------------
-- Session windows
------------------------------------------------------------------------
local handlers = {} -- [sub] = fn(window, index)
local seen = setmetatable({}, { __mode = "k" }) -- [window] = index
local hooked, loader

local function Owner()
	return _G.DamageMeter
end

-- Runs on discovery and on every SetupSessionWindow (each time Blizzard shows a window), so
-- handlers must be idempotent.
local function Announce(win, index)
	if not win then return end
	seen[win] = index
	for _, fn in pairs(handlers) do fn(win, index) end
end

local function ScanExisting()
	local dm = Owner()
	local list = dm and dm.windowDataList
	if not list then return end
	for i, data in pairs(list) do
		Announce(data.sessionWindow, i)
	end
end

local function InstallHook()
	local dm = Owner()
	if hooked or not dm or not dm.SetupSessionWindow then return end
	hooked = true
	hooksecurefunc(dm, "SetupSessionWindow", function(_, index, data)
		Announce(data and data.sessionWindow, index)
	end)
	ScanExisting()
end

local function WhenLoaded()
	if Owner() then
		InstallHook()
		return
	end
	if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("Blizzard_DamageMeter") then return end
	loader = loader or CreateFrame("Frame")
	loader:SetScript("OnEvent", function(self, _, name)
		if name == "Blizzard_DamageMeter" then
			self:UnregisterAllEvents()
			InstallHook()
		end
	end)
	loader:RegisterEvent("ADDON_LOADED")
end

-- fn(window, index) runs for every current and future session window, and again each time
-- Blizzard sets one up (shows it). Index 1 is the primary
-- window (size/position owned by Edit Mode); 2 and 3 are free-floating.
function M.WatchWindows(sub, fn)
	if not M.SUPPORTED then return end
	if not handlers[sub] then
		handlers[sub] = fn
		for win, index in pairs(seen) do fn(win, index) end
	end
	WhenLoaded()
end

function M.UnwatchWindows(sub)
	handlers[sub] = nil
	if loader and not next(handlers) then loader:UnregisterAllEvents() end
end

-- Every known window (shown or not) with its index.
function M.ForEachWindow(fn)
	for win, index in pairs(seen) do fn(win, index) end
end

function M.GetWindowIndex(win)
	return seen[win]
end
