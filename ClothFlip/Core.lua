-- Settings, the session's spending, and the two actions every press goes through.
local addonName, ns = ...

-- Newer clients (WoW Forever is one) keep this under C_Item only.
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo

local DEFAULTS = {
  cloth = "silk",          -- which cloth the scan looks for
  margin = 0.05,           -- buy at least this much under the vendor value
  bandages = true,         -- count bandage vendor value (you know the First Aid recipe)
  resale = {},             -- cloth key → copper per piece you are happy to pay to relist
  budget = 10 * 10000,     -- most to spend per session, in copper
}

ns.spent = 0
ns.deals = {}
ns.status = "Open the auction house and press Scan."

local function copyDefaults(target, source)
  for k, v in pairs(source) do
    if target[k] == nil then
      target[k] = type(v) == "table" and {} or v
    end
  end
end

function ns.Print(message)
  DEFAULT_CHAT_FRAME:AddMessage("|cff8fd6ffClothFlip|r " .. message)
end

function ns.Money(copper)
  return GetCoinTextureString(math.floor((copper or 0) + 0.5))
end

function ns.Cloth()
  return ns.ClothByKey(ClothFlipDB.cloth) or ns.CLOTH[3]
end

local function vendorPrice(itemId)
  local sellPrice = select(11, GetItemInfo(itemId))
  return sellPrice
end

-- The highest price per piece worth paying for the chosen cloth, and why.
function ns.Limit()
  local cloth = ns.Cloth()
  local value, how = ns.VendorValue(cloth, vendorPrice, ClothFlipDB.bandages)
  local resale = ClothFlipDB.resale[cloth.key]
  local limit = ns.UnitLimit(value, ClothFlipDB.margin, resale)
  local reason
  if resale and resale >= limit then
    reason = "your resale price"
  elseif how == "raw" then
    reason = "vendor price of the cloth"
  else
    reason = "vendor price of " .. (GetItemInfo(how) or ("item " .. how))
  end
  return limit, reason
end

function ns.Left()
  return ClothFlipDB.budget - ns.spent
end

function ns.SetStatus(text)
  ns.status = text
  if ns.Refresh then ns.Refresh() end
end

function ns.Backend()
  if C_AuctionHouse and C_AuctionHouse.SendSearchQuery then return ns.Modern end
  return ns.Legacy
end

-- The game hides Lua errors unless asked to show them; a press that fails says so in the chat instead.
local function guarded(what, action)
  local ok, err = xpcall(action, function(e) return e end)
  if not ok then
    ns.Print("|cffff6060" .. what .. " failed:|r " .. tostring(err))
    ns.SetStatus(what .. " failed; the reason is in the chat.")
  end
end

-- Bound to a key and to the Scan button: a press is what lets the game send the query.
function ClothFlip_Scan()
  if not ns.ahOpen then return ns.Print("open the auction house first.") end
  guarded("Scan", function() ns.Backend().Scan(ns.Cloth()) end)
end

-- Bound to a key and to the Buy button: one press, at most one purchase.
function ClothFlip_BuyNext()
  if not ns.ahOpen then return ns.Print("open the auction house first.") end
  guarded("Buy", function() ns.Backend().BuyNext(ns.Cloth()) end)
end

local function cmd(input)
  local word, rest = (input or ""):match("^(%S*)%s*(.-)$")
  word = word:lower()
  if word == "cloth" and ns.ClothByKey(rest) then
    ClothFlipDB.cloth = rest:lower()
    ns.deals = {}
    ns.SetStatus("Now looking for " .. ns.Cloth().name .. ". Press Scan.")
  elseif word == "resale" then
    local key, price = rest:match("^(%S+)%s*(.*)$")
    local cloth = ns.ClothByKey(key)
    if not cloth then return ns.Print("usage: /cf resale silk 3s50 (or: /cf resale silk off)") end
    if price == "off" then
      ClothFlipDB.resale[cloth.key] = nil
      ns.Print(cloth.name .. ": no resale price.")
    else
      local copper = ns.ParseMoney(price)
      if not copper then return ns.Print("could not read the price \"" .. price .. "\".") end
      ClothFlipDB.resale[cloth.key] = copper
      ns.Print(cloth.name .. ": buy up to " .. ns.Money(copper) .. " a piece to resell.")
    end
  elseif word == "budget" then
    local copper = ns.ParseMoney(rest)
    if not copper then return ns.Print("usage: /cf budget 10g") end
    ClothFlipDB.budget = copper
    ns.Print("session budget " .. ns.Money(copper) .. ", spent so far " .. ns.Money(ns.spent) .. ".")
  elseif word == "margin" and tonumber(rest) then
    ClothFlipDB.margin = tonumber(rest) / 100
    ns.Print(("margin under vendor value: %d%%."):format(tonumber(rest)))
  elseif word == "bandages" then
    ClothFlipDB.bandages = rest:lower() ~= "off"
    ns.Print("bandage value " .. (ClothFlipDB.bandages and "counted." or "ignored."))
  elseif word == "reset" then
    ns.spent = 0
    ns.Print("spending this session reset to 0.")
  else
    local limit, reason = ns.Limit()
    ns.Print(("%s: up to %s a piece (%s). Spent %s of %s."):format(
      ns.Cloth().name, ns.Money(limit), reason, ns.Money(ns.spent), ns.Money(ClothFlipDB.budget)))
    ns.Print("/cf cloth linen|wool|silk|mageweave|runecloth · /cf resale silk 3s50 · /cf budget 10g · "
      .. "/cf margin 5 · /cf bandages on|off · /cf reset")
  end
  if ns.Refresh then ns.Refresh() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
events:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" and arg == addonName then
    ClothFlipDB = ClothFlipDB or {}
    copyDefaults(ClothFlipDB, DEFAULTS)
    for _, cloth in ipairs(ns.CLOTH) do
      GetItemInfo(cloth.id) -- asks the game to cache vendor prices before the first scan
      for _, made in ipairs(cloth.bandages) do GetItemInfo(made[1]) end
    end
    SLASH_CLOTHFLIP1, SLASH_CLOTHFLIP2 = "/clothflip", "/cf"
    SlashCmdList.CLOTHFLIP = cmd
    BINDING_HEADER_CLOTHFLIP = "ClothFlip"
    BINDING_NAME_CLOTHFLIP_BUYNEXT = "Buy the next cloth deal"
    BINDING_NAME_CLOTHFLIP_SCAN = "Scan for cloth deals"
  elseif event == "AUCTION_HOUSE_SHOW" then
    ns.ahOpen = true
    if ns.Show then ns.Show() end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ns.ahOpen = false
    ns.Backend().Reset()
    if ns.Hide then ns.Hide() end
  end
end)
