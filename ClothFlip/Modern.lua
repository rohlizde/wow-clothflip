-- Search and buy on the auction house WoW Forever uses (C_AuctionHouse).
--
-- Search watches the item: it searches, then searches again every few seconds, so Buy always acts on a fresh list.
-- Buy takes the cheapest offer at or under the price:
--   * separate auctions (a stack each): one stack per press (the game allows one purchase per key press);
--     the list refreshes right after, so the next press takes the next stack.
--   * a commodity (one pooled quantity): all pieces under the price at once. The game wants a price quote before
--     the purchase; ClothFlip asks for it in the background as soon as something is under your price and keeps it
--     fresh, so one press confirms it, at the price the Buy button shows. If this client refuses to quote without
--     a press, it falls back to two presses (the first asks, the second confirms) and says so.
-- The auction house takes one request at a time and silently drops one sent while it is busy. A search waits for
-- it; a purchase cannot wait (it must happen during your press), so Buy says "busy, press again".
local _, ns = ...
local Modern = {}
ns.Modern = Modern

-- Both are settings (/cf refresh, /cf hold, or the panel), saved per account.
-- REFRESH: seconds between searches while watching.
-- QUOTE_FRESH: seconds a ready price is kept before the list is searched again. Each re-check briefly replaces the
-- price on the Buy button, and a press in that moment buys nothing, so a short hold makes buying harder.
local function REFRESH() return (ClothFlipDB.refreshMs or 2000) / 1000 end
local function QUOTE_FRESH() return (ClothFlipDB.holdMs or 4000) / 1000 end
local QUOTE_WAIT = 3 -- seconds to wait for a quote before giving it up
local prequote, quoteMisses = true, 0

local watching, waiting, asked, scheduled, quote
local rows = nil -- the last answer: { kind = "item" | "commodity", ... }
local buying = {} -- auctionID → deal, until the auction house answers
ns.view = {}      -- what the panel shows: cheapest, deals, pieces

-- Every request to the auction house goes through here, so /cf record keeps it.
local function ah(name, ...)
  ns.Record("call", name, ...)
  return C_AuctionHouse[name](...)
end

local function ready()
  return not C_AuctionHouse.IsThrottledMessageSystemReady or C_AuctionHouse.IsThrottledMessageSystemReady()
end

local function chime()
  pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959)
end

local function dropQuote()
  if quote and C_AuctionHouse.CancelCommoditiesPurchase then ah("CancelCommoditiesPurchase") end
  quote, ns.buyLabel = nil, nil
end

-- Purchases sent whose answer has not come: given up on after a while, or the auction house was closed first.
-- Counted after all if the game's answer still comes.
local late = {}
local LATE = 30 -- seconds an answer may take

local function expectLate(item, quantity, total, auctionID)
  table.insert(late, { item = item, quantity = quantity, total = total, auctionID = auctionID, at = GetTime() })
end

-- The purchase a late answer is about: the auction it names, else the oldest of that item (or of any).
local function takeLate(auctionID, item)
  for i = #late, 1, -1 do
    if GetTime() - late[i].at >= LATE then table.remove(late, i) end
  end
  for i, l in ipairs(late) do
    if auctionID and l.auctionID == auctionID then return table.remove(late, i) end
  end
  for i, l in ipairs(late) do
    if (not auctionID or not l.auctionID) and (not item or l.item == item) then return table.remove(late, i) end
  end
end

function Modern.Reset()
  if quote and quote.confirming then
    expectLate(quote.itemId, quote.quantity, quote.total)
    quote, ns.buyLabel = nil, nil -- already confirmed: nothing to cancel
  end
  for id, deal in pairs(buying) do
    ns.spent = ns.spent - deal.buyout
    expectLate(deal.item, deal.count, deal.buyout, id)
  end
  dropQuote()
  watching, waiting, asked, rows = false, false, nil, nil
  buying, ns.view = {}, {}
end

local send, confirm

local function later()
  if watching and not scheduled then
    scheduled = true
    C_Timer.After(REFRESH(), function()
      scheduled = false
      send()
    end)
  end
end

local busyTries, silent, sent = 0, false, 0

function send()
  if not watching or not ClothFlipDB.item then return ns.Trace("send: not watching or no item") end
  if next(buying) or (quote and quote.confirming) then
    ns.Trace("send: a purchase is in flight; later")
    return later()
  end
  if quote then
    local age = GetTime() - quote.at
    if (quote.ready and age < QUOTE_FRESH()) or (not quote.ready and age < QUOTE_WAIT) then return later() end
    -- A ready quote stays usable while the list is searched again; the answer asks a fresh one.
  end
  if quote and not quote.ready then
    if quote.background then
      quoteMisses = quoteMisses + 1
      ns.Trace("send: no price quote came back (" .. quoteMisses .. ")")
      if quoteMisses >= 2 and prequote then
        prequote = false
        ns.Print("this client does not quote a price without a key press, so Buy takes two presses here: "
          .. "the first asks the price, the second buys.")
      end
    end
    dropQuote() -- stale: look at the list again
  end
  if not ready() and busyTries < 3 then
    -- Not every client says when it is free again, so look again shortly, and after a few tries send anyway.
    busyTries = busyTries + 1
    waiting = true
    ns.Trace("send: auction house busy (try " .. busyTries .. ")")
    if busyTries == 2 then ns.SetStatus("Waiting for the auction house…") end
    return later()
  end
  busyTries, waiting = 0, false
  sent = sent + 1
  local mine = sent
  asked = mine
  ns.Trace("send: searching item " .. ClothFlipDB.item)
  ah("SendSearchQuery", C_AuctionHouse.MakeItemKey(ClothFlipDB.item), {}, true)
  C_Timer.After(5, function()
    if asked == mine and watching then -- no answer; say so once, and try again
      asked = nil
      if not silent then
        silent = true
        ns.Print("|cffff6060the auction house did not answer the search for " .. ns.ItemName() .. ".|r "
          .. "Still trying. Type /cf debug and press Search again, then send me the chat.")
        ns.SetStatus("No answer from the auction house; still trying.")
      end
      later()
    end
  end)
end

-- Work out the deals from the last answer against the current price, and show them.
function Modern.Recheck()
  local target = ClothFlipDB.target
  if not rows or not target then return ns.Refresh and ns.Refresh() end
  local had = ns.view.deals and #ns.view.deals > 0
  local view = {}
  if rows.kind == "commodity" then
    local money = math.min(ns.Left(), GetMoney())
    local quantity, total, cheapest = ns.CommodityQuantity(rows.list, target, money)
    view.cheapest = cheapest
    view.deals = quantity > 0
      and { { commodity = true, count = quantity, buyout = total, unit = total / quantity } } or {}
    view.pieces = quantity
  else
    local deals, cheapest = ns.ItemDeals(rows.list, target)
    view.deals, view.cheapest, view.pieces = deals, cheapest, 0
    for _, d in ipairs(deals) do view.pieces = view.pieces + d.count end
  end
  ns.view = view
  if #view.deals > 0 then
    if not had then chime() end
    local deal = view.deals[1]
    local stale = quote and quote.ready and quote.background and GetTime() - quote.at >= QUOTE_FRESH()
    if deal.commodity and prequote and watching and (not quote or stale) and not next(buying) then
      -- Ask the price now, so one press buys.
      quote = { itemId = ClothFlipDB.item, quantity = deal.count, background = true, at = GetTime() }
      ns.Trace("quote: asking the price of " .. deal.count)
      ah("StartCommoditiesPurchase", ClothFlipDB.item, deal.count)
      return ns.SetStatus(("Under your price: %d. Getting the price…"):format(deal.count))
    end
    ns.SetStatus("Under your price now. Press Buy.")
  elseif quote and quote.background then
    dropQuote() -- nothing under the price any more
    return Modern.Recheck()
  elseif view.cheapest then
    ns.SetStatus(watching and "Nothing under your price yet. Watching…" or "Nothing under your price.")
  else
    ns.SetStatus(watching and "None listed by others. Watching…" or "None listed by others.")
  end
end

local function answered(kind, list)
  asked = nil
  rows = { kind = kind, list = list }
  Modern.Recheck()
  ns.RememberMarket(ClothFlipDB.item, ns.view.cheapest) -- what the reagent list shows as Market
  later()
  if waiting then send() end
end

function Modern.Toggle()
  if not ns.Ready() then return end
  if watching then
    watching = false
    ns.Print("stopped watching.")
    return ns.SetStatus("Stopped. Press Search to watch again.")
  end
  watching, silent, busyTries = true, false, 0
  ns.Print(("watching %s at or under %s a piece."):format(ns.ItemName(), ns.Money(ClothFlipDB.target)))
  ns.SetStatus("Searching for " .. ns.ItemName() .. "…")
  send()
end

function Modern.Watching()
  return watching
end

-- What one press of Buy would buy right now, or nil: (pieces, total copper, note).
function Modern.Buyable()
  if quote then
    if quote.ready and not quote.confirming then return quote.quantity, quote.total end
    return nil
  end
  local deal = ns.view.deals and ns.view.deals[1]
  if not deal or next(buying) then return nil end
  if deal.commodity then
    if prequote then return nil end -- its price is being asked; the button lights up when it arrives
    return deal.count, deal.buyout, "press twice"
  end
  return deal.count, deal.buyout
end

local function affordable(deal)
  if deal.buyout > GetMoney() then return ns.SetStatus("Not enough money for the cheapest stack.") end
  if deal.buyout > ns.Left() then
    return ns.SetStatus("That is over what is left of your budget (/cf budget).")
  end
  return true
end

-- Counted and reported only when the game says it went through (or, on a client that never says, after a pause).
local function bought()
  if not (quote and quote.confirming) then return end
  ns.spent = ns.spent + quote.total
  ns.Print(("bought %d %s for %s (%s each)."):format(
    quote.quantity, ns.ItemName(), ns.Money(quote.total), ns.Money(quote.unit)))
  ns.RecordPurchase(quote.itemId, quote.quantity, quote.total)
  quote, rows, ns.view, ns.buyLabel = nil, nil, {}, nil
  ns.SetStatus("Bought. Looking again…")
  send() -- at once: the game confirmed it, nothing is in flight any more
end

local confirms = 0
local ANSWER_WAIT = 4 -- seconds to wait for "You won an auction" before saying nothing came

function confirm()
  confirms = confirms + 1
  local mine = confirms
  quote.confirming = true
  ns.buyLabel = "Buying…"
  ns.SetStatus(("Buying %d for %s…"):format(quote.quantity, ns.Money(quote.total)))
  ah("ConfirmCommoditiesPurchase", quote.itemId, quote.quantity)
  -- A purchase counts only when the game says it went through (a purchase event, or "You won an auction").
  C_Timer.After(ANSWER_WAIT, function()
    if confirms ~= mine or not (quote and quote.confirming) then return end
    if quote.retry then return quote.retry() end -- the re-buy at the new price was not taken: ask for a press
    expectLate(quote.itemId, quote.quantity, quote.total)
    dropQuote()
    ns.Print("|cffff6060not bought:|r the game did not confirm it. Looking again.")
    send()
  end)
end

-- The price changed while buying and is still at or under the target: buy at it. The game may accept that only
-- from a key press; then the button shows the new price and the next press buys.
local reconfirmBlocked = false

local function stillUnder(unitPrice, totalPrice)
  quote.total, quote.unit = totalPrice, unitPrice
  ns.Print(("the price moved to %s a piece during the buy; still under your %s, buying at it."):format(
    ns.Money(unitPrice), ns.Money(ClothFlipDB.target)))
  local function askPress()
    quote.confirming, quote.retry, quote.ready, quote.at = false, nil, true, GetTime()
    ns.buyLabel = ("Buy %d · %s"):format(quote.quantity, ns.Money(totalPrice))
    chime()
    ns.SetStatus(("Price moved to %s each, still under yours. Press Buy."):format(ns.Money(unitPrice)))
  end
  if reconfirmBlocked then return askPress() end
  quote.retry = askPress
  if not pcall(confirm) then
    reconfirmBlocked = true
    askPress()
  end
end

function Modern.Buy()
  if not ns.Ready() then return end
  if not watching then
    Modern.Toggle()
    return
  end
  if not ready() then return ns.SetStatus("The auction house is busy. Press Buy again.") end
  if quote and quote.confirming then return ns.SetStatus("Still buying; waiting for the game's answer.") end
  if quote and quote.ready then
    if not affordable({ buyout = quote.total }) then return end
    return confirm()
  end
  if quote then return ns.SetStatus("Getting the price; press Buy again in a moment.") end
  local deal = ns.view.deals and ns.view.deals[1]
  if not deal then return ns.SetStatus("Nothing under your price right now. Watching…") end
  if not affordable(deal) then return end
  if deal.commodity then
    quote = { itemId = ClothFlipDB.item, quantity = deal.count, at = GetTime() }
    ah("StartCommoditiesPurchase", ClothFlipDB.item, deal.count)
    return ns.SetStatus(("Asking the price of %d…"):format(deal.count))
  end
  table.remove(ns.view.deals, 1)
  deal.item = ClothFlipDB.item
  buying[deal.auctionID] = deal
  ns.spent = ns.spent + deal.buyout -- given back if the purchase fails
  ah("PlaceBid", deal.auctionID, deal.buyout)
  ns.SetStatus(("Buying %d for %s (%s each)…"):format(deal.count, ns.Money(deal.buyout), ns.Money(deal.unit)))
  -- Counted when the game says "You won an auction"; with no word, it is given back.
  C_Timer.After(ANSWER_WAIT, function()
    if buying[deal.auctionID] then
      buying[deal.auctionID] = nil
      ns.spent = ns.spent - deal.buyout
      expectLate(deal.item, deal.count, deal.buyout, deal.auctionID)
      ns.Print("|cffff6060not bought:|r the game did not confirm it. Looking again.")
      send()
    end
  end)
end

local function failed(why)
  local pressed = next(buying) ~= nil or (quote and quote.confirming)
  for id, deal in pairs(buying) do
    ns.spent = ns.spent - deal.buyout
    buying[id] = nil
  end
  quote, ns.buyLabel = nil, nil
  if pressed then
    ns.Print("|cffff6060not bought:|r " .. why)
    ns.SetStatus("Not bought; looking again…")
  else
    ns.Trace("background price check failed: " .. why)
  end
  send() -- at once: what is left may still be under the price
end

-- "You won an auction for Silk Cloth (x12)": the one sure sign a purchase went through.
local function wonMessage(msg)
  if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return false end
  local function isAbout(item)
    local name = ns.ItemName(item)
    local won = (ERR_AUCTION_WON_S or "You won an auction for %s"):format(name or "")
    return name ~= nil and msg:sub(1, #won) == won
  end
  if isAbout(ClothFlipDB.item) then return true, ClothFlipDB.item end
  for _, l in ipairs(late) do
    if isAbout(l.item) then return true, l.item end
  end
  return false
end

-- The game says a purchase went through. Clients differ in which signal they send (an event, or only the chat
-- line), and some send two for one purchase: the first counts, the others within a moment are the same purchase.
local lastWon = -10

local function stackBought(deal)
  lastWon = GetTime()
  ns.Print(("bought %d %s for %s (%s each)."):format(
    deal.count, ns.ItemName(deal.item), ns.Money(deal.buyout), ns.Money(deal.unit)))
  ns.RecordPurchase(deal.item, deal.count, deal.buyout)
  if not next(buying) then send() end
end

-- An answer that came after its purchase was given up on. item: nil when the game does not name it.
local function lateBought(auctionID, item)
  local was = takeLate(auctionID, item)
  if not was then return false end
  lastWon = GetTime()
  ns.spent = ns.spent + was.total
  ns.Print(("bought %d %s for %s after all (the game's answer came late)."):format(
    was.quantity, ns.ItemName(was.item), ns.Money(was.total)))
  ns.RecordPurchase(was.item, was.quantity, was.total)
  return true
end

local function won(auctionID)
  if auctionID and buying[auctionID] then
    local deal = buying[auctionID]
    buying[auctionID] = nil
    return stackBought(deal)
  end
  if quote and quote.confirming then
    lastWon = GetTime()
    return bought()
  end
  if GetTime() - lastWon < 2 then return end -- a second signal for the purchase just counted
  if lateBought(auctionID) then return end
  local id, deal = next(buying)
  if deal then
    buying[id] = nil
    stackBought(deal)
  end
end

local function priced(unitPrice, totalPrice)
  if not quote then return end
  if unitPrice > ClothFlipDB.target or totalPrice > ns.Left() or totalPrice > GetMoney() then
    local during = quote.confirming
    dropQuote()
    if during then
      ns.Print(("|cffff6060not bought:|r the price moved to %s a piece during the buy, over your %s."):format(
        ns.Money(unitPrice), ns.Money(ClothFlipDB.target)))
    end
    ns.SetStatus(("The price moved to %s a piece; not buying."):format(ns.Money(unitPrice)))
    return later()
  end
  if quote.confirming then return stillUnder(unitPrice, totalPrice) end
  quoteMisses = 0
  local first = not quote.ready
  quote.total, quote.unit, quote.ready, quote.at = totalPrice, unitPrice, true, GetTime()
  ns.buyLabel = ("Buy %d · %s"):format(quote.quantity, ns.Money(totalPrice))
  if first and not quote.background then chime() end
  ns.SetStatus(("%d for %s (%s each). Press Buy%s."):format(quote.quantity, ns.Money(totalPrice),
    ns.Money(unitPrice), quote.background and "" or " again to confirm"))
end

local function itemRows(itemKey)
  local list = {}
  for i = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
    local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
    if r and not buying[r.auctionID] then
      table.insert(list, { auctionID = r.auctionID, quantity = r.quantity, buyout = r.buyoutAmount,
                           mine = r.containsOwnerItem or r.containsAccountItem })
    end
  end
  return list
end

local function commodityRows(itemId)
  local list = {}
  for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemId) do
    local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemId, i)
    if r and not r.containsOwnerItem then table.insert(list, { quantity = r.quantity, unitPrice = r.unitPrice }) end
  end
  return list
end

local events = CreateFrame("Frame")
if C_AuctionHouse and C_AuctionHouse.SendSearchQuery then
  for _, event in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED",
      "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED", "COMMODITY_PURCHASE_SUCCEEDED",
      "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
      "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "CHAT_MSG_SYSTEM",
      "COMMODITY_PURCHASED" }) do
    pcall(events.RegisterEvent, events, event) -- an event this client lacks is skipped, not an error
  end
end
events:SetScript("OnEvent", function(_, event, a, b)
  local item = ClothFlipDB and ClothFlipDB.item
  if event ~= "CHAT_MSG_SYSTEM" then -- chat text may be hidden from addons; never print it
    ns.Trace(("event %s %s %s"):format(event, type(a) == "table" and ("itemID=" .. tostring(a.itemID)) or tostring(a),
      tostring(b)))
  end
  if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    ns.shown = a -- what the auction house shows now, for "Use shown"
    if a == item then answered("commodity", commodityRows(a)) end
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    ns.shown = a and a.itemID
    if a and a.itemID == item then answered("item", itemRows(a)) end
  elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
    if a == "ClothFlip" and quote and quote.confirming and quote.retry then
      reconfirmBlocked = true -- the game wants a key press to buy at the new price
      quote.retry()
    elseif a == "ClothFlip" and quote and quote.background then
      prequote, quote, ns.buyLabel = false, nil, nil
      ns.Print("the game refused to quote a price without a key press, so Buy takes two presses: "
        .. "the first asks the price, the second buys.")
      later()
    end
  elseif event == "COMMODITY_PRICE_UPDATED" then
    priced(a, b)
  elseif event == "COMMODITY_PRICE_UNAVAILABLE" or event == "COMMODITY_PURCHASE_FAILED" then
    failed("the auction house refused it (someone was faster).")
  elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
    won()
  elseif event == "COMMODITY_PURCHASED" then
    if a == nil or a == item then won() else lateBought(nil, a) end -- another item: only one picked just before
  elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
    won(a)
  elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
    failed("the auction house said no (error " .. tostring(a) .. "); someone was probably faster.")
  elseif event == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then
    if next(buying) or quote then
      failed("the auction house was busy and dropped it. Press again.")
    else
      asked = nil
      later()
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    local ours, about = wonMessage(a)
    if ours and about == item then won() elseif ours then lateBought(nil, about) end
  elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
    if waiting then send() end
  end
end)
