-- Settings (the item and the most to pay per piece), the session's spending, and the two key actions.
local addonName, ns = ...

-- Newer clients (WoW Forever is one) keep these under C_Item only.
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant

local DEFAULTS = {
  item = nil,              -- item id to watch
  target = nil,            -- most to pay per piece, in copper
  budget = 10 * 10000,     -- most to spend per session, in copper
  refreshMs = 2000,        -- milliseconds between searches while watching
  holdMs = 4000,           -- milliseconds a ready price is kept before checking again
  craftTimer = true,       -- show the crafting time left beside the profession window
  mailSummary = true,      -- show what the whole mailbox holds beside the Inbox
  minimap = true,          -- show the button on the minimap
  minimapAngle = 205,      -- where on the minimap's edge, in degrees from its right side, counter-clockwise
}

-- The version is written once, in ClothFlip.toc.
local metadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
ns.version = metadata and metadata(addonName, "Version") or "?"
ns.spent = 0
ns.status = "Set the item and your price, then press Search."

function ns.Print(message)
  DEFAULT_CHAT_FRAME:AddMessage("|cff8fd6ffClothFlip|r " .. message)
  if ns.Record then ns.Record("said", message) end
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
    ns.Record("set", "item", id, ns.ItemName(id))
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
  ns.Record("set", "target", copper)
  ns.SetStatus("Buying at or under " .. ns.Money(copper) .. " a piece.")
  if ns.Modern then ns.Modern.Recheck() end
  return true
end

-- The two timings, in whole milliseconds: how often to search, how long a ready price is held.
ns.TIMINGS = {
  refresh = { key = "refreshMs", min = 500, max = 10000, say = "search every" },
  hold = { key = "holdMs", min = 1000, max = 30000, say = "hold the price" },
}

-- Returns true when the setting was stored (possibly moved into its range), false when the text was refused.
-- quiet: while typing, store a valid in-range value and say nothing; anything else waits for the box to be left.
function ns.SetTiming(which, text, quiet)
  local limit = ns.TIMINGS[which]
  local now = ClothFlipDB[limit.key]
  local clean = tostring(text or ""):gsub("%s", ""):gsub("ms$", "")
  local ms = clean:match("^%d+$") and tonumber(clean)
  if quiet then
    if ms and ms >= limit.min and ms <= limit.max then ClothFlipDB[limit.key] = ms end
    return
  end
  if not ms then
    ns.Print(("|cffff6060%s:|r \"%s\" is not a whole number of milliseconds. Use %d to %d (now %d)."):format(
      limit.say, tostring(text), limit.min, limit.max, now))
    if ns.Refresh then ns.Refresh() end
    return false
  end
  local kept = math.max(limit.min, math.min(limit.max, ms))
  ClothFlipDB[limit.key] = kept
  if kept ~= ms then
    ns.Print(("%s %d ms (%d is outside %d to %d)."):format(limit.say, kept, ms, limit.min, limit.max))
  elseif kept ~= now then
    ns.Print(("%s %d ms."):format(limit.say, kept))
  end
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
  ns.Record("press", "search")
  guarded("Search", function()
    if ns.ApplyBoxes then ns.ApplyBoxes() end
    ns.Modern.Toggle()
  end)
end

-- Button 2 / its key: buy the cheapest offer under the price, then refresh.
function ClothFlip_BuyNext()
  if not ns.ahOpen then return ns.Print("open the auction house first.") end
  ns.Record("press", "buy")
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
    ns.Record("set", "budget", copper)
    ns.Print("session budget " .. ns.Money(copper) .. ", spent so far " .. ns.Money(ns.spent) .. ".")
  elseif word == "debug" then
    ClothFlipDB.debug = not ClothFlipDB.debug
    ns.Print("trace " .. (ClothFlipDB.debug and "on: each step shows in the chat." or "off."))
    if ClothFlipDB.debug and C_AuctionHouse then
      ns.Trace(("item=%s price=%s searchQuery=%s throttleReady=%s"):format(tostring(ClothFlipDB.item),
        tostring(ClothFlipDB.target), tostring(C_AuctionHouse.SendSearchQuery ~= nil),
        tostring(C_AuctionHouse.IsThrottledMessageSystemReady and C_AuctionHouse.IsThrottledMessageSystemReady())))
    end
  elseif word == "reagents" or word == "settings" or word == "options" then
    ns.OpenSettings()
  elseif word == "profit" then
    ns.SetProfit(rest)
    ns.Print(("profit %d%% on what you pay."):format(ClothFlipDB.profit))
  elseif word == "look" then
    ns.DescribePouch()
  elseif word == "sell" then
    if rest:lower() == "now" then ns.SellNow(false) else ns.OpenSellSettings() end
  elseif word == "craft" or word == "crafting" then
    ns.CraftCommand(rest)
  elseif word == "mail" or word == "mailbox" then
    ns.MailCommand(rest)
  elseif word == "stats" or word == "statistics" then
    if rest:lower() == "reset" then ns.AskClearHistory() else ns.OpenStatistics() end
  elseif word == "minimap" then
    ns.MinimapCommand(rest)
  elseif word == "changes" or word == "new" then
    ns.ShowChanges()
  elseif word == "record" then
    ns.ToggleRecording(rest:lower())
  elseif word == "reset" then
    ns.spent = 0
    ns.Print("spending this session reset to 0.")
  else
    ns.Print(("%s at or under %s a piece. Spent %s of %s."):format(
      ns.ItemName() or "no item", ClothFlipDB.target and ns.Money(ClothFlipDB.target) or "no price",
      ns.Money(ns.spent), ns.Money(ClothFlipDB.budget)))
    ns.Print(("search every %d ms, hold the price %d ms."):format(ClothFlipDB.refreshMs, ClothFlipDB.holdMs))
    ns.Print("/cf item <shift-click or id> · /cf price 3s89 · /cf refresh 2000 · /cf hold 4000 · /cf budget 10g · "
      .. "/cf reset")
    ns.Print("/cf reagents: the reagent list and suggested prices · /cf profit 20")
    ns.Print("/cf sell: the sell list for vendors · /cf sell now: sell it at an open vendor")
    ns.Print("/cf craft: the crafting time left beside the profession window · /cf craft on|off")
    ns.Print("/cf mail: what the whole mailbox holds, beside the Inbox · /cf mail on|off · /cf mail reset")
    ns.Print("/cf stats: what you bought, crafted and sold, and the profit · /cf stats reset")
    ns.Print("/cf minimap: hide the button on the minimap, or show it again")
    ns.Print("/cf changes: what changed in each version")
    ns.Print("/cf record: keep every auction house step, to send me when something goes wrong · /cf record clear")
  end
  if ns.Refresh then ns.Refresh() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("AUCTION_HOUSE_SHOW")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("AUCTION_HOUSE_CLOSED")
pcall(events.RegisterEvent, events, "GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" and arg == addonName then
    ClothFlipDB = ClothFlipDB or {}
    for k, v in pairs(DEFAULTS) do
      if ClothFlipDB[k] == nil then ClothFlipDB[k] = v end
    end
    -- 1.7 kept the timings in seconds.
    if ClothFlipDB.refresh then ClothFlipDB.refreshMs = math.floor(ClothFlipDB.refresh * 1000 + 0.5) end
    if ClothFlipDB.hold then ClothFlipDB.holdMs = math.floor(ClothFlipDB.hold * 1000 + 0.5) end
    ClothFlipDB.refresh, ClothFlipDB.hold = nil, nil
    -- Settings from the cloth-only version are not used any more.
    ClothFlipDB.cloth, ClothFlipDB.resale, ClothFlipDB.margin, ClothFlipDB.bandages = nil, nil, nil, nil
    if ClothFlipDB.item and C_Item and C_Item.RequestLoadItemDataByID then
      C_Item.RequestLoadItemDataByID(ClothFlipDB.item)
    end
    ns.ReagentDefaults()
    ns.SellDefaults()
    ns.BuildSettings()
    ns.BuildSellSettings()
    ns.BuildCraftSettings()
    ns.BuildMailSettings()
    ns.BuildStatistics()
    ns.BuildMinimapButton()
    SLASH_CLOTHFLIP1, SLASH_CLOTHFLIP2 = "/clothflip", "/cf"
    SlashCmdList.CLOTHFLIP = cmd
    BINDING_HEADER_CLOTHFLIP = "ClothFlip"
    BINDING_NAME_CLOTHFLIP_BUYNEXT = "Buy the cheapest under my price"
    BINDING_NAME_CLOTHFLIP_SCAN = "Search / stop watching"
  elseif event == "PLAYER_LOGIN" then
    C_Timer.After(3, ns.ShowNewChanges) -- once the chat and the world are up
  elseif event == "AUCTION_HOUSE_SHOW" then
    ns.ahOpen = true
    if ns.Show then ns.Show() end
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ns.ahOpen = false
    ns.Modern.Reset()
    ns.HidePicker()
    if ns.Hide then ns.Hide() end
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if ns.Refresh then ns.Refresh() end -- the item's name has arrived
    ns.ReagentsChanged()
    ns.RefreshStatistics()
  end
end)
