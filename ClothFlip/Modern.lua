-- The modern auction house: cloth is a commodity, bought as a quantity at a quoted price in two steps.
-- First press asks for a quote; second press confirms it if the quote is still a deal.
local _, ns = ...
local Modern = {}
ns.Modern = Modern

local scanning, quote -- quote = { itemId, quantity, total } awaiting the second press

function Modern.Reset()
  if quote and C_AuctionHouse.CancelCommoditiesPurchase then C_AuctionHouse.CancelCommoditiesPurchase() end
  scanning, quote, ns.deals = nil, nil, {}
end

function Modern.Scan(cloth)
  scanning, quote = cloth, nil
  C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(cloth.id), {}, false)
  ns.SetStatus("Scanning for " .. cloth.name .. "…")
end

local function rows(itemId)
  local list = {}
  for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemId) do
    local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemId, i)
    if r and not r.containsOwnerItem then table.insert(list, { quantity = r.quantity, unitPrice = r.unitPrice }) end
  end
  return list
end

function Modern.Collect(itemId)
  local cloth = scanning
  if not cloth or itemId ~= cloth.id then return end
  local limit = ns.Limit()
  local quantity, total = ns.CommodityQuantity(rows(cloth.id), limit, math.min(ns.Left(), GetMoney()))
  ns.deals = quantity > 0 and { { count = quantity, buyout = total, unit = total / quantity } } or {}
  if quantity == 0 then
    ns.SetStatus(("No %s under %s a piece within the budget."):format(cloth.name, ns.Money(limit)))
  else
    ns.SetStatus(("%d %s under %s a piece, %s in all. Press Buy for a quote."):format(
      quantity, cloth.name, ns.Money(limit), ns.Money(total)))
  end
end

function Modern.BuyNext(cloth)
  if scanning ~= cloth then return ns.SetStatus("Press Scan first.") end
  if quote and quote.ready then
    C_AuctionHouse.ConfirmCommoditiesPurchase(quote.itemId, quote.quantity)
    ns.spent = ns.spent + quote.total
    ns.Print(("bought %d %s for %s."):format(quote.quantity, cloth.name, ns.Money(quote.total)))
    quote, ns.deals = nil, {}
    return ns.SetStatus("Bought. Press Scan to look again.")
  end
  local deal = ns.deals[1]
  if not deal then return ns.SetStatus("Nothing to buy; press Scan to look again.") end
  quote = { itemId = cloth.id, quantity = deal.count, expected = deal.buyout }
  C_AuctionHouse.StartCommoditiesPurchase(cloth.id, deal.count)
  ns.SetStatus("Asking for a price…")
end

local function priced(unitPrice, totalPrice)
  if not quote then return end
  local limit = ns.Limit()
  if unitPrice > limit or totalPrice > ns.Left() or totalPrice > GetMoney() then
    C_AuctionHouse.CancelCommoditiesPurchase()
    quote = nil
    return ns.SetStatus(("The price moved to %s a piece; not buying. Press Scan."):format(ns.Money(unitPrice)))
  end
  quote.total, quote.ready = totalPrice, true
  ns.SetStatus(("%d for %s (%s each). Press Buy again to confirm."):format(
    quote.quantity, ns.Money(totalPrice), ns.Money(unitPrice)))
end

local events = CreateFrame("Frame")
if C_AuctionHouse and C_AuctionHouse.StartCommoditiesPurchase then
  events:RegisterEvent("COMMODITY_SEARCH_RESULTS_UPDATED")
  events:RegisterEvent("COMMODITY_PRICE_UPDATED")
  events:RegisterEvent("COMMODITY_PRICE_UNAVAILABLE")
  events:RegisterEvent("COMMODITY_PURCHASE_FAILED")
end
events:SetScript("OnEvent", function(_, event, a, b)
  if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    Modern.Collect(a)
  elseif event == "COMMODITY_PRICE_UPDATED" then
    priced(a, b)
  elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
    quote = nil
    ns.SetStatus("The auction house refused that purchase. Press Scan.")
  end
end)
