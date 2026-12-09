-- Nitex Essentials: Quality of Life > Merchant (auto sell junk, auto repair).
-- Junk is sold in small batches (the server drops rapid sells) while the merchant is open.
local _, NE = ...

local M = NE:GetModule("qol")
local _G, CreateFrame, C_Timer = _G, CreateFrame, C_Timer
local C_Container = _G.C_Container

local S = M:NewSub("merchant", {
	name = "Merchant",
	desc = "Sell junk and repair automatically at vendors.",
	defaults = { sellJunk = false, autoRepair = false, guildRepair = false },
})

S.options = {
	{ key = "sellJunk", name = "Auto sell junk", desc = "Sells gray items when you open a vendor." },
	{ key = "autoRepair", name = "Auto repair", desc = "Repairs all gear when you open a vendor that can repair." },
	{ key = "guildRepair", name = "Use guild bank first", desc = "Auto repair uses guild funds when allowed, then your own gold." },
}

local function Want(key)
	return S.active and M:SubDB("merchant")[key] == true
end

------------------------------------------------------------------------
-- Sell junk
------------------------------------------------------------------------
local BATCH, DELAY, MAX_PASSES = 10, 0.2, 30
local LAST_BAG = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
local NumSlots = C_Container and C_Container.GetContainerNumSlots or _G.GetContainerNumSlots
local UseItem = C_Container and C_Container.UseContainerItem or _G.UseContainerItem

-- Returns quality, locked, noValue for a bag slot (or nil if empty).
local function SlotInfo(bag, slot)
	if C_Container and C_Container.GetContainerItemInfo then
		local info = C_Container.GetContainerItemInfo(bag, slot)
		if info then return info.quality, info.isLocked, info.hasNoValue end
		return nil
	end
	local tex, _, locked, quality, _, _, _, _, noValue = _G.GetContainerItemInfo(bag, slot)
	if tex then return quality, locked, noValue end
end

local merchantOpen, passes = false, 0

local function SellPass()
	if not merchantOpen or not Want("sellJunk") then return end
	passes = passes + 1
	local sold, more = 0, false
	for bag = 0, LAST_BAG do
		for slot = 1, NumSlots(bag) or 0 do
			local quality, locked, noValue = SlotInfo(bag, slot)
			if quality == 0 and not noValue then
				if sold >= BATCH or locked then
					more = true
				else
					UseItem(bag, slot)
					sold = sold + 1
				end
			end
		end
	end
	if (more or sold > 0) and passes < MAX_PASSES then
		C_Timer.After(DELAY, SellPass)
	end
end

local function SellJunk()
	if not NumSlots or not UseItem then return end
	passes = 0
	SellPass()
end

------------------------------------------------------------------------
-- Repair
------------------------------------------------------------------------
-- Copper -> "234g 0s 95c" with coin icons. GetMoneyString (Retail) or the coin texture
-- functions (C_CurrencyInfo on Retail, global on Classic era); plain g/s/c as fallback.
local function Money(v)
	if _G.GetMoneyString then return _G.GetMoneyString(v, true) end
	local ci = _G.C_CurrencyInfo
	if ci and ci.GetCoinTextureString then return ci.GetCoinTextureString(v) end
	if _G.GetCoinTextureString then return _G.GetCoinTextureString(v) end
	local g, s, c = floor(v / 10000), floor(v / 100) % 100, v % 100
	return format("|cffffd700%dg|r |cffc7c7cf%ds|r |cffeda55f%dc|r", g, s, c)
end

-- True if the guild bank can cover the cost (withdraw limit -1 = unlimited).
-- Bank balance reads 0 until the guild bank has been opened, so it only blocks when known.
local function GuildCanPay(cost)
	if not _G.IsInGuild() or not _G.CanGuildBankRepair or not _G.CanGuildBankRepair() then return false end
	local limit = _G.GetGuildBankWithdrawMoney and _G.GetGuildBankWithdrawMoney()
	if not limit or (limit ~= -1 and limit < cost) then return false end
	local bank = _G.GetGuildBankMoney and _G.GetGuildBankMoney() or 0
	return bank == 0 or bank >= cost
end

local function Repair()
	if not _G.CanMerchantRepair or not _G.CanMerchantRepair() then return end
	local cost, can = _G.GetRepairAllCost()
	if not can or not cost or cost <= 0 then return end
	if Want("guildRepair") and GuildCanPay(cost) then
		_G.RepairAllItems(true)
		NE:Print("Repaired for %s (guild bank).", Money(cost))
	elseif _G.GetMoney() >= cost then
		_G.RepairAllItems()
		NE:Print("Repaired for %s.", Money(cost))
	else
		NE:Print("Not enough gold to repair (%s).", Money(cost))
	end
end

------------------------------------------------------------------------
local events

local function OnEvent(_, event)
	if event == "MERCHANT_SHOW" then
		merchantOpen = true
		if Want("autoRepair") then Repair() end
		if Want("sellJunk") then SellJunk() end
	else
		merchantOpen = false
	end
end

function S:Apply()
	if not events then return end
	events:UnregisterAllEvents()
	if Want("sellJunk") or Want("autoRepair") then
		events:RegisterEvent("MERCHANT_SHOW")
		events:RegisterEvent("MERCHANT_CLOSED")
	else
		merchantOpen = false
	end
end

function S:OnEnable()
	events = events or CreateFrame("Frame")
	events:SetScript("OnEvent", OnEvent)
	self:Apply()
end

function S:OnDisable()
	merchantOpen = false
	if events then events:UnregisterAllEvents() end
end
