-- The pure rules in Deals.lua: deals under the price, how much of a commodity to buy, reading prices, the profit maths.
local Game = require("support.game")

describe("Deals", function()
  local ns = Game.new({ ah = false }).ns

  it("reads prices the way people write them", function()
    assert.are.equal(199, ns.ParseMoney("1s99"))
    assert.are.equal(389, ns.ParseMoney("3.89s"))
    assert.are.equal(12000, ns.ParseMoney("1g20"))
    assert.are.equal(35020, ns.ParseMoney("3g 50s 20c"))
    assert.are.equal(389, ns.ParseMoney("389"))
    assert.is_nil(ns.ParseMoney("abc"))
    assert.is_nil(ns.ParseMoney("2x"))
  end)

  it("finds the item id in a link, an item: string or a number", function()
    assert.are.equal(4306, ns.ItemIdFrom("|cffffffff|Hitem:4306::::::::60:::::|h[Silk Cloth]|h|r"))
    assert.are.equal(4306, ns.ItemIdFrom(" 4306 "))
    assert.is_nil(ns.ItemIdFrom("Silk Cloth"))
  end)

  it("lists separate auctions under the price, cheapest per piece first, never your own", function()
    local deals, cheapest = ns.ItemDeals({
      { auctionID = 1, quantity = 20, buyout = 4000 },             -- 200 each
      { auctionID = 2, quantity = 10, buyout = 1500 },             -- 150 each
      { auctionID = 3, quantity = 5, buyout = 500, mine = true },  -- yours
      { auctionID = 4, quantity = 1, buyout = 300 },               -- 300 each: over
    }, 200)
    assert.are.same({ 2, 1 }, { deals[1].auctionID, deals[2].auctionID })
    assert.are.equal(150, cheapest)
  end)

  it("buys every commodity piece under the price, within the money there is", function()
    local rows = {
      { quantity = 5, unitPrice = 120 }, { quantity = 10, unitPrice = 100 }, { quantity = 3, unitPrice = 300 },
    }
    assert.are.same({ 15, 1600, 100 }, { ns.CommodityQuantity(rows, 150, 1000000) })
    assert.are.same({ 12, 1240, 100 }, { ns.CommodityQuantity(rows, 150, 1250) })
  end)

  it("plans what to sell at the vendor: listed items only, keeping some, never what the vendor will not buy", function()
    local stacks = {
      { bag = 0, slot = 1, item = 6451, count = 20 },
      { bag = 0, slot = 2, item = 6451, count = 5 },
      { bag = 1, slot = 1, item = 6451, count = 20 },
      { bag = 1, slot = 2, item = 4306, count = 10 },                  -- not on the list
      { bag = 1, slot = 3, item = 9999, count = 1, noValue = true },   -- the vendor pays nothing
    }
    local all = ns.SellPlan(stacks, { [6451] = {}, [9999] = {} })
    assert.are.same({ "0:1", "0:2", "1:1" }, (function()
      local out = {}
      for _, s in ipairs(all) do table.insert(out, s.bag .. ":" .. s.slot) end
      return out
    end)())
    local keeping = ns.SellPlan(stacks, { [6451] = { keep = 20 } })
    assert.are.equal(2, #keeping, "one stack of 20 and the 5 go; 20 stay")
    assert.are.equal(25, keeping[1].count + keeping[2].count)
    assert.are.same({}, ns.SellPlan(stacks, { [6451] = { keep = 100 } }))
  end)

  it("suggests the most to pay so a flip leaves the profit after the auction house's 5%", function()
    assert.are.equal(158, ns.SuggestedBuy(200, 20))           -- 200 × 0.95 ÷ 1.2
    assert.is_true(ns.ProfitPerPiece(158, 200) >= 158 * 0.2)
    assert.are.equal(9500, ns.SuggestedBuy(10000, 0))
    assert.is_nil(ns.SuggestedBuy(nil, 20))
    assert.is_nil(ns.SuggestedBuy(1, 50), "a price that rounds to nothing is no suggestion")
  end)
end)
