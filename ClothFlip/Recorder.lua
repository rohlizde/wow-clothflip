-- /cf record: keeps what happens at the auction house while ClothFlip works, so a problem met in the game can be
-- replayed on the Mac as a test (make traces, then spec/replay_spec.lua). Saved with the settings at logout or /reload.
-- Kept: your presses, what ClothFlip asks the auction house, what it answers (the listings with their prices), and
-- what ClothFlip told you. Nothing else: no chat from other players, no names.
local _, ns = ...

local MAX_ENTRIES = 4000 -- per session; later entries are dropped
local MAX_SESSIONS = 5   -- the oldest is dropped

local session, started

local EVENTS = {
  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED",
  "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_FAILED", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASED",
  "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
  "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "CHAT_MSG_SYSTEM",
}

-- A value as it can be saved: numbers, strings, booleans, and tables of those (an item key, for example).
local function plain(value, depth)
  local kind = type(value)
  if kind == "number" or kind == "boolean" then return value end
  if kind == "string" then
    if issecretvalue and issecretvalue(value) then return "<hidden>" end
    return value
  end
  if kind == "table" and (depth or 0) < 2 then
    local copy = {}
    for k, v in pairs(value) do
      if type(k) == "string" or type(k) == "number" then copy[k] = plain(v, (depth or 0) + 1) end
    end
    return copy
  end
  return nil
end

local function add(entry)
  if not session then return end
  if #session.entries >= MAX_ENTRIES then
    session.truncated = true
    return
  end
  entry.t = math.floor((GetTime() - started) * 1000 + 0.5) / 1000
  table.insert(session.entries, entry)
end

function ns.Recording()
  return session ~= nil
end

-- kind "press": which; "call": the auction house function and its arguments; "said": a line ClothFlip printed.
function ns.Record(kind, name, ...)
  if not session then return end
  local args = {}
  for i = 1, select("#", ...) do args[i] = plain((select(i, ...))) end
  add({ k = kind, n = name, a = args, ready = kind == "call" and C_AuctionHouse.IsThrottledMessageSystemReady
    and C_AuctionHouse.IsThrottledMessageSystemReady() or nil })
end

-- The listing the auction house shows with a search answer, so the replay shows the same.
local function listing(event, a)
  if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    local rows = {}
    for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(a) do
      local r = C_AuctionHouse.GetCommoditySearchResultInfo(a, i)
      if r then table.insert(rows, { quantity = r.quantity, unitPrice = r.unitPrice, mine = r.containsOwnerItem }) end
    end
    return rows
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a) == "table" then
    local rows = {}
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(a) do
      local r = C_AuctionHouse.GetItemSearchResultInfo(a, i)
      if r then
        table.insert(rows, { auctionID = r.auctionID, quantity = r.quantity, buyout = r.buyoutAmount,
                             mine = r.containsOwnerItem or r.containsAccountItem })
      end
    end
    return rows
  end
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...)
  if not session then return end
  if event == "CHAT_MSG_SYSTEM" then
    -- Only the auction house's own lines ("You won an auction for …"), and only when the game lets addons read them.
    local text = ...
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) or not text:lower():find("auction") then
      return
    end
  end
  local args = {}
  for i = 1, select("#", ...) do args[i] = plain((select(i, ...))) end
  add({ k = "event", n = event, a = args, rows = listing(event, ...) })
end)

local function stop()
  if not session then return end
  frame:UnregisterAllEvents()
  local count = #session.entries
  session = nil
  ns.Print(("recording stopped: %d steps kept. /reload or log out to save them, then run make traces."):format(count))
end

local function start()
  ClothFlipDB.traces = ClothFlipDB.traces or {}
  while #ClothFlipDB.traces >= MAX_SESSIONS do table.remove(ClothFlipDB.traces, 1) end
  started = GetTime()
  session = {
    when = date and date("%Y-%m-%d %H:%M") or tostring(time()), version = ns.version,
    item = ClothFlipDB.item, name = ns.ItemName(), target = ClothFlipDB.target, budget = ClothFlipDB.budget,
    spent = ns.spent, money = GetMoney(), refreshMs = ClothFlipDB.refreshMs, holdMs = ClothFlipDB.holdMs,
    entries = {},
  }
  table.insert(ClothFlipDB.traces, session)
  for _, event in ipairs(EVENTS) do pcall(frame.RegisterEvent, frame, event) end
  ns.Print("recording: every step at the auction house is kept until /cf record again (or /reload). Then reload "
    .. "or log out, and send me the word: the file is in your WTF folder.")
end

function ns.ToggleRecording(word)
  if word == "clear" then
    stop()
    ClothFlipDB.traces = nil
    return ns.Print("recordings cleared.")
  end
  if session then stop() else start() end
end
