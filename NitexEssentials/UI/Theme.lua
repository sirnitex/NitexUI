-- Nitex Essentials: visual profile (colors, fonts, spacing, skinning).
local _, NE = ...

local unpack, GetLocale = unpack, GetLocale

local T = {}
NE.Theme = T

T.WHITE = "Interface\\Buttons\\WHITE8X8"
T.LOGO = "Interface\\AddOns\\NitexEssentials\\Media\\Logo"
-- Bundled font. SetFont on a missing file errors on Retail: keep this path in sync with Media/Fonts.
T.FONT = "Interface\\AddOns\\NitexEssentials\\Media\\Fonts\\Expressway.ttf"
T.BACKDROP_TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil

T.colors = {
	bg       = { 0.055, 0.063, 0.078, 0.96 }, -- #0E1014
	panel    = { 0.086, 0.102, 0.129, 1 },    -- #161A21
	hover    = { 0.122, 0.145, 0.188, 1 },    -- #1F2530
	border   = { 0.165, 0.192, 0.239, 1 },    -- #2A313D
	borderHi = { 0.227, 0.259, 0.314, 1 },    -- #3A4250
	accent   = { 0.902, 0.722, 0.290, 1 },    -- #E6B84A
	accentHi = { 0.949, 0.812, 0.455, 1 },    -- #F2CF74
	off      = { 0.420, 0.451, 0.514, 1 },    -- #6B7383
	text     = { 0.910, 0.902, 0.882, 1 },    -- #E8E6E1
	textDim  = { 0.604, 0.639, 0.698, 1 },    -- #9AA3B2
	danger   = { 0.851, 0.325, 0.310, 1 },    -- #D9534F
	dangerBd = { 0.290, 0.165, 0.165, 1 },    -- #4A2A2A
}

T.space = { xs = 4, s = 8, m = 12, l = 16, xl = 24 }

local BACKDROP = { bgFile = T.WHITE, edgeFile = T.WHITE, edgeSize = 1 }

function T.Skin(frame, bg, border)
	frame:SetBackdrop(BACKDROP)
	frame:SetBackdropColor(unpack(bg or T.colors.panel))
	frame:SetBackdropBorderColor(unpack(border or T.colors.border))
end

-- Fonts are created on first use (options opened), not at load.
local fonts
local function CreateFonts()
	-- Expressway on Latin clients; WoW's default font where Expressway lacks glyphs
	-- (koKR/zhCN/zhTW/ruRU) or if the file is missing.
	local locale = GetLocale()
	local nonLatin = locale == "koKR" or locale == "zhCN" or locale == "zhTW" or locale == "ruRU"
	local FALLBACK = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
	local HEAD = (not nonLatin and T.FONT) or FALLBACK
	local BODY = HEAD
	local c = T.colors

	local function Make(name, file, size, color)
		local f = CreateFont(name)
		f:SetFont(file, size, "")
		f:SetTextColor(unpack(color))
		f:SetShadowOffset(0, 0)
		f:SetShadowColor(0, 0, 0, 0)
		return f
	end

	fonts = {
		title   = Make("NitexFontTitle", HEAD, 18, c.accent),
		heading = Make("NitexFontHeading", HEAD, 14, c.text),
		label   = Make("NitexFontLabel", BODY, 13, c.text),
		small   = Make("NitexFontSmall", BODY, 11, c.textDim),
	}
end

function T.Font(name)
	if not fonts then CreateFonts() end
	return fonts[name] or fonts.label
end
