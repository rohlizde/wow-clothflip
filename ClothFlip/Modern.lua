-- The new auction house (WoW Forever uses it). Cloth comes back either as a commodity (one quantity at a quoted
-- price, bought in two steps) or as separate auctions of a stack each (one press buys one auction). The answer to
-- the search says which; both are handled.
local _, ns = ...
local Modern = {}
ns.Modern = Modern

local scanning, quote, asked -- quote = commodity purchase awaiting its second press; asked = time of the last query

function Modern.Reset()
  if quote and C_AuctionHouse.CancelCommoditiesPurchase then C_AuctionHouse.CancelCommoditiesPurchase() end
  scanning, quote, asked, ns.deals = nil, nil, nil, {}
end

function Modern.Scan(cloth)
  scanning, quote, ns.deals = cloth, nil, {}
  local when = GetTime()
  asked = when
  C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(cloth.id), {}, true)
  ns.SetStatus("Scanning for " .. cloth.name .. "…")
  C_Timer.After(6, function()
    if asked == when and scanning == cloth and #ns.deals == 0 and ns.status:find("^Scanning") then
      ns.SetStatus("No answer from the auction house. Is it open on the Browse tab? Press Scan again.")
      ns.Print("no answer to the search for " .. cloth.name .. " after 6 seconds.")
    end
  end)
end

local function report(cloth, limit)
  if #ns.deals == 0 then
    ns.SetStatus(("No %s under %s a piece."):format(cloth.name, ns.Money(limit)))
  end
  ns.Print(("scan: %d deal(s) for %s under %s a piece."):format(#ns.deals, cloth.name, ns.Money(limit)))
end

-- Commodity: every piece at or under the limit, within the budget, as one quantity.
function Modern.CollectCommodity(itemId)
  local cloth = scanning
  if not cloth or itemId ~= cloth.id then return end
  asked = nil
  local rows = {}
  for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemId) do
    local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemId, i)
    if r and not r.containsOwnerItem then table.insert(rows, { quantity = r.quantity, unitPrice = r.unitPrice }) end
  end
  table.sort(rows, function(a, b) return a.unitPrice < b.unitPrice end)
  local limit = ns.Limit()
  local quantity, total = ns.CommodityQuantity(rows, limit, math.min(ns.Left(), GetMoney()))
  ns.deals = quantity > 0 and { { commodity = true, count = quantity, buyout = total, unit = total / quantity } } or {}
  if quantity > 0 then
    ns.SetStatus(("%d %s, %s in all. Press Buy for a quote."):format(quantity, cloth.name, ns.Money(total)))
  end
  report(cloth, limit)
end

-- Separate auctions: each one under the limit, cheapest per piece first.
function Modern.CollectItems(itemKey)
  local cloth = scanning
  if not cloth or not itemKey or itemKey.itemID ~= cloth.id then return end
  asked = nil
  local limit = ns.Limit()
  local deals = {}
  for i = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
    local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
    if r and r.buyoutAmount and r.buyoutAmount > 0 and r.quantity and r.quantity > 0
        and not r.containsOwnerItem and not r.containsAccountItem then
      local unit = r.buyoutAmount / r.quantity
      if unit <= limit then
        table.insert(deals, { auctionID = r.auctionID, count = r.quantity, buyout = r.buyoutAmount, unit = unit })
      end
    end
  end
  table.sort(deals, function(a, b)
    if a.unit ~= b.unit then return a.unit < b.unit end
    return a.count > b.count
  end)
  ns.deals = deals
  if #deals > 0 then
    ns.SetStatus(("%d deal(s) under %s a piece. Press Buy (or your key) for each."):format(#deals, ns.Money(limit)))
  end
  report(cloth, limit)
end

local function affordable(deal)
  if deal.buyout > GetMoney() then return ns.SetStatus("Not enough money for the next deal.") end
  if deal.buyout > ns.Left() then
    return ns.SetStatus("The next deal is over what is left of the budget (/cf budget).")
  end
  return true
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
  if not affordable(deal) then return end
  if deal.commodity then
    quote = { itemId = cloth.id, quantity = deal.count }
    C_AuctionHouse.StartCommoditiesPurchase(cloth.id, deal.count)
    return ns.SetStatus("Asking for a price…")
  end
  C_AuctionHouse.PlaceBid(deal.auctionID, deal.buyout)
  ns.spent = ns.spent + deal.buyout
  table.remove(ns.deals, 1)
  ns.Print(("bought %d %s for %s (%s each)."):format(deal.count, cloth.name, ns.Money(deal.buyout), ns.Money(deal.unit)))
  ns.SetStatus(#ns.deals > 0 and ("%d deal(s) left."):format(#ns.deals) or "All deals bought; press Scan.")
end

local function priced(unitPrice, totalPrice)
  if not quote then return end
  if unitPrice > ns.Limit() or totalPrice > ns.Left() or totalPrice > GetMoney() then
    C_AuctionHouse.CancelCommoditiesPurchase()
    quote = nil
    return ns.SetStatus(("The price moved to %s a piece; not buying. Press Scan."):format(ns.Money(unitPrice)))
  end
  quote.total, quote.ready = totalPrice, true
  ns.SetStatus(("%d for %s (%s each). Press Buy again to confirm."):format(
    quote.quantity, ns.Money(totalPrice), ns.Money(unitPrice)))
end

local events = CreateFrame("Frame")
if C_AuctionHouse and C_AuctionHouse.SendSearchQuery then
  for _, event in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED",
      "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_SHOW_ERROR" }) do
    pcall(events.RegisterEvent, events, event) -- an event this client lacks is skipped, not an error
  end
end
events:SetScript("OnEvent", function(_, event, a, b)
  if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    Modern.CollectCommodity(a)
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    Modern.CollectItems(a)
  elseif event == "COMMODITY_PRICE_UPDATED" then
    priced(a, b)
  elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
    quote = nil
    ns.SetStatus("The auction house refused that purchase. Press Scan.")
  elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
    ns.Print("the auction house said no (error " .. tostring(a) .. "). Press Scan to look again.")
  end
end)
