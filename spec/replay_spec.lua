-- Sessions recorded in the game (spec/traces/, from make traces) replayed against the addon as it is now.
-- Every recording must replay without an error, never report more purchases than the game confirmed, and stay
-- within the budget. A recording with `expect = { ... }` checks more: see the README.
local Game = require("support.game")
local Replay = require("support.replay")
local Traces = require("traces")

local SILK = 4306

local function recordings()
  local found = {}
  local list = io.popen("ls spec/traces/*.lua 2>/dev/null")
  for path in list:lines() do table.insert(found, path) end
  list:close()
  return found
end

local function check(trace, game)
  assert.are.same({}, game.errors)
  assert.is_true(Replay.bought(game) <= Replay.confirmations(trace),
    "it said bought more often than the game confirmed a purchase")
  assert.is_true(game.ns.spent <= game.db.budget, "it spent more than the budget")
  local expect = trace.expect or {}
  if expect.bought then assert.are.equal(expect.bought, Replay.bought(game)) end
  if expect.spent then assert.are.equal(expect.spent, game.ns.spent) end
  for _, pattern in ipairs(expect.said or {}) do
    assert.is_true(#game:said(pattern) > 0, "it should have said: " .. pattern)
  end
  for _, pattern in ipairs(expect.never or {}) do
    assert.are.same({}, game:said(pattern), "it must not say: " .. pattern)
  end
end

describe("Recording and replaying", function()
  it("records a session in the game, saves it, and replays it to the same result", function()
    local game = Game.new({ names = { [SILK] = "Silk Cloth" } })
    game:slash("item " .. SILK)
    game:slash("price 2s")
    game:slash("record")
    game:press("search")
    game:advance(0.3)
    game:answerCommodity(SILK, { { quantity = 12, unitPrice = 150 }, { quantity = 30, unitPrice = 250 } })
    game:advance(0.2)
    game:fire("COMMODITY_PRICE_UPDATED", 150, 1800)
    game:advance(1)
    game:press("buy")
    game:advance(0.4)
    game:fire("COMMODITY_PRICE_UPDATED", 180, 2160) -- the price moved during the buy, still under
    game:advance(0.3)
    game:fire("COMMODITY_PURCHASE_SUCCEEDED")
    game:fire("CHAT_MSG_SYSTEM", "You won an auction for Silk Cloth")
    game:slash("record")
    assert.are.equal(2160, game.ns.spent)

    local saved = assert(loadstring("return " .. Traces.serialize(game.db.traces[1])))()
    assert.are.equal("Silk Cloth", saved.name)
    local answer
    for _, e in ipairs(saved.entries) do
      if e.n == "COMMODITY_SEARCH_RESULTS_UPDATED" then answer = answer or e end
    end
    assert.are.same({
      { quantity = 12, unitPrice = 150, mine = false }, { quantity = 30, unitPrice = 250, mine = false },
    }, answer.rows, "the listing is kept with the answer")
    local replayed = Replay.run(saved)
    assert.are.same({}, replayed.errors)
    assert.are.equal(2160, replayed.ns.spent)
    assert.are.equal(1, Replay.bought(replayed))
    check(saved, replayed)
  end)

  it("keeps no chat other than the auction house's own lines", function()
    local game = Game.new()
    game:slash("record")
    game:fire("CHAT_MSG_SYSTEM", "Bob has come online.")
    game:fire("CHAT_MSG_SYSTEM", "You won an auction for Silk Cloth")
    local kept = {}
    for _, e in ipairs(game.db.traces[1].entries) do
      if e.k == "event" then table.insert(kept, e.a[1]) end
    end
    assert.are.same({ "You won an auction for Silk Cloth" }, kept)
  end)
end)

describe("Recorded sessions", function()
  for _, path in ipairs(recordings()) do
    it(path, function()
      local trace = dofile(path)
      check(trace, Replay.run(trace))
    end)
  end
end)
