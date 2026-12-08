-- Selling to vendors (2.3): the sell list, Auto and Keep, the button, and never using an item by mistake.
local Game = require("support.game")

local BANDAGE, SILK, LINEN = 6451, 4306, 2589

local function shop(options)
  local game = Game.new({ ah = false, db = options and options.db,
    names = { [BANDAGE] = "Heavy Silk Bandage", [SILK] = "Silk Cloth", [LINEN] = "Linen Cloth" },
    vendor = { [BANDAGE] = 100, [SILK] = 38, [LINEN] = 13 } })
  return game
end

describe("Selling to vendors", function()
  it("starts with Heavy Silk Bandage on the list, sold on its own", function()
    local game = shop()
    assert.are.same({ { item = BANDAGE, auto = true, keep = 0 } }, game.db.sell)
  end)

  it("sells the Auto items on their own when a vendor's window opens, and nothing else", function()
    local game = shop()
    game:put(0, 1, BANDAGE, 20)
    game:put(0, 2, BANDAGE, 7)
    game:put(1, 1, SILK, 10)
    local before = game.money
    game:openVendor()
    game:advance(2)
    assert.are.equal(2, #game:calls_of("sold"))
    assert.are.equal(before + 27 * 100, game.money)
    assert.are.equal(SILK, game.bags[1][1].item, "silk is not on the list")
    assert.are.equal(1, #game:said("sold 2 stack"))
  end)

  it("the button sells every listed item, Auto or not, and keeps what Keep says", function()
    local game = shop({ db = { sell = { { item = SILK, auto = false, keep = 5 }, { item = LINEN, auto = false } } } })
    game:put(0, 1, SILK, 5)
    game:put(0, 2, SILK, 20)
    game:put(0, 3, LINEN, 4)
    game:openVendor()
    game:advance(1)
    assert.are.equal(0, #game:calls_of("sold"), "nothing is Auto")
    game.env.ClothFlipSellButton.scripts.OnClick(game.env.ClothFlipSellButton, "LeftButton")
    game:advance(2)
    assert.are.equal(5, game.bags[0][1].count, "5 silk kept")
    assert.is_nil(game.bags[0][2])
    assert.is_nil(game.bags[0][3])
  end)

  it("stops the moment the vendor's window closes, and never uses an item", function()
    local game = shop()
    for slot = 1, 6 do game:put(0, slot, BANDAGE, 20) end
    game:openVendor()
    game:advance(0.55) -- a couple sold
    game:closeVendor()
    game:advance(3)
    assert.are.same({}, game.used, "a bandage used on you instead of sold")
    local sold = #game:calls_of("sold")
    assert.is_true(sold > 0 and sold < 6)
    assert.are.equal(1, #game:said("window closed"))
  end)

  it("leaves a stack alone when it changed between planning and selling", function()
    local game = shop({ db = { sell = { { item = SILK, auto = false } } } })
    game:put(0, 1, SILK, 10)
    game:put(0, 2, SILK, 10)
    game:openVendor()
    game.ns.SellNow(false)
    game:put(0, 2, LINEN, 3) -- moved: another item is in that slot now
    game:advance(2)
    assert.are.equal(1, #game:calls_of("sold"))
    assert.are.equal(LINEN, game.bags[0][2].item)
  end)

  it("is a square button left of the game's junk pouch, its size, showing the stacks it would sell", function()
    local game = shop()
    game:put(0, 1, BANDAGE, 20)
    game:put(0, 2, BANDAGE, 7)
    game.db.sell[1].auto = false
    game:openVendor()
    local button, junk = game.env.ClothFlipSellButton, game.env.MerchantSellAllJunkButton
    assert.are.same({ 37, 37 }, { button:GetSize() })
    assert.are.same({ "RIGHT", junk, "LEFT", -8, 0 }, button.points[1])
    assert.are.equal("27", button.count.text, "pieces, not stacks: a crafted stack grows")
    assert.are.equal("icon:" .. BANDAGE, button.icon.texture, "one kind: its own icon")
    game:put(1, 1, SILK, 4)
    game.db.sell[2] = { item = SILK, auto = false, keep = 0 }
    game.ns.RefreshSellButton()
    assert.are.equal("31", button.count.text)
    assert.are.equal("Interface\\Icons\\INV_Fabric_Silk_02", button.icon.texture, "several kinds: the silk icon")
    game.db.sell[2] = nil
    assert.is_false(button.icon.desaturated)
    assert.are.equal("Interface\\MoneyFrame\\UI-GoldIcon", button.coin.texture, "a gold coin says: selling")
    button.scripts.OnClick(button, "LeftButton")
    game:advance(2)
    game.ns.RefreshSellButton()
    assert.are.equal("", button.count.text)
    assert.is_true(button.icon.desaturated, "grey when there is nothing to sell")
    assert.is_true(button.coin.desaturated)
    assert.are.equal(1, button.icon:GetAlpha(), "grey like the pouch, not faded: the icon's raised edge stays")
  end)

  it("wears the junk pouch's own frame, with its own picture in place of the pouch", function()
    local game = shop()
    game:put(0, 1, BANDAGE, 11)
    game:openVendor()
    local button = game.env.ClothFlipSellButton
    local atlases, pictures = {}, {}
    for _, region in ipairs(button.regions) do
      if region.kind == "Texture" then
        if region.atlas then table.insert(atlases, region.atlas .. "@" .. tostring(region.layer)) end
        if region.texture then table.insert(pictures, region.texture) end
      end
    end
    assert.are.same({ "slot-dark@BACKGROUND", "edge-gold@OVERLAY" }, atlases, "the pouch's slot and edge")
    for _, t in ipairs(pictures) do assert.are_not.equal("pouch", t, "not the pouch picture") end
    assert.are.equal("glow", button.highlight.texture)
    for _, region in ipairs(button.regions) do
      assert.is_false(region.texture == "glow" and region ~= button.highlight, "the hover glow only on hover")
    end
    assert.are.same({ "CENTER", button, "CENTER", 0, 0 }, button.icon.points[1], "our picture where the pouch's is")
    assert.are.same({ 33, 33 }, { button.icon:GetSize() })
    assert.are.equal("11", button.count.text)
  end)

  it("uses the game's item slot on a vendor window without the pouch", function()
    local game = Game.new({ ah = false, junkButton = false })
    game:openVendor()
    assert.are.equal("ItemButtonTemplate", game.env.ClothFlipSellButton.template)
  end)

  it("/cf look says what the pouch is made of", function()
    local game = shop()
    game:slash("look")
    assert.are.equal(1, #game:said("edge%-gold OVERLAY"))
  end)

  it("hides on the Buyback tab and comes back on the vendor's tab", function()
    local game = shop()
    game:openVendor()
    local button = game.env.ClothFlipSellButton
    assert.is_true(button:IsShown())
    game:merchantTab(2)
    assert.is_false(button:IsShown())
    game:merchantTab(1)
    assert.is_true(button:IsShown())
    game:merchantTab(2)
    game:closeVendor()
    game:openVendor() -- the game opens the vendor on its own tab
    game:merchantTab(1)
    assert.is_true(button:IsShown())
  end)

  it("moves left of the repair buttons at a vendor who repairs", function()
    local game = shop()
    game.env.MerchantRepairAllButton.shown = true
    game:openVendor()
    game:advance(0.01)
    local point = game.env.ClothFlipSellButton.points[1]
    assert.are.same({ "RIGHT", game.env.MerchantRepairAllButton, "LEFT" }, { point[1], point[2], point[3] })
  end)

  it("sits beside the vendor's window on a client without the junk pouch", function()
    local game = Game.new({ ah = false, junkButton = false })
    game:openVendor()
    local point = game.env.ClothFlipSellButton.points[1]
    assert.are.same({ "TOPLEFT", game.env.MerchantFrame, "TOPRIGHT" }, { point[1], point[2], point[3] })
  end)

  it("shortens big numbers to fit the icon", function()
    local ns = shop().ns
    assert.are.same({ "999", "1k", "1.2k", "12.5k" },
      { ns.ShortCount(999), ns.ShortCount(1000), ns.ShortCount(1234), ns.ShortCount(12500) })
  end)

  it("will not sell without a vendor's window", function()
    local game = shop()
    game:put(0, 1, BANDAGE, 20)
    game:slash("sell now")
    game:advance(2)
    assert.are.same({}, game.used)
    assert.are.equal(1, #game:said("open a vendor"))
  end)

  it("edits the list: add once, Auto, Keep refused unless a whole number, remove", function()
    local game = shop()
    local ns = game.ns
    assert.is_true(ns.AddSellItem(tostring(SILK)))
    assert.is_false(ns.AddSellItem("item:" .. SILK))
    ns.SetSellAuto(2, true)
    assert.is_true(game.db.sell[2].auto)
    assert.is_false(ns.SetSellKeep(2, "ten"))
    assert.is_true(ns.SetSellKeep(2, "10"))
    assert.are.equal(10, game.db.sell[2].keep)
    ns.RemoveSellItem(2)
    assert.are.equal(1, #game.db.sell)
  end)
end)
