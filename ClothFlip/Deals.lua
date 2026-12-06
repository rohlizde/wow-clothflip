-- Pure rules: which cloth, what it is worth, which offers are deals. No game calls except through `prices`.
local _, ns = ...
ns = ns or {}
ClothFlipDeals = ns

-- Each cloth with the bandages made from it: { bandage item id, cloth needed }.
ns.CLOTH = {
  { id = 2589,  key = "linen",     name = "Linen Cloth",     bandages = { { 1251, 1 }, { 2581, 2 } } },
  { id = 2592,  key = "wool",      name = "Wool Cloth",      bandages = { { 3530, 1 }, { 3531, 2 } } },
  { id = 4306,  key = "silk",      name = "Silk Cloth",      bandages = { { 6450, 1 }, { 6451, 2 } } },
  { id = 4338,  key = "mageweave", name = "Mageweave Cloth", bandages = { { 8544, 1 }, { 8545, 2 } } },
  { id = 14047, key = "runecloth", name = "Runecloth",       bandages = { { 14529, 1 }, { 14530, 2 } } },
}

function ns.ClothByKey(key)
  key = key and key:lower()
  for _, cloth in ipairs(ns.CLOTH) do
    if cloth.key == key then return cloth end
  end
end

function ns.ClothById(id)
  for _, cloth in ipairs(ns.CLOTH) do
    if cloth.id == id then return cloth end
  end
end

-- What one piece of cloth fetches at a vendor: raw, or as the best-paying bandage it makes.
-- vendorPrice(itemId) returns copper or nil while the item is not cached yet.
-- useBandages: false when the character cannot make them.
function ns.VendorValue(cloth, vendorPrice, useBandages)
  local best, how = vendorPrice(cloth.id), "raw"
  if useBandages then
    for _, made in ipairs(cloth.bandages) do
      local price = vendorPrice(made[1])
      if price and price > 0 then
        local perCloth = price / made[2]
        if not best or perCloth > best then best, how = perCloth, made[1] end
      end
    end
  end
  return best, how
end

-- The most worth paying per piece: the vendor value less the margin, or the owner's resale price, whichever is higher.
function ns.UnitLimit(vendorValue, margin, resalePrice)
  local limit = 0
  if vendorValue then limit = math.floor(vendorValue * (1 - margin)) end
  if resalePrice and resalePrice > limit then limit = resalePrice end
  return limit
end

-- offers: { { index, count, buyout, owner } } as the auction house lists them.
-- Returns the offers worth buying, cheapest per piece first.
function ns.Deals(offers, limit, me)
  local deals = {}
  for _, offer in ipairs(offers) do
    if offer.buyout and offer.buyout > 0 and offer.count and offer.count > 0 and offer.owner ~= me then
      local unit = offer.buyout / offer.count
      if unit <= limit then
        offer.unit = unit
        table.insert(deals, offer)
      end
    end
  end
  table.sort(deals, function(a, b)
    if a.unit ~= b.unit then return a.unit < b.unit end
    return a.count > b.count
  end)
  return deals
end

-- How many commodity pieces to buy from rows sorted by price: every piece at or under the limit, within the budget.
function ns.CommodityQuantity(rows, limit, budget)
  local quantity, total = 0, 0
  for _, row in ipairs(rows) do
    if row.unitPrice > limit then break end
    local affordable = math.floor((budget - total) / row.unitPrice)
    local take = math.min(row.quantity, affordable)
    if take <= 0 then break end
    quantity, total = quantity + take, total + take * row.unitPrice
    if take < row.quantity then break end
  end
  return quantity, total
end

-- "3g50s20c", "3.89s", "389" → copper. Returns nil when it cannot read it.
function ns.ParseMoney(text)
  if not text then return nil end
  text = text:lower():gsub("%s", "")
  if text:match("^%d+$") then return tonumber(text) end
  local total, matched = 0, false
  for amount, unit in text:gmatch("([%d%.]+)([gsc])") do
    local value = tonumber(amount)
    if not value then return nil end
    total = total + value * ({ g = 10000, s = 100, c = 1 })[unit]
    matched = true
  end
  if not matched then return nil end
  return math.floor(total + 0.5)
end

return ns
