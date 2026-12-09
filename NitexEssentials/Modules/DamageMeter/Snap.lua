-- Nitex Essentials: Damage Meter > Snap.
-- Dropping a free-floating meter window (2 or 3) close to another window snaps it on:
--   above / below  -> same width, left edges aligned
--   left / right   -> same height, top edges aligned
-- with a 1 physical pixel gap. The primary window (1) belongs to Edit Mode and is never moved.
-- Links are stored per window index ("1:BOTTOM" = sits below window 1) and re-applied on login,
-- Edit Mode layout changes and UI scale changes. Attached windows follow when the window they hang
-- off moves or resizes. Event-driven only (drag/resize stop, OnSizeChanged, Edit Mode position).
local _, NE = ...

local M = NE:GetModule("damagemeter")
local _G, pairs, abs, tonumber, strmatch, setmetatable = _G, pairs, math.abs, tonumber, string.match, setmetatable
local CreateFrame, hooksecurefunc = CreateFrame, hooksecurefunc
local UIParent, PixelUtil = UIParent, PixelUtil

local S = M:NewSub("snap", {
	name = "Snap",
	desc = "Snap damage meter windows together.",
	defaults = { link2 = "", link3 = "" },
})

S.options = {}
S.info = "Drop window 2 or 3 next to another meter window. Above/below: same width. Side by side: same height. 1px gap."

local THRESHOLD = 16 -- UI units

local function DB()
	return NE.db.modules.damagemeter.sub.snap
end

local wins = {} -- [index] = window

------------------------------------------------------------------------
-- Links
------------------------------------------------------------------------
local function GetLink(index)
	local v = DB()["link" .. index]
	if not v or v == "" then return end
	local to, side = strmatch(v, "^(%d+):(%u+)$")
	return tonumber(to), side
end

local function SetLink(index, to, side)
	if index == 1 or DB()["link" .. index] == nil then return end
	DB()["link" .. index] = to and (to .. ":" .. side) or ""
end

------------------------------------------------------------------------
-- Geometry (screen space = UI units at effective scale 1)
------------------------------------------------------------------------
local function Rect(f)
	local l, b, w, h = f:GetRect()
	if not l then return end
	local s = f:GetEffectiveScale()
	return l * s, b * s, (l + w) * s, (b + h) * s
end

local function Gap()
	return PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor() or 1
end

local function Place(win, target, side)
	local tl, tb, tr, tt = Rect(target)
	local _, _, w, h = win:GetRect()
	if not tl or not w then return end
	local s, g = win:GetEffectiveScale(), Gap()
	local W, H = w * s, h * s
	local left, top
	if side == "BOTTOM" then
		W, left, top = tr - tl, tl, tb - g
	elseif side == "TOP" then
		W, left, top = tr - tl, tl, tt + g + H
	elseif side == "RIGHT" then
		H, left, top = tt - tb, tr + g, tt
	else -- LEFT
		H, left, top = tt - tb, tl - g - W, tt
	end
	win:SetSize(W / s, H / s)
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / s, top / s)
	if win:IsMovable() then win:SetUserPlaced(true) end
end

-- Closest edge of another shown window within THRESHOLD, or nil.
local function Detect(win, index)
	local l, b, r, t = Rect(win)
	if not l then return end
	local limit = THRESHOLD * win:GetEffectiveScale()
	local bestIndex, bestSide, bestD
	local function Try(i, side, d)
		if d < limit and (not bestD or d < bestD) then bestIndex, bestSide, bestD = i, side, d end
	end
	for i, o in pairs(wins) do
		if i ~= index and o:IsShown() then
			local ol, ob, or_, ot = Rect(o)
			if ol then
				if l < or_ and r > ol then
					Try(i, "BOTTOM", abs(t - ob))
					Try(i, "TOP", abs(b - ot))
				end
				if b < ot and t > ob then
					Try(i, "RIGHT", abs(l - or_))
					Try(i, "LEFT", abs(r - ol))
				end
			end
		end
	end
	return bestIndex, bestSide
end

------------------------------------------------------------------------
-- Apply links
------------------------------------------------------------------------
local placing = {}

local function PlaceLinked(index)
	local win = wins[index]
	local to, side = GetLink(index)
	local target = to and wins[to]
	if not win or not target or placing[index] then return end
	placing[index] = true
	Place(win, target, side)
	placing[index] = nil
end

-- Re-place every window attached (directly or through another) to `index`.
local function PlaceFollowers(index)
	for i = 2, 3 do
		local to = GetLink(i)
		if to == index and not placing[i] then
			PlaceLinked(i)
			PlaceFollowers(i)
		end
	end
end

local function PlaceAll()
	if not S.active then return end
	PlaceFollowers(1)
	-- Chains that do not start at the primary window (2 <-> 3 only).
	for i = 2, 3 do
		local to = GetLink(i)
		if to and to ~= 1 then PlaceLinked(i) end
	end
end

-- After the user dropped or resized window `index`.
local function Snap(index)
	if not S.active or index == 1 then return end
	local to, side = Detect(wins[index], index)
	if to then
		-- No cycles: the target must not already hang off this window.
		local other = GetLink(to)
		if other == index then SetLink(to, nil) end
		SetLink(index, to, side)
		PlaceLinked(index)
	else
		SetLink(index, nil)
	end
	PlaceFollowers(index)
end

------------------------------------------------------------------------
-- Hooks (installed once per window; each checks the live setting first)
------------------------------------------------------------------------
local hooked = setmetatable({}, { __mode = "k" })

local function OnSizeChanged(win)
	local i = M.GetWindowIndex(win)
	if i and S.active then PlaceFollowers(i) end
end

local function OnDragStop(win)
	local i = M.GetWindowIndex(win)
	if not i or not S.active then return end
	Snap(i)
end

local function OnResizeStop(button)
	local win = hooked[button]
	if win then OnDragStop(win) end
end

-- Primary window moved in Edit Mode (it follows the DamageMeter system frame).
local ownerHooked
local function OnOwnerMoved()
	if S.active then PlaceFollowers(1) end
end

local function OnWindow(win, index)
	wins[index] = win
	if not hooked[win] then
		hooked[win] = true
		win:HookScript("OnSizeChanged", OnSizeChanged)
		if index ~= 1 then
			win:HookScript("OnDragStop", OnDragStop)
			local rb = win.GetResizeButton and win:GetResizeButton()
			if rb then
				hooked[rb] = win
				rb:HookScript("OnMouseUp", OnResizeStop)
			end
		end
	end
	local dm = _G.DamageMeter
	if index == 1 and dm and dm.OnSystemPositionChange and not ownerHooked then
		ownerHooked = true
		hooksecurefunc(dm, "OnSystemPositionChange", OnOwnerMoved)
	end
	-- Blizzard just (re)positioned this window: put it back where it is linked.
	if S.active then
		if index == 1 then PlaceFollowers(1) else PlaceLinked(index) end
	end
end

------------------------------------------------------------------------
local events

function S:Apply()
	PlaceAll()
end

function S:OnEnable()
	if not M.SUPPORTED then return end
	M.WatchWindows(self, OnWindow)
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", PlaceAll)
	events:RegisterEvent("PLAYER_ENTERING_WORLD")
	events:RegisterEvent("UI_SCALE_CHANGED")
	events:RegisterEvent("DISPLAY_SIZE_CHANGED")
	events:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED")
	PlaceAll()
end

function S:OnDisable()
	if events then events:UnregisterAllEvents() end
	M.UnwatchWindows(self)
end
