-- Colours and shared constants taken from the owner's options-window mock-up.
-- Near-black panels, gold accents, grey secondary text, green for "On", dark red for reload/danger.

local _, NUI = ...

NUI.Theme = {
	bg        = { 0.040, 0.040, 0.040, 0.98 },
	panel     = { 0.030, 0.030, 0.030, 1.00 },
	field     = { 0.075, 0.075, 0.075, 1.00 },
	border    = { 0.40, 0.32, 0.13, 1.00 },   -- bronze
	borderDim = { 0.18, 0.16, 0.10, 1.00 },
	gold      = { 1.00, 0.82, 0.00, 1.00 },
	text      = { 0.92, 0.92, 0.92, 1.00 },
	grey      = { 0.60, 0.60, 0.60, 1.00 },
	dim       = { 0.38, 0.38, 0.38, 1.00 },
	green     = { 0.30, 0.85, 0.45, 1.00 },
	red       = { 0.42, 0.07, 0.05, 1.00 },
	redHover  = { 0.58, 0.10, 0.07, 1.00 },
	selected  = { 0.17, 0.13, 0.06, 1.00 },
	hover     = { 0.09, 0.09, 0.09, 1.00 },
	error     = { 1.00, 0.35, 0.30, 1.00 },

	flat = "Interface\\Buttons\\WHITE8X8",
	logo = "Interface\\AddOns\\NitexUI\\Media\\Logo",
	font = STANDARD_TEXT_FONT, -- Blizzard's own default font
}

NUI.UI = {}
