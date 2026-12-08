-- Plays a session recorded in the game (/cf record) against the addon as it is now, in the stand-in game:
-- the same presses, at the same moments, and the auction house answering exactly what it answered then.
-- What the addon did and said then is in the recording; what it does now is in the returned game.
local Game = require("support.game")

local Replay = {}

local CONFIRMATIONS = {
  COMMODITY_PURCHASE_SUCCEEDED = true, COMMODITY_PURCHASED = true, AUCTION_HOUSE_PURCHASE_COMPLETED = true,
}

local function names(trace)
  local found = {}
  if trace.item and trace.name then found[trace.item] = trace.name end
  for _, e in ipairs(trace.entries) do
    if e.k == "set" and e.n == "item" and e.a[2] then found[e.a[1]] = e.a[2] end
  end
  return found
end

-- How many purchases the game confirmed in the recording (an event, or its "You won an auction" line).
function Replay.confirmations(trace)
  local count = 0
  for _, e in ipairs(trace.entries) do
    if e.k == "event" and (CONFIRMATIONS[e.n] or (e.n == "CHAT_MSG_SYSTEM" and tostring(e.a[1]):find("won"))) then
      count = count + 1
    end
  end
  return count
end

function Replay.run(trace)
  local game = Game.new({
    names = names(trace), money = trace.money,
    db = { item = trace.item, target = trace.target, budget = trace.budget, refreshMs = trace.refreshMs,
           holdMs = trace.holdMs },
  })
  local ns = game.ns
  ns.spent = trace.spent or 0
  game.errors = {}
  local start = game.now
  for _, e in ipairs(trace.entries) do
    local due = start + e.t - game.now
    if due > 0 then game:advance(due) end
    local ok, err = pcall(function()
      if e.k == "press" then
        game:press(e.n)
      elseif e.k == "set" and e.n == "item" then
        ns.SetItem(tostring(e.a[1]))
      elseif e.k == "set" and e.n == "target" then
        game.db.target = e.a[1]
        ns.Modern.Recheck()
      elseif e.k == "set" and e.n == "budget" then
        game.db.budget = e.a[1]
      elseif e.k == "call" and e.ready ~= nil then
        game.ready = e.ready -- the auction house was busy (or free) at that moment
      elseif e.k == "event" then
        if e.rows and e.n == "COMMODITY_SEARCH_RESULTS_UPDATED" then game:listCommodity(e.a[1], e.rows) end
        if e.rows and e.n == "ITEM_SEARCH_RESULTS_UPDATED" then game:listItems(e.rows) end
        game:fire(e.n, unpack(e.a))
      end
    end)
    if not ok then table.insert(game.errors, ("at %.3f s (%s %s): %s"):format(e.t, e.k, tostring(e.n), err)) end
  end
  game:advance(10) -- let what was in flight settle
  return game
end

-- What the addon said "bought" for (not "not bought").
function Replay.bought(game)
  local count = 0
  for _, line in ipairs(game.chat) do
    if line:find("bought ") and not line:find("not bought") then count = count + 1 end
  end
  return count
end

return Replay
