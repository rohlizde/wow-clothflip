-- The classic auction house: QueryAuctionItems lists up to 50 auctions a page, PlaceAuctionBid buys one.
local _, ns = ...
local Legacy = {}
ns.Legacy = Legacy

local scanning -- the cloth the last query asked for

function Legacy.Reset()
  scanning, ns.deals = nil, {}
end

local function sortByUnitPrice()
  if SortAuctionClearSort and SortAuctionSetSort and SortAuctionApplySort then
    SortAuctionClearSort("list")
    SortAuctionSetSort("list", "unitprice", false)
    SortAuctionApplySort("list")
  end
end

function Legacy.Scan(cloth)
  if not CanSendAuctionQuery() then
    return ns.SetStatus("The auction house is still busy; press Scan again in a moment.")
  end
  scanning = cloth
  sortByUnitPrice()
  QueryAuctionItems(cloth.name, nil, nil, 0, false, nil, false, true)
  ns.SetStatus("Scanning for " .. cloth.name .. "…")
end

local function read(index)
  local name, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemId = GetAuctionItemInfo("list", index)
  return { index = index, name = name, count = count, buyout = buyout, owner = owner, itemId = itemId }
end

local function key(offer)
  return table.concat({ offer.itemId or 0, offer.count or 0, offer.buyout or 0, offer.owner or "?" }, ":")
end

function Legacy.Collect()
  local cloth = scanning
  if not cloth then return end
  local offers = {}
  for index = 1, GetNumAuctionItems("list") do
    local offer = read(index)
    if offer.itemId == cloth.id then table.insert(offers, offer) end
  end
  local limit = ns.Limit()
  ns.deals = ns.Deals(offers, limit, UnitName("player"))
  if #ns.deals == 0 then
    ns.SetStatus(("No %s under %s a piece on this page."):format(cloth.name, ns.Money(limit)))
  else
    ns.SetStatus(("%d deal(s) under %s a piece. Press Buy (or your key) for each."):format(#ns.deals, ns.Money(limit)))
  end
end

function Legacy.BuyNext(cloth)
  if scanning ~= cloth then return ns.SetStatus("Press Scan first.") end
  local deal = ns.deals[1]
  if not deal then return ns.SetStatus("Nothing left to buy; press Scan to look again.") end
  -- The list can change under us: buy only if that row is still exactly the auction we judged.
  local now = read(deal.index)
  if key(now) ~= key(deal) then
    Legacy.Collect()
    return ns.SetStatus("The list changed; checked it again. Press Buy once more.")
  end
  if deal.buyout > GetMoney() then return ns.SetStatus("Not enough money for the next deal.") end
  if deal.buyout > ns.Left() then
    return ns.SetStatus("The next deal is over what is left of the budget (/cf budget).")
  end
  PlaceAuctionBid("list", deal.index, deal.buyout)
  ns.spent = ns.spent + deal.buyout
  table.remove(ns.deals, 1)
  ns.Print(("bought %d %s for %s (%s each)."):format(deal.count, cloth.name, ns.Money(deal.buyout), ns.Money(deal.unit)))
  ns.SetStatus(#ns.deals > 0 and ("%d deal(s) left."):format(#ns.deals) or "All deals on this page bought; press Scan.")
end

local events = CreateFrame("Frame")
events:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
events:SetScript("OnEvent", function()
  if ns.Backend() == Legacy then Legacy.Collect() end
end)
