-- The new auction house (WoW Forever uses it). Cloth comes back either as a commodity (one quantity at a quoted
-- price, bought in two steps) or as separate auctions of a stack each (one press buys one auction).
--
-- The auction house takes one request at a time and silently drops one sent while it is busy. A search can wait
-- for it to be free; a purchase cannot (the game accepts it only during a key press), so Buy says "busy, press
-- again" instead of being lost. After every purchase or failure the list is searched again, so the next press acts
-- on what is listed now: the auction moves fast.
local _, ns = ...
local Modern = {}
ns.Modern = Modern

local scanning, quote, waiting, asked -- waiting: a search held until the auction house is free
local cheapest -- the cheapest listing seen, worth it or not, to show why nothing is bought
local buying = {} -- auctionID → deal, until the auction house answers

local function ready()
  return not C_AuctionHouse.IsThrottledMessageSystemReady or C_AuctionHouse.IsThrottledMessageSystemReady()
end

function Modern.Reset()
  if quote and C_AuctionHouse.CancelCommoditiesPurchase then C_AuctionHouse.CancelCommoditiesPurchase() end
  scanning, quote, waiting, asked, cheapest, ns.deals = nil, nil, nil, nil, nil, {}
  buying = {}
end

local function send()
  local cloth = scanning
  if not cloth then return end
  if not ready() then
    waiting = true
    return ns.SetStatus("Waiting for the auction house…")
  end
  waiting = false
  local when = GetTime()
  asked = when
  C_AuctionHouse.SendSearchQuery(C_AuctionHouse.MakeItemKey(cloth.id), {}, true)
  ns.SetStatus("Looking at " .. cloth.name .. "…")
  C_Timer.After(5, function()
    if asked == when and scanning == cloth then
      asked = nil
      ns.SetStatus("No answer from the auction house. Press Scan again.")
    end
  end)
end

function Modern.Scan(cloth)
  scanning, quote = cloth, nil
  send()
end

local function describe(cloth, limit)
  local deal = ns.deals[1]
  if deal and deal.commodity then
    ns.SetStatus(("%d %s, %s in all. Press Buy for a quote."):format(deal.count, cloth.name, ns.Money(deal.buyout)))
  elseif deal then
    ns.SetStatus(("%d deal(s). Press Buy for each; the list refreshes after every buy."):format(#ns.deals))
  elseif cheapest then
    ns.SetStatus(("Cheapest %s is %s a piece, over your %s. Raise it: /cf resale %s <price>"):format(
      cloth.name, ns.Money(cheapest), ns.Money(limit), cloth.key))
  else
    ns.SetStatus(("No %s listed by others right now."):format(cloth.name))
  end
end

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
  cheapest = rows[1] and rows[1].unitPrice
  local limit = ns.Limit()
  local quantity, total = ns.CommodityQuantity(rows, limit, math.min(ns.Left(), GetMoney()))
  ns.deals = quantity > 0 and { { commodity = true, count = quantity, buyout = total, unit = total / quantity } } or {}
  describe(cloth, limit)
end

function Modern.CollectItems(itemKey)
  local cloth = scanning
  if not cloth or not itemKey or itemKey.itemID ~= cloth.id then return end
  asked = nil
  local limit = ns.Limit()
  local deals = {}
  cheapest = nil
  for i = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
    local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
    if r and r.buyoutAmount and r.buyoutAmount > 0 and r.quantity and r.quantity > 0
        and not r.containsOwnerItem and not r.containsAccountItem and not buying[r.auctionID] then
      local unit = r.buyoutAmount / r.quantity
      if not cheapest or unit < cheapest then cheapest = unit end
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
  describe(cloth, limit)
end

local function affordable(deal)
  if deal.buyout > GetMoney() then return ns.SetStatus("Not enough money for the next deal.") end
  if deal.buyout > ns.Left() then
    return ns.SetStatus("The next deal is over what is left of the budget (/cf budget).")
  end
  return true
end

function Modern.BuyNext(cloth)
  if scanning ~= cloth then
    Modern.Scan(cloth)
    return
  end
  if not ready() then return ns.SetStatus("The auction house is busy. Press Buy again.") end
  if quote and quote.ready then
    C_AuctionHouse.ConfirmCommoditiesPurchase(quote.itemId, quote.quantity)
    ns.spent = ns.spent + quote.total
    ns.Print(("bought %d %s for %s."):format(quote.quantity, cloth.name, ns.Money(quote.total)))
    quote, ns.deals = nil, {}
    C_Timer.After(0.5, send)
    return ns.SetStatus("Bought. Looking again…")
  end
  local deal = table.remove(ns.deals, 1)
  if not deal then
    if not asked and not waiting then send() end
    return
  end
  if not affordable(deal) then
    table.insert(ns.deals, 1, deal)
    return
  end
  if deal.commodity then
    quote = { itemId = cloth.id, quantity = deal.count }
    C_AuctionHouse.StartCommoditiesPurchase(cloth.id, deal.count)
    return ns.SetStatus("Asking for a price…")
  end
  buying[deal.auctionID] = deal
  ns.spent = ns.spent + deal.buyout -- given back if the purchase fails
  C_AuctionHouse.PlaceBid(deal.auctionID, deal.buyout)
  -- If this client never says the purchase completed, the list is refreshed anyway.
  C_Timer.After(1.5, function() if buying[deal.auctionID] and not asked then send() end end)
  ns.SetStatus(("Buying %d for %s (%s each)…"):format(deal.count, ns.Money(deal.buyout), ns.Money(deal.unit)))
end

local function failed(why)
  for id, deal in pairs(buying) do
    ns.spent = ns.spent - deal.buyout
    buying[id] = nil
  end
  quote = nil
  ns.Print("|cffff6060not bought:|r " .. why)
  C_Timer.After(0.3, send)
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
      "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_SHOW_ERROR",
      "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
      "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" }) do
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
    failed("the auction house refused it (someone was faster).")
  elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
    failed("the auction house said no (error " .. tostring(a) .. "); someone was probably faster.")
  elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
    failed("the auction house was busy and dropped it. Press again.")
  elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    local deal = buying[a]
    buying[a] = nil
    if deal and scanning then
      ns.Print(("bought %d %s for %s (%s each)."):format(
        deal.count, scanning.name, ns.Money(deal.buyout), ns.Money(deal.unit)))
    end
    if not next(buying) then C_Timer.After(0.3, send) end
  elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
    if waiting then send() end
  end
end)
