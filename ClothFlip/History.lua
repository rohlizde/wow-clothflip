-- What was bought with ClothFlip, crafted from it and sold: the history, and the numbers made from it.
-- The rules are in docs/statistics/README.md. In short: the oldest pieces are used first, at the price paid for
-- them; profit is counted when pieces are sold; what was not bought with ClothFlip is left out.
--
-- Saved: only the events, in ClothFlipDB.history[realm], in the order they happened:
--   { k = "buy",  t, w, i, n, v }            v: copper paid
--   { k = "make", t, w, i, n, s, use, part } s: seconds; use: { [material] = pieces }; part: a cost is unknown
--   { k = "sell", t, w, i, n, v }            v: copper earned
--   { k = "back", t, w, i, n, v }            bought back from the vendor: undoes the latest sale of the item
--   { k = "drop", t, w, i, n }               taken out of the statistics by the player
-- (t: when, w: which character, i: item, n: pieces.) Costs and what is in stock are worked out from them again at
-- every login, by the same code that runs as they are recorded.
local _, ns = ...

local ledgers = {} -- realm → { list, stock = { [item] = lots }, sums = { [event] = what it cost and earned } }

local function round(x) return math.floor(x + 0.5) end

-- A lot: pieces that came together. What is left of it always costs its share of the whole, rounded, so taking it in
-- ten steps or in one costs the same and no copper is lost. from: { [bought material] = copper }.
local function addLot(ledger, item, n, from, part, first)
  local lots = ledger.stock[item] or {}
  ledger.stock[item] = lots
  local lot = { whole = n, n = n, from = from, part = part }
  table.insert(lots, first and 1 or #lots + 1, lot)
  return lot
end

local function inStock(ledger, item)
  local n = 0
  for _, lot in ipairs(ledger.stock[item] or {}) do n = n + lot.n end
  return n
end

-- Takes n pieces, oldest first, adding their cost per material to `from`. Returns whether a cost was not complete.
local function take(ledger, item, n, from)
  local lots, part = ledger.stock[item] or {}, false
  while n > 0 and lots[1] do
    local lot = lots[1]
    local q = math.min(n, lot.n)
    for material, cost in pairs(lot.from) do
      from[material] = (from[material] or 0) + round(cost * lot.n / lot.whole)
        - round(cost * (lot.n - q) / lot.whole)
    end
    part = part or lot.part
    lot.n, n = lot.n - q, n - q
    if lot.n == 0 then table.remove(lots, 1) end
  end
  return part
end

local function total(from)
  local sum = 0
  for _, copper in pairs(from) do sum = sum + copper end
  return sum
end

-- Splits an amount over the materials in proportion to their cost. whole: in full copper, nothing lost.
function ns.SplitByCost(amount, from, whole)
  local names, cost, shares = {}, total(from), {}
  for material in pairs(from) do table.insert(names, material) end
  table.sort(names)
  local left, leftCost = amount, cost
  for i, material in ipairs(names) do
    local share
    if i == #names then share = left
    elseif cost == 0 then share = amount / #names
    else share = left * from[material] / leftCost end
    if whole then share = round(share) end
    shares[material] = share
    left, leftCost = left - share, leftCost - from[material]
  end
  return shares
end

-- ── One event, applied to the stock ──────────────────────────────────────────────────────────────────────────

local apply = {}

function apply.buy(ledger, e)
  addLot(ledger, e.i, e.n, { [e.i] = e.v })
  return {}
end

-- more: what a batch still going adds to its event, as { n, use }; without it, the whole event.
function apply.make(ledger, e, more)
  local sum = ledger.sums[e] or { from = {} }
  local before = sum.lot
  for material, n in pairs((more or e).use) do take(ledger, material, n, sum.from) end
  if before then
    before.n, before.whole = before.n + more.n, before.whole + more.n -- nothing was taken from it yet
  else
    sum.lot = addLot(ledger, e.i, e.n, sum.from, e.part)
  end
  return sum
end

function apply.sell(ledger, e, more)
  local sum = ledger.sums[e] or { from = {}, part = false, back = 0 }
  sum.part = take(ledger, e.i, (more or e).n, sum.from) or sum.part
  sum.value = ns.SplitByCost(e.v, sum.from, true)
  return sum
end

-- The latest pieces sold come back, at the cost they were sold with, and are the first to go again.
function apply.back(ledger, e)
  local sum, left = { from = {}, value = {} }, e.n
  for i = #ledger.list, 1, -1 do
    local sale = ledger.list[i]
    local was = sale.k == "sell" and sale.i == e.i and ledger.sums[sale]
    if was and left > 0 and was.back < sale.n then
      local q = math.min(left, sale.n - was.back)
      local open, from = sale.n - was.back, {}
      local function share(copper) return round(copper * open / sale.n) - round(copper * (open - q) / sale.n) end
      for material, copper in pairs(was.from) do
        from[material] = share(copper)
        sum.from[material] = (sum.from[material] or 0) - from[material]
        sum.value[material] = (sum.value[material] or 0) - share(was.value[material])
      end
      was.back, left = was.back + q, left - q
      addLot(ledger, e.i, q, from, was.part, true)
    end
  end
  return sum
end

function apply.drop(ledger, e)
  take(ledger, e.i, e.n, {})
  return {}
end

-- ── The history of this realm ────────────────────────────────────────────────────────────────────────────────

local function ledgerNow()
  local realm = GetRealmName and GetRealmName() or "?"
  local ledger = ledgers[realm]
  if ledger then return ledger end
  ClothFlipDB.history = ClothFlipDB.history or {}
  ClothFlipDB.history[realm] = ClothFlipDB.history[realm] or {}
  ledger = { list = {}, stock = {}, sums = {}, saved = ClothFlipDB.history[realm] }
  ledgers[realm] = ledger
  -- list grows as the events are applied, so a purchase back finds only the sales before it.
  for _, e in ipairs(ledger.saved) do
    ledger.sums[e] = apply[e.k](ledger, e)
    table.insert(ledger.list, e)
  end
  return ledger
end

local listener

function ns.OnHistoryChanged(fn) listener = fn end

local function changed()
  if listener then listener() end
end

local function record(ledger, e)
  e.t, e.w = time(), UnitName and UnitName("player") or nil
  ledger.sums[e] = apply[e.k](ledger, e)
  table.insert(ledger.list, e)
  table.insert(ledger.saved, e)
  changed()
  return e
end

function ns.RecordPurchase(item, pieces, copper)
  if not item or pieces <= 0 then return end
  record(ledgerNow(), { k = "buy", i = item, n = pieces, v = copper })
end

-- One finished craft. recipe: { item, makes, reagents = { [item] = pieces } }. entry: the event of the batch so far.
-- Returns the event it was added to, or nil when no bought material went into it.
function ns.RecordCraft(recipe, seconds, entry)
  local ledger, use, part = ledgerNow(), {}, nil
  for item, n in pairs(recipe.reagents) do
    if inStock(ledger, item) >= n then use[item] = n else part = true end
  end
  if not next(use) then return nil end
  -- A batch is one event as long as nothing else happened since, and it is made of the same things.
  local same = entry and ledger.list[#ledger.list] == entry and entry.i == recipe.item and entry.part == part
  for item in pairs(use) do same = same and entry.use[item] ~= nil end
  if same then
    for item in pairs(entry.use) do same = same and use[item] ~= nil end
  end
  if not same then
    return record(ledger, { k = "make", i = recipe.item, n = recipe.makes, s = seconds, use = use, part = part })
  end
  entry.n, entry.s = entry.n + recipe.makes, entry.s + seconds
  for item, n in pairs(use) do entry.use[item] = entry.use[item] + n end
  apply.make(ledger, entry, { n = recipe.makes, use = use })
  changed()
  return entry
end

-- A sold stack: only the pieces that came from ClothFlip count, with their share of the money.
local TOGETHER = 60 -- seconds: stacks of one item sold one after the other are one event

function ns.RecordSale(item, pieces, copper)
  local ledger = ledgerNow()
  local n = math.min(pieces, inStock(ledger, item))
  if n <= 0 then return end
  copper = round(copper * n / pieces)
  local last = ledger.list[#ledger.list]
  if last and last.k == "sell" and last.i == item and time() - last.t <= TOGETHER then
    last.n, last.v = last.n + n, last.v + copper
    apply.sell(ledger, last, { n = n })
    return changed()
  end
  record(ledger, { k = "sell", i = item, n = n, v = copper })
end

function ns.RecordBuyback(item, pieces, copper)
  local ledger, sold = ledgerNow(), 0
  for _, e in ipairs(ledger.list) do
    if e.k == "sell" and e.i == item then sold = sold + e.n - ledger.sums[e].back end
  end
  local n = math.min(pieces, sold)
  if n > 0 then record(ledger, { k = "back", i = item, n = n, v = round(copper * n / pieces) }) end
end

-- Takes what is left of an item out of the statistics (used, given away, destroyed). The profit stays.
function ns.DropStock(item)
  local ledger = ledgerNow()
  local n = inStock(ledger, item)
  if n > 0 then record(ledger, { k = "drop", i = item, n = n }) end
end

function ns.ClearHistory()
  local realm = GetRealmName and GetRealmName() or "?"
  if ClothFlipDB.history then ClothFlipDB.history[realm] = nil end
  ledgers[realm] = nil
  changed()
end

-- ── The numbers ──────────────────────────────────────────────────────────────────────────────────────────────

function ns.PiecesInStock(item) return inStock(ledgerNow(), item) end

-- What the pieces not sold yet cost, from one material or (nil) all.
function ns.StockCost(material)
  local sum = 0
  for _, lots in pairs(ledgerNow().stock) do
    for _, lot in ipairs(lots) do
      for from, cost in pairs(lot.from) do
        if not material or from == material then sum = sum + round(cost * lot.n / lot.whole) end
      end
    end
  end
  return sum
end

-- Every material bought, the latest purchase first.
function ns.MaterialsBought()
  local found, seen, list = {}, {}, ledgerNow().list
  for i = #list, 1, -1 do
    local e = list[i]
    if e.k == "buy" and not seen[e.i] then
      seen[e.i] = true
      table.insert(found, e.i)
    end
  end
  return found
end

function ns.HistoryStart()
  local first = ledgerNow().list[1]
  return first and first.t
end

-- The events from `from` up to (not at) `to`, newest first: { event, profit, value } for one material or all.
function ns.HistoryBetween(from, to, material)
  local ledger, found = ledgerNow(), {}
  for i = #ledger.list, 1, -1 do
    local e = ledger.list[i]
    local sum = ledger.sums[e]
    local mine = not material or e.i == material or (sum.from and sum.from[material] ~= nil)
    if e.t >= from and e.t < to and mine then
      table.insert(found, { event = e, profit = sum.value and total(sum.value) - total(sum.from) or nil })
    end
  end
  return found
end

-- The totals of a period, and one group per material with the products made of it.
function ns.Statistics(from, to, material)
  local ledger = ledgerNow()
  local all = { spent = 0, earned = 0, profit = 0, seconds = 0, made = 0, sold = 0, groups = {} }
  local groups = {}
  local function group(id)
    if not groups[id] then
      groups[id] = { item = id, bought = 0, spent = 0, products = {}, byItem = {} }
      table.insert(all.groups, groups[id])
    end
    return groups[id]
  end
  local function product(id, item)
    local g = group(id)
    if not g.byItem[item] then
      g.byItem[item] = { item = item, made = 0, seconds = 0, sold = 0, earned = 0, profit = 0 }
      table.insert(g.products, g.byItem[item])
    end
    return g.byItem[item]
  end
  for _, e in ipairs(ledger.list) do
    if e.t >= from and e.t < to then
      local sum = ledger.sums[e]
      if e.k == "buy" and (not material or e.i == material) then
        local g = group(e.i)
        g.bought, g.spent, all.spent = g.bought + e.n, g.spent + e.v, all.spent + e.v
      elseif e.k == "make" then
        local mine = false
        for id, seconds in pairs(ns.SplitByCost(e.s, sum.from)) do
          if not material or id == material then
            local p = product(id, e.i)
            p.made, p.seconds, mine = p.made + e.n, p.seconds + seconds, true
            p.part = p.part or e.part
            all.seconds = all.seconds + seconds
          end
        end
        if mine then all.made = all.made + e.n end
      elseif e.k == "sell" or e.k == "back" then
        local mine = false
        local n = e.k == "sell" and e.n or -e.n
        for id, copper in pairs(sum.value) do
          if not material or id == material then
            local p = product(id, e.i)
            p.sold, p.earned, p.profit = p.sold + n, p.earned + copper, p.profit + copper - sum.from[id]
            p.part, mine = p.part or sum.part, true
            all.earned, all.profit = all.earned + copper, all.profit + copper - sum.from[id]
          end
        end
        if mine then all.sold = all.sold + n end
      end
    end
  end
  return all
end

-- ── Watching what is sold and bought back at a vendor ────────────────────────────────────────────────────────
-- Every sale from the bags, ClothFlip's or by hand, is the game's UseContainerItem while a vendor's window is open.
-- It counts once the stack has left its slot; a vendor may refuse it.

local open, before, pending = false, {}, {}

local function atVendor() return open and (not MerchantFrame or MerchantFrame:IsShown()) end

local function look()
  before = {}
  for _, s in ipairs(ns.BagStacks()) do before[s.bag .. ":" .. s.slot] = s end
end

local function settle()
  for key, sale in pairs(pending) do
    local now = ns.SlotInfo(sale.bag, sale.slot)
    if not now or now.item ~= sale.item or now.count < sale.count then
      pending[key] = nil
      ns.RecordSale(sale.item, sale.count, sale.count * sale.price)
    elseif GetTime() - sale.at > 3 then
      pending[key] = nil -- still there: not sold
    end
  end
end

local function used(bag, slot)
  if not atVendor() then return end
  local key = bag .. ":" .. slot
  local s = ns.SlotInfo(bag, slot) or before[key]
  local price = s and ns.VendorPrice(s.item)
  before[key] = nil
  if not price or price <= 0 or pending[key] then return end
  pending[key] = { bag = bag, slot = slot, item = s.item, count = s.count, price = price, at = GetTime() }
  for _, wait in ipairs({ 0.3, 1, 3.1 }) do C_Timer.After(wait, settle) end
end

local function piecesInBags(item)
  local n = 0
  for _, s in ipairs(ns.BagStacks()) do if s.item == item then n = n + s.count end end
  return n
end

local function boughtBack(index)
  local item = C_MerchantFrame and C_MerchantFrame.GetBuybackItemID and C_MerchantFrame.GetBuybackItemID(index)
  local _, _, copper, pieces = GetBuybackItemInfo(index)
  if not item or not copper or not pieces then return end
  local had, done = piecesInBags(item), false
  local function check()
    if done or piecesInBags(item) < had + pieces then return end -- not here (yet): the bags were full, for example
    done = true
    ns.RecordBuyback(item, pieces, copper)
  end
  for _, wait in ipairs({ 0.3, 1, 3 }) do C_Timer.After(wait, check) end
end

if C_Container and C_Container.UseContainerItem then
  hooksecurefunc(C_Container, "UseContainerItem", used)
elseif _G.UseContainerItem then
  hooksecurefunc("UseContainerItem", used)
end
if _G.BuybackItem and _G.GetBuybackItemInfo then hooksecurefunc("BuybackItem", boughtBack) end

local events = CreateFrame("Frame")
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "MERCHANT_SHOW" then open = true elseif event == "MERCHANT_CLOSED" then open = false end
  settle()
  if open then look() end
end)
