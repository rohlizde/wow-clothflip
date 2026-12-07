-- Settings (the item and the most to pay per piece), the session's spending, and the two key actions.
local addonName, ns = ...

-- Newer clients (WoW Forever is one) keep these under C_Item only.
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant

local DEFAULTS = {
  item = nil,              -- item id to watch
  target = nil,            -- most to pay per piece, in copper
  budget = 10 * 10000,     -- most to spend per session, in copper
  refresh = 2,             -- seconds between searches while watching
  hold = 4,                -- seconds a ready price is kept before checking again
}

ns.spent = 0
ns.status = "Set the item and your price, then press Search."

function ns.Print(message)
  DEFAULT_CHAT_FRAME:AddMessage("|cff8fd6ffClothFlip|r " .. message)
end

-- Copper as gold/silver/copper. The name of the game's own formatter differs between clients; plain text otherwise.
function ns.Money(copper)
  copper = math.floor((copper or 0) + 0.5)
  if GetMoneyString then return GetMoneyString(copper, true) end
  if GetCoinTextureString then return GetCoinTextureString(copper) end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  return (g > 0 and g .. "g " or "") .. ((g > 0 or s > 0) and s .. "s " or "") .. c .. "c"
end

-- /cf debug: every step of a search and every auction house answer, in the chat.
function ns.Trace(message)
  if ClothFlipDB and ClothFlipDB.debug then
    DEFAULT_CHAT_FRAME:AddMessage("|cff999999ClothFlip trace:|r " .. message)
  end
end

function ns.SetStatus(text)
  ns.status = text
  if ns.Refresh then ns.Refresh() end
end

function ns.ItemName(id)
  id = id or ClothFlipDB.item
  if not id then return nil end
  return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or GetItemInfo(id) or ("item " .. id)
end

function ns.Left()
  return ClothFlipDB.budget - ns.spent
end

-- text: an item link (shift-click), an item id, or a name the game has seen this session.
function ns.SetItem(text)
  local id = ns.ItemIdFrom(text)
  if not id and text and text ~= "" and GetItemInfoInstant then id = GetItemInfoInstant(text) end
  if not id then
    ns.Print("could not find \"" .. tostring(text) .. "\". Shift-click the item (in the auction house or your bags) "
      .. "into the Item box, or type its id.")
    return false
  end
  if ClothFlipDB.item ~= id then
    ClothFlipDB.item = id
    if ns.Modern then ns.Modern.Reset() end
  end
  if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
  ns.SetStatus("Watching " .. ns.ItemName(id) .. ". Press Search.")
  return true
end

function ns.SetTarget(text)
  local copper = ns.ParseMoney(text)
  if not copper or copper <= 0 then
    ns.Print("could not read the price \"" .. tostring(text) .. "\". Write it like 3s89, 3.89s or 1g20s.")
    return false
  end
  ClothFlipDB.target = copper
  ns.SetStatus("Buying at or under " .. ns.Money(copper) .. " a piece.")
  if ns.Modern then ns.Modern.Recheck() end
  return true
end

-- The two timings: how often to search, how long a ready price is held. Seconds, decimals allowed.
local LIMITS = { refresh = { 0.5, 10, "search every" }, hold = { 1, 30, "hold the price" } }

function ns.SetTiming(which, text)
  local limit = LIMITS[which]
  local seconds = tonumber((tostring(text or ""):gsub(",", ".")))
  if not seconds then
    ns.Print(("usage: /cf %s <seconds>, from %s to %s (now %s)."):format(which, limit[1], limit[2], ClothFlipDB[which]))
    return false
  end
  seconds = math.max(limit[1], math.min(limit[2], seconds))
  ClothFlipDB[which] = seconds
  ns.Print(("%s %ss."):format(limit[3], seconds))
  if ns.Refresh then ns.Refresh() end
  return true
end

function ns.Ready()
  local missing = not ClothFlipDB.item and "Set the item first: click in the Item box, shift-click the item, Enter."
    or not ClothFlipDB.target and "Set your price first: type it in the price box (e.g. 2s) and press Enter."
  if missing then
    ns.Print(missing)
    ns.SetStatus(missing)
    return false
  end
  return true
end

-- The game hides Lua errors unless asked to show them; a press that fails says so in the chat instead.
local function guarded(what, action)
  local ok, err = xpcall(action, function(e) return e end)
  if not ok then
    ns.Print("|cffff6060" .. what .. " failed:|r " .. tostring(err))
    ns.SetStatus(what .. " failed; the reason is in the chat.")
  end
end

-- Button 1 / its key: start watching the item (search, then refresh every few seconds), or stop.
function ClothFlip_Scan()
  if not ns.ahOpen then return ns.Print("open the auction house first.") end
  guarded("Search", function()
    if ns.ApplyBoxes then ns.ApplyBoxes() end
    ns.Modern.Toggle()
  end)
end

-- Button 2 / its key: buy the cheapest offer under the price, then refresh.
function ClothFlip_BuyNext()
  if not ns.ahOpen then return ns.Print("open the auction house first.") end
  guarded("Buy", function()
    if ns.ApplyBoxes then ns.ApplyBoxes() end
    ns.Modern.Buy()
  end)
end

local function cmd(input)
  local word, rest = (input or ""):match("^(%S*)%s*(.-)$")
  word = word:lower()
  if word == "item" then
    ns.SetItem(rest)
  elseif word == "price" then
    ns.SetTarget(rest)
  elseif word == "refresh" or word == "hold" then
    ns.SetTiming(word, rest)
  elseif word == "budget" then
    local copper = ns.ParseMoney(rest)
    if not copper then return ns.Print("usage: /cf budget 10g") end
    ClothFlipDB.budget = copper
    ns.Print("session budget " .. ns.Money(copper) .. ", spent so far " .. ns.Money(ns.spent) .. ".")
  elseif word == "debug" then
    ClothFlipDB.debug = not ClothFlipDB.debug
    ns.Print("trace " .. (ClothFlipDB.debug and "on: each step shows in the chat." or "off."))
    if ClothFlipDB.debug and C_AuctionHouse then
      ns.Trace(("item=%s price=%s searchQuery=%s throttleReady=%s"):format(tostring(ClothFlipDB.item),
        tostring(ClothFlipDB.target), tostring(C_AuctionHouse.SendSearchQuery ~= nil),
        tostring(C_AuctionHouse.IsThrottledMessageSystemReady and C_AuctionHouse.IsThrottledMessageSystemReady())))
    end
  elseif word == "reset" then
    ns.spent = 0
    ns.Print("spending this session reset to 0.")
  else
    ns.Print(("%s at or under %s a piece. Spent %s of %s."):format(
      ns.ItemName() or "no item", ClothFlipDB.target and ns.Money(ClothFlipDB.target) or "no price",
      ns.Money(ns.spent), ns.Money(ClothFlipDB.budget)))
    ns.Print(("search every %ss, hold the price %ss."):format(ClothFlipDB.refresh, ClothFlipDB.hold))
    ns.Print("/cf item <shift-click or id> · /cf price 3s89 · /cf refresh 2 · /cf hold 4 · /cf budget 10g · /cf reset")
  end
  if ns.Refresh then ns.Refresh() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" and arg == addonName then
    ClothFlipDB = ClothFlipDB or {}
    for k, v in pairs(DEFAULTS) do
      if ClothFlipDB[k] == nil then ClothFlipDB[k] = v end
    end
    -- Settings from the cloth-only version are not used any more.
    ClothFlipDB.cloth, ClothFlipDB.resale, ClothFlipDB.margin, ClothFlipDB.bandages = nil, nil, nil, nil
    if ClothFlipDB.item and C_Item and C_Item.RequestLoadItemDataByID then
      C_Item.RequestLoadItemDataByID(ClothFlipDB.item)
    end
    SLASH_CLOTHFLIP1, SLASH_CLOTHFLIP2 = "/clothflip", "/cf"
    SlashCmdList.CLOTHFLIP = cmd
    BINDING_HEADER_CLOTHFLIP = "ClothFlip"
    BINDING_NAME_CLOTHFLIP_BUYNEXT = "Buy the cheapest under my price"
    BINDING_NAME_CLOTHFLIP_SCAN = "Search / stop watching"
  elseif event == "AUCTION_HOUSE_SHOW" then
    ns.ahOpen = true
    if ns.Show then ns.Show() end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ns.ahOpen = false
    ns.Modern.Reset()
    if ns.Hide then ns.Hide() end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if ns.Refresh then ns.Refresh() end -- the item's name has arrived
  end
end)
