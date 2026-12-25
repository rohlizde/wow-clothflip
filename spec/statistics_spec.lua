-- The statistics (2.5): what is bought, crafted and sold, the profit, the periods, and the page.
-- The rules by number are section 4 of docs/statistics/README.md.
local Game = require("support.game")

local SILK, BANDAGE, WOOL, THREAD, SHIRT = 4306, 6451, 2592, 2321, 7000
local MAKE_BANDAGE, MAKE_SHIRT = 7929, 7930
local NAMES = { [SILK] = "Silk Cloth", [BANDAGE] = "Heavy Silk Bandage", [WOOL] = "Wool Cloth", [THREAD] = "Thread",
  [SHIRT] = "Shirt", [MAKE_BANDAGE] = "Heavy Silk Bandage", [MAKE_SHIRT] = "Shirt" }

local function at(y, m, d, h, min) return os.time({ year = y, month = m, day = d, hour = h or 12, min = min or 0 }) end
local FRIDAY = at(2026, 12, 25)

local function play(options)
  options = options or {}
  return Game.new({ now = options.now or FRIDAY, names = NAMES, db = options.db, realm = options.realm, ah = options.ah,
    vendor = { [BANDAGE] = 400, [SILK] = 150, [SHIRT] = 1000 },
    recipes = { [MAKE_BANDAGE] = { item = BANDAGE, reagents = { { SILK, 2 } } },
                [MAKE_SHIRT] = { item = SHIRT, reagents = { { SILK, 3 }, { WOOL, 1 } } } } })
end

-- Buys pieces at unit copper through the whole flow: search, quote, press, the game's confirmation.
local function buy(game, item, pieces, unit)
  game:slash("budget 1000g")
  game:slash("item " .. item)
  game:slash("price " .. unit)
  if not game.ns.Modern.Watching() then game:press("search") end
  game:answerCommodity(item, { { quantity = pieces, unitPrice = unit } })
  game:fire("COMMODITY_PRICE_UPDATED", unit, pieces * unit)
  game:press("buy")
  game:fire("COMMODITY_PURCHASE_SUCCEEDED")
end

local function craft(game, spell, count, cast, pause)
  game.env.C_TradeSkillUI.CraftRecipe(spell, count)
  for _ = 1, count do game:craft(spell, cast, pause) end
end

local function sell(game, item, pieces) -- by hand
  game:put(0, 1, item, pieces)
  game:openVendor()
  game.env.C_Container.UseContainerItem(0, 1)
  game:advance(1)
  game:closeVendor()
end

local function stats(game, kind, material, t)
  local from, to = game.ns.Period(kind or "day", t or game.now)
  return game.ns.Statistics(from, to, material)
end

local function saved(game) return game.db.history.Testrealm end

describe("Statistics: the example", function()
  it("100 Silk Cloth for 1g 90s, 50 bandages at 3.07 s, sold for 2g: 10 silver and 2m 34s", function()
    local game = play()
    buy(game, SILK, 100, 190)
    craft(game, MAKE_BANDAGE, 50, 3.07)
    game:put(0, 1, BANDAGE, 20)
    game:put(0, 2, BANDAGE, 20)
    game:put(0, 3, BANDAGE, 10)
    game:openVendor() -- Heavy Silk Bandage is Auto: ClothFlip sells it
    game:advance(3)
    local s = stats(game)
    assert.are.same({ 19000, 20000, 1000 }, { s.spent, s.earned, s.profit })
    assert.are.same({ 50, 50 }, { s.made, s.sold })
    assert.are.equal("2m 34s", game.ns.Duration(s.seconds))
    assert.are.equal(0, game.ns.StockCost())
    assert.are.equal(3, #saved(game), "one event each for the purchase, the batch and the sale")
  end)
end)

describe("Statistics: buying", function()
  it("records each kind of purchase once, however many signals the game sends", function()
    local game = play()
    buy(game, SILK, 12, 150)
    game:fire("COMMODITY_PURCHASED", SILK, 12)
    game:fire("CHAT_MSG_SYSTEM", "You won an auction for Silk Cloth")
    game:slash("item " .. WOOL)
    game:press("search")
    game:advance(3)
    game:answerItems(WOOL, { { auctionID = 8, quantity = 10, buyout = 300 } })
    game:press("buy")
    game:fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 8)
    local list = saved(game)
    assert.are.equal(2, #list)
    assert.are.same({ SILK, 12, 1800 }, { list[1].i, list[1].n, list[1].v })
    assert.are.same({ WOOL, 10, 300 }, { list[2].i, list[2].n, list[2].v })
  end)

  it("records nothing the game did not confirm", function()
    local game = play()
    game:slash("item " .. SILK)
    game:slash("price 190")
    game:press("search")
    game:answerCommodity(SILK, { { quantity = 5, unitPrice = 190 } })
    game:fire("COMMODITY_PRICE_UPDATED", 190, 950)
    game:press("buy")
    game:fire("COMMODITY_PURCHASE_FAILED")
    game:advance(40)
    assert.is_nil(game.db.history)
  end)

  it("a purchase confirmed just after the auction house closed is counted", function()
    local game = play()
    game:slash("item " .. SILK)
    game:slash("price 190")
    game:press("search")
    game:answerCommodity(SILK, { { quantity = 5, unitPrice = 190 } })
    game:fire("COMMODITY_PRICE_UPDATED", 190, 950)
    game:press("buy")
    game:fire("AUCTION_HOUSE_CLOSED")
    assert.are.equal(0, #game:calls_of("CancelCommoditiesPurchase"), "a confirmed purchase is not cancelled")
    game:fire("COMMODITY_PURCHASE_SUCCEEDED")
    game:fire("COMMODITY_PURCHASED", SILK, 5)
    assert.are.equal(950, stats(game).spent)
    assert.are.equal(950, game.ns.spent)
  end)

  it("a stack confirmed after the auction house closed, or another item was picked, goes to its own item", function()
    local game = play()
    game:slash("item " .. WOOL)
    game:slash("price 50")
    game:press("search")
    game:answerItems(WOOL, { { auctionID = 8, quantity = 10, buyout = 300 } })
    game:press("buy")
    game:slash("item " .. SILK)
    assert.are.equal(0, game.ns.spent)
    game:fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 8)
    assert.are.equal(300, game.ns.spent)
    assert.are.same({ WOOL, 10 }, { saved(game)[1].i, saved(game)[1].n })
    assert.are.equal(1, #game:said("bought 10 Wool Cloth"))
  end)

  it("another item bought meanwhile is not taken for the one in flight", function()
    local game = play()
    game:slash("item " .. SILK)
    game:slash("price 190")
    game:press("search")
    game:answerCommodity(SILK, { { quantity = 5, unitPrice = 190 } })
    game:fire("COMMODITY_PRICE_UPDATED", 190, 950)
    game:press("buy")
    game:fire("COMMODITY_PURCHASED", WOOL, 3)
    assert.is_nil(game.db.history)
  end)
end)

describe("Statistics: crafting", function()
  it("one batch is one event, with its time; a stopped batch counts what was finished", function()
    local game = play()
    buy(game, SILK, 100, 190)
    game.env.C_TradeSkillUI.CraftRecipe(MAKE_BANDAGE, 50)
    game:craft(MAKE_BANDAGE, 3, 0.5)
    game:craft(MAKE_BANDAGE, 3, 0.5)
    game:fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", MAKE_BANDAGE)
    local e = saved(game)[2]
    assert.are.equal(2, #saved(game))
    assert.are.same({ "make", BANDAGE, 2, 6.5, { [SILK] = 4 } }, { e.k, e.i, e.n, e.s, e.use })
    assert.are.equal(96, game.ns.PiecesInStock(SILK))
  end)

  it("a single craft counts too, and so does a craft with the window closed", function()
    local game = play()
    buy(game, SILK, 4, 100)
    craft(game, MAKE_BANDAGE, 1, 3)
    assert.are.equal(1, stats(game).made)
  end)

  it("rule 5: cloth not bought with ClothFlip is left out", function()
    local game = play()
    buy(game, SILK, 5, 100)
    craft(game, MAKE_BANDAGE, 4, 3) -- two from bought cloth, the fifth piece is too few, the rest is your own
    assert.are.equal(2, stats(game).made)
    assert.are.equal(1, game.ns.PiecesInStock(SILK))
    sell(game, BANDAGE, 4)
    local s = stats(game)
    assert.are.same({ 2, 800, 400 }, { s.sold, s.earned, s.profit })
  end)

  it("rules 6 and 7: two materials share the money by cost; a reagent not bought is marked", function()
    local game = play()
    buy(game, SILK, 3, 200)
    buy(game, WOOL, 1, 200)
    craft(game, MAKE_SHIRT, 1, 4)
    sell(game, SHIRT, 1)
    local silk, wool = stats(game, "day", SILK), stats(game, "day", WOOL)
    assert.are.same({ 750, 150, 3 }, { silk.earned, silk.profit, silk.seconds })
    assert.are.same({ 250, 50, 1 }, { wool.earned, wool.profit, wool.seconds })
    assert.are.equal(1, stats(game).made, "made once, not once per material")
    assert.is_falsy(silk.groups[1].products[1].part)
    buy(game, SILK, 3, 200)
    craft(game, MAKE_SHIRT, 1, 4)
    assert.is_true(stats(game, "day", SILK).groups[1].products[1].part)
  end)
end)

describe("Statistics: selling", function()
  it("rule 1: the oldest pieces go first, at the price paid for them", function()
    local game = play()
    buy(game, SILK, 10, 100)
    buy(game, SILK, 10, 140)
    sell(game, SILK, 15)
    local s = stats(game)
    assert.are.equal(15 * 150 - (1000 + 700), s.profit)
    assert.are.equal(700, game.ns.StockCost(SILK))
  end)

  it("loses no copper however the pieces are taken", function()
    local game = play()
    game.ns.RecordPurchase(SILK, 7, 1000)
    for _ = 1, 7 do game.ns.RecordSale(SILK, 1, 150) end
    assert.are.equal(1050 - 1000, stats(game).profit)
  end)

  it("a stack the vendor refuses, or a bandage used away from a vendor, is not a sale", function()
    local game = play()
    game.ns.RecordPurchase(WOOL, 10, 1000)
    game.ns.RecordPurchase(BANDAGE, 10, 1000)
    sell(game, WOOL, 10) -- worth nothing here
    game:put(0, 2, BANDAGE, 1)
    game.env.C_Container.UseContainerItem(0, 2)
    game:advance(5)
    assert.are.equal(2, #saved(game))
  end)

  it("a stack that stays in its slot is not sold", function()
    local game = play()
    game.ns.RecordPurchase(BANDAGE, 10, 1000)
    game.db.sell = {}
    game:put(0, 1, BANDAGE, 10)
    game:openVendor()
    game.vendor[BANDAGE] = nil -- the sale does not go through
    game.ns.VendorPrice = function() return 400 end
    game.env.C_Container.UseContainerItem(0, 1)
    game:advance(5)
    assert.are.equal(1, #saved(game))
  end)

  it("buying back undoes the sale, and selling again counts it once", function()
    local game = play()
    game.db.sell = {}
    game.ns.RecordPurchase(BANDAGE, 10, 1000)
    game:put(0, 1, BANDAGE, 10)
    game:openVendor()
    game.env.C_Container.UseContainerItem(0, 1)
    game:advance(1)
    assert.are.equal(3000, stats(game).profit)
    game.env.BuybackItem(1)
    game:advance(4)
    local s = stats(game)
    assert.are.same({ 0, 0, 0 }, { s.sold, s.earned, s.profit })
    assert.are.equal(1000, game.ns.StockCost())
    game.env.C_Container.UseContainerItem(4, 16)
    game:advance(4)
    assert.are.equal(3000, stats(game).profit)
  end)

  it("pieces bought back are the first to go again, at their own cost", function()
    local game = play()
    game.ns.RecordPurchase(BANDAGE, 5, 1000)
    game.ns.RecordPurchase(BANDAGE, 5, 1500)
    game.ns.RecordSale(BANDAGE, 5, 2000)
    game.ns.RecordBuyback(BANDAGE, 5, 2000)
    game.ns.RecordSale(BANDAGE, 5, 2000)
    assert.are.equal(1000, stats(game).profit)
  end)

  it("a purchase back that did not happen (full bags) changes nothing", function()
    local game = play()
    game.db.sell = {}
    game.ns.RecordPurchase(BANDAGE, 10, 1000)
    sell(game, BANDAGE, 10)
    game.bagsFull = true
    game.env.BuybackItem(1)
    game:advance(4)
    assert.are.equal(3000, stats(game).profit)
  end)
end)

describe("Statistics: periods and keeping", function()
  it("rule 2: bought on one day and sold on the next, the profit is the next day's", function()
    local game = play({ now = at(2026, 12, 21, 23, 58) })
    game.ns.RecordPurchase(BANDAGE, 10, 1000)
    game:advance(300)
    game.ns.RecordSale(BANDAGE, 10, 4000)
    local monday, tuesday = stats(game, "day", nil, at(2026, 12, 21)), stats(game, "day")
    assert.are.same({ 1000, 0, 0 }, { monday.spent, monday.earned, monday.profit })
    assert.are.same({ 0, 4000, 3000 }, { tuesday.spent, tuesday.earned, tuesday.profit })
  end)

  it("a week runs Monday to Sunday, a month from its first day, over the new year too", function()
    local ns = play().ns
    local function range(kind, t)
      local from, to = ns.Period(kind, t)
      return os.date("%Y-%m-%d %H:%M", from) .. " " .. os.date("%Y-%m-%d %H:%M", to)
    end
    assert.are.equal("2026-12-21 00:00 2026-12-28 00:00", range("week", FRIDAY))
    assert.are.equal("2026-12-21 00:00 2026-12-28 00:00", range("week", at(2026, 12, 27, 23, 59)), "a Sunday")
    assert.are.equal("2026-12-28 00:00 2027-01-04 00:00", range("week", at(2027, 1, 1)))
    assert.are.equal("2026-12-01 00:00 2027-01-01 00:00", range("month", at(2026, 12, 31)))
    assert.are.equal("2026-12-31 00:00 2027-01-01 00:00", range("day", at(2026, 12, 31)))
  end)

  it("gives the same numbers after a reload, whatever happened", function()
    local game = play()
    buy(game, SILK, 33, 157)
    craft(game, MAKE_BANDAGE, 5, 3, 0.1)
    buy(game, SILK, 20, 121)
    craft(game, MAKE_BANDAGE, 14, 3, 0.1)
    sell(game, BANDAGE, 7)
    game:openVendor()
    game.env.BuybackItem(1)
    game:advance(4)
    game:closeVendor()
    sell(game, BANDAGE, 9)
    game.ns.DropStock(SILK)
    local before, cost = stats(game), game.ns.StockCost()
    local again = play({ now = game.now, db = game.db })
    assert.are.same(before, stats(again))
    assert.are.equal(cost, again.ns.StockCost())
  end)

  it("keeps each realm apart, and the reset asks first and clears this one only", function()
    local game = play()
    game.ns.RecordPurchase(SILK, 10, 1000)
    local other = play({ db = game.db, realm = "Elsewhere" })
    assert.are.equal(0, stats(other, "all").spent)
    other.ns.RecordPurchase(SILK, 1, 5)
    other:slash("stats reset")
    assert.are.equal(5, stats(other, "all").spent, "not before Yes")
    other.asked.OnAccept()
    assert.are.equal(0, stats(other, "all").spent)
    assert.are.equal(1, #other.db.history.Testrealm)
  end)

  it("every copper spent is sold or in stock", function()
    local game = play()
    buy(game, SILK, 33, 157)
    craft(game, MAKE_BANDAGE, 7, 3, 0.1)
    sell(game, BANDAGE, 3)
    buy(game, SILK, 11, 121)
    craft(game, MAKE_BANDAGE, 12, 3, 0.1)
    sell(game, BANDAGE, 5)
    local s = stats(game)
    assert.are.equal(s.spent, s.earned - s.profit + game.ns.StockCost())
  end)

  it("removing what is left does not change the profit", function()
    local game = play()
    game.ns.RecordPurchase(BANDAGE, 10, 1000)
    game.ns.RecordSale(BANDAGE, 5, 2000)
    game.ns.DropStock(BANDAGE)
    assert.are.equal(1500, stats(game).profit)
    assert.are.equal(0, game.ns.StockCost())
  end)

  it("writes a time as the example does", function()
    local ns = play().ns
    assert.are.same({ "0s", "2m 34s", "1m 0s", "1h 0m 5s" },
      { ns.Duration(0), ns.Duration(153.5), ns.Duration(59.5), ns.Duration(3605) })
  end)
end)

describe("Statistics: the page", function()
  local function text(t) return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  local function rows(page)
    local found = {}
    for i, l in ipairs(page.table.lines) do
      if l.frame:IsShown() then
        local cells = {}
        for c = 1, #page.table.columns do cells[c] = text(l[c]:GetText()) end
        found[i] = table.concat(cells, "|")
      end
    end
    return found
  end
  local function open(game)
    local page = game.env.ClothFlipStatistics
    page.scripts.OnShow(page)
    return page
  end
  local function filled()
    local game = play()
    buy(game, WOOL, 10, 60)
    buy(game, SILK, 100, 190)
    craft(game, MAKE_BANDAGE, 50, 3.07)
    sell(game, BANDAGE, 50)
    return game, open(game)
  end

  it("says so when there is nothing yet", function()
    local page = open(play())
    assert.are.equal("Nothing yet. Buy with ClothFlip, and it shows here.", page.table.empty:GetText())
  end)

  it("opens with the material bought last, and shows the example's numbers", function()
    local _, page = filled()
    assert.are.equal("Silk Cloth", page.materials.label:GetText())
    assert.are.equal("Fri, 25 Dec 2026", page.when:GetText())
    assert.are.same({ "1g 90s 0c", "2g 0s 0c", "10s 0c", "2m 34s", "0c" }, { page.spent.value:GetText(),
      page.earned.value:GetText(), page.profit.value:GetText(), page.crafting.value:GetText(),
      page.stock.value:GetText() })
    assert.are.equal("3.07s each", page.crafting.detail:GetText())
    assert.are.same({ "Silk Cloth|100|1g 90s 0c|||||",
      "Heavy Silk Bandage|||50|2m 34s|50|2g 0s 0c|10s 0c" }, rows(page))
    assert.are.equal("icon:" .. SILK, page.table.lines[1].icon.picture.texture, "the game's own icon")
    assert.are.equal("icon:" .. BANDAGE, page.table.lines[2].icon.picture.texture)
  end)

  it("switches to all materials with a total, and remembers it", function()
    local game, page = filled()
    page.materials:Toggle()
    page.materials.rows[1]:Click()
    assert.are.equal("All materials", page.materials.label:GetText())
    local shown = rows(page)
    assert.are.equal("All materials||1g 96s 0c||2m 34s||2g 0s 0c|10s 0c", shown[#shown])
    assert.are.equal("all", game.db.statsMaterial)
  end)

  it("shows the history, newest first", function()
    local game, page = filled()
    page.modes.buttons.history:Click()
    local shown = rows(page)
    assert.are.equal(3, #shown)
    assert.truthy(shown[1]:find("|Sold|Heavy Silk Bandage|50||2g 0s 0c|10s 0c", 1, true))
    assert.truthy(shown[2]:find("|Made|Heavy Silk Bandage|50|2m 34s||", 1, true))
    assert.truthy(shown[3]:find("|Bought|Silk Cloth|100||-1g 90s 0c|", 1, true))
    assert.is_false(page.chart:IsShown())
    assert.is_not_nil(game)
  end)

  it("moves to earlier periods and back, not past today or the start", function()
    local game = play({ now = at(2026, 12, 23) })
    game.ns.RecordPurchase(SILK, 10, 1000)
    game.ns.RecordSale(SILK, 10, 1500)
    game.now = FRIDAY
    local page = open(game)
    assert.is_false(page.later.on)
    page.earlier:Click()
    page.earlier:Click()
    assert.are.equal("Wed, 23 Dec 2026", page.when:GetText())
    assert.is_false(page.earlier.on)
    page.later:Click()
    page.later:Click()
    assert.are.equal("Fri, 25 Dec 2026", page.when:GetText())
    assert.is_false(page.later.on)
    page.periods.buttons.week:Click()
    assert.are.equal("21 Dec to 27 Dec 2026", page.when:GetText())
    assert.are.equal("5s", page.chart.bars[3].amount:GetText(), "Wednesday's bar")
    page.periods.buttons.month:Click()
    assert.are.equal("December 2026", page.when:GetText())
    page.periods.buttons.all:Click()
    assert.are.equal("Since 23 Dec 2026", page.when:GetText())
  end)

  it("moves through a history longer than the page", function()
    local game = play()
    for i = 1, 40 do
      game.ns.RecordPurchase(SILK, i, 100)
    end
    local page = open(game)
    page.modes.buttons.history:Click()
    local fits = page.table.visible
    assert.are.equal(("1 to %d of 40"):format(fits), page.table.place:GetText())
    page.table.down:Click()
    assert.are.equal(tostring(40 - fits), page.table.lines[1][4]:GetText())
    for _ = 1, 5 do page.table.down:Click() end
    assert.is_false(page.table.down.on)
    assert.are.equal("1", page.table.lines[fits][4]:GetText())
  end)

  it("a right-click on a product takes what is left out, after asking", function()
    local game = play()
    game.ns.RecordPurchase(SILK, 10, 1000)
    local page = open(game)
    page.table.lines[1].frame:Click()
    assert.are.equal(10, game.ns.PiecesInStock(SILK))
    game.asked.OnAccept()
    assert.are.equal(0, game.ns.PiecesInStock(SILK))
  end)
end)
