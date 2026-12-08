-- The reagent list (2.0): suggested prices, editing, and picking one to flip.
local Game = require("support.game")

local SILK = 4306

local function index(game, id)
  for i, r in ipairs(game.db.reagents) do
    if r.item == id then return i end
  end
end

describe("The reagent list", function()
  it("starts with the starter list and a 20% profit, and keeps a saved list as it is", function()
    local game = Game.new()
    assert.are.equal(21, #game.db.reagents)
    assert.are.equal(20, game.db.profit)
    local saved = Game.new({ db = { reagents = { { item = 1, sell = 500 } }, profit = 35 } })
    assert.are.same({ { item = 1, sell = 500 } }, saved.db.reagents)
    assert.are.equal(35, saved.db.profit)
  end)

  it("suggests from the sell price, else from the market seen; your max replaces the suggestion", function()
    local game = Game.new()
    local ns, i = game.ns, index(game, SILK)
    local silk = game.db.reagents[i]
    assert.is_nil(ns.BuyPrice(silk), "no sell price and never seen: no suggestion")
    ns.RememberMarket(SILK, 180)
    assert.are.same({ 142, "suggested" }, { ns.BuyPrice(silk) })    -- 180 × 0.95 ÷ 1.2
    assert.is_true(ns.SetReagentPrice(i, "sell", "2s"))
    assert.are.same({ 158, "suggested" }, { ns.BuyPrice(silk) })
    assert.is_true(ns.SetReagentPrice(i, "buy", "1s50"))
    assert.are.same({ 150, "yours" }, { ns.BuyPrice(silk) })
    assert.is_true(ns.SetReagentPrice(i, "buy", ""))
    assert.are.same({ 158, "suggested" }, { ns.BuyPrice(silk) })
  end)

  it("refuses what it cannot read and says why, keeping the old value", function()
    local game = Game.new()
    local i = index(game, SILK)
    assert.is_false(game.ns.SetReagentPrice(i, "sell", "lots"))
    assert.is_nil(game.db.reagents[i].sell)
    assert.are.equal(1, #game:said("could not read"))
    assert.is_false(game.ns.SetProfit("abc"))
    assert.is_false(game.ns.SetProfit("900"))
    assert.are.equal(20, game.db.profit)
    game:slash("profit 25")
    assert.are.equal(25, game.db.profit)
  end)

  it("adds by id once and removes", function()
    local game = Game.new({ names = { [12345] = "Thing" } })
    assert.is_true(game.ns.AddReagent("item:12345"))
    assert.is_false(game.ns.AddReagent("12345"))
    assert.are.equal(22, #game.db.reagents)
    game.ns.RemoveReagent(22)
    assert.are.equal(21, #game.db.reagents)
  end)

  it("picking a reagent sets its item and price and starts searching, restarting a search already running", function()
    local game = Game.new({ names = { [SILK] = "Silk Cloth", [2589] = "Linen Cloth" } })
    local ns = game.ns
    ns.SetReagentPrice(index(game, SILK), "sell", "2s")
    ns.SetReagentPrice(index(game, 2589), "sell", "60")
    ns.FlipReagent(index(game, 2589))
    assert.are.same({ 2589, 47 }, { game.db.item, game.db.target })
    ns.FlipReagent(index(game, SILK))
    assert.are.same({ SILK, 158 }, { game.db.item, game.db.target })
    assert.is_true(ns.Modern.Watching())
    local searches = game:calls_of("SendSearchQuery")
    assert.are.equal(SILK, searches[#searches].args[1].itemID)
  end)

  it("will not pick a reagent with no price yet", function()
    local game = Game.new()
    game.ns.FlipReagent(index(game, SILK))
    assert.are.equal(0, #game:calls_of("SendSearchQuery"))
    assert.are.equal(1, #game:said("no sell price yet"))
  end)
end)
