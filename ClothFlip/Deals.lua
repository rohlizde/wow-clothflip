-- Pure rules: which listings are under the target, how much to buy, reading a price. No game calls.
local _, ns = ...
ns = ns or {}
ClothFlipDeals = ns

-- Separate auctions (a stack each): those at or under the target per piece, cheapest per piece first.
-- rows: { { auctionID, quantity, buyout, mine } }
function ns.ItemDeals(rows, target)
  local deals, cheapest = {}, nil
  for _, r in ipairs(rows) do
    if r.buyout and r.buyout > 0 and r.quantity and r.quantity > 0 and not r.mine then
      local unit = r.buyout / r.quantity
      if not cheapest or unit < cheapest then cheapest = unit end
      if unit <= target then
        table.insert(deals, { auctionID = r.auctionID, count = r.quantity, buyout = r.buyout, unit = unit })
      end
    end
  end
  table.sort(deals, function(a, b)
    if a.unit ~= b.unit then return a.unit < b.unit end
    return a.count > b.count
  end)
  return deals, cheapest
end

-- A commodity (one pooled quantity): every piece at or under the target, within what may be spent.
-- rows: { { quantity, unitPrice } } in any order. Returns quantity, total, cheapest unit price.
function ns.CommodityQuantity(rows, target, money)
  table.sort(rows, function(a, b) return a.unitPrice < b.unitPrice end)
  local quantity, total = 0, 0
  for _, row in ipairs(rows) do
    if row.unitPrice > target then break end
    local affordable = math.floor((money - total) / row.unitPrice)
    local take = math.min(row.quantity, affordable)
    if take <= 0 then break end
    quantity, total = quantity + take, total + take * row.unitPrice
    if take < row.quantity then break end
  end
  return quantity, total, rows[1] and rows[1].unitPrice
end

-- "3g50s20c", "3.89s", "3s 89c", "389" → copper. Returns nil when it cannot read it.
function ns.ParseMoney(text)
  if not text then return nil end
  text = text:lower():gsub("%s", "")
  if text:match("^%d+$") then return tonumber(text) end
  if text:match("[gs]%d+$") then text = text .. (text:match("g%d+$") and "s" or "c") end -- "1s99", "1g20"
  local total, matched = 0, false
  local rest = text:gsub("([%d%.]+)([gsc])", function(amount, unit)
    local value = tonumber(amount)
    if value then
      total = total + value * ({ g = 10000, s = 100, c = 1 })[unit]
      matched = true
    end
    return ""
  end)
  if not matched or rest ~= "" then return nil end
  return math.floor(total + 0.5)
end

-- The item id in an item link, "item:4306", or a plain number.
function ns.ItemIdFrom(text)
  if not text then return nil end
  local id = text:match("item:(%d+)") or text:match("^%s*(%d+)%s*$")
  return id and tonumber(id)
end

-- The auction house keeps this share of every sale.
ns.AH_CUT = 0.05

-- The most to pay per piece so that reselling at `sell` (after the auction house's cut) leaves at least
-- `profit` percent of what was paid. nil without a sell price.
function ns.SuggestedBuy(sell, profit)
  if not sell or sell <= 0 then return nil end
  local most = math.floor(sell * (1 - ns.AH_CUT) / (1 + (profit or 0) / 100))
  return most > 0 and most or nil
end

-- What one piece bought at `buy` and sold at `sell` earns after the cut, in copper.
function ns.ProfitPerPiece(buy, sell)
  if not buy or not sell then return nil end
  return math.floor(sell * (1 - ns.AH_CUT) - buy)
end

-- Which bag stacks to sell: every listed item, keeping `keep` pieces of it (whole stacks only: the biggest go first,
-- so what stays is as close to `keep` as the stacks allow).
-- stacks: { { bag, slot, item, count, noValue } }; rules: item id → { keep = n }.
-- Items the vendor will not buy (noValue) are never in the plan.
function ns.SellPlan(stacks, rules)
  local byItem = {}
  for _, s in ipairs(stacks) do
    if rules[s.item] and not s.noValue and s.count and s.count > 0 then
      byItem[s.item] = byItem[s.item] or {}
      table.insert(byItem[s.item], s)
    end
  end
  local plan = {}
  for item, list in pairs(byItem) do
    local total = 0
    for _, s in ipairs(list) do total = total + s.count end
    local keep = rules[item].keep or 0
    table.sort(list, function(a, b)
      if a.count ~= b.count then return a.count > b.count end
      if a.bag ~= b.bag then return a.bag < b.bag end
      return a.slot < b.slot
    end)
    for _, s in ipairs(list) do
      if total - s.count >= keep then
        table.insert(plan, s)
        total = total - s.count
      end
    end
  end
  table.sort(plan, function(a, b)
    if a.bag ~= b.bag then return a.bag < b.bag end
    return a.slot < b.slot
  end)
  return plan
end

return ns
