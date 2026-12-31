-- One look for every window (2.7): windows are made of the parts in Components.lua and style nothing themselves;
-- and the windows still do what they did.
local Game = require("support.game")

local SILK, WOOL, BANDAGE = 4306, 2592, 6451
local NAMES = { [SILK] = "Silk Cloth", [WOOL] = "Wool Cloth", [BANDAGE] = "Heavy Silk Bandage", [7929] = "Bandage" }

local function plain(widget) return (widget:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

local function play(db)
  return Game.new({ names = NAMES, db = db, vendor = { [BANDAGE] = 400 },
    recipes = { [7929] = { item = BANDAGE, reagents = { { SILK, 2 } } } } })
end

describe("One look", function()
  local WINDOWS = { "UI", "Reagents", "Options", "SellOptions", "Crafting", "Mailbox", "Statistics", "Minimap",
    "Changes" }
  local OWN = { "ColorTexture", "SetTextColor", "SetVertexColor", "SetStatusBar", "SetBackdrop", "CreateTexture",
    "CreateFontString", "SetFont", "GameFont", "Template", "|cff" }

  for _, name in ipairs(WINDOWS) do
    it(name .. ".lua sets no colour, font or border of its own", function()
      local file = assert(io.open("ClothFlip/" .. name .. ".lua"))
      local code = file:read("*a"):gsub("%-%-[^\n]*", "")
        :gsub("ns%.Print(%b())", "")               -- chat messages are not windows
        :gsub('CreateFrame%("Frame"%)', "")        -- a frame that only listens to events
      file:close()
      for _, word in ipairs(OWN) do
        assert.is_nil(code:find(word, 1, true), name .. ".lua uses " .. word .. "; take it from Components.lua")
      end
      assert.is_nil(code:find("CreateFrame(", 1, true), name .. ".lua makes a frame; take it from Components.lua")
    end)
  end
end)

describe("The auction house panel", function()
  local function watching()
    local game = play({ item = SILK, target = 190 })
    game:press("search")
    return game, game.env.ClothFlipPanel
  end

  it("shows the item with its icon, the price, and Search or Stop", function()
    local game = play({ item = SILK, target = 190 })
    local panel = game.env.ClothFlipPanel
    assert.are.equal("Silk Cloth", panel.item:GetText())
    assert.are.equal("icon:" .. SILK, panel.item.icon.picture.texture)
    assert.are.equal("1s90c", panel.price:GetText())
    assert.are.equal("Search", panel.search:GetText())
    panel.search:Click()
    assert.are.equal("Stop", panel.search:GetText())
    assert.are.equal("waiting for a price under yours", panel.big.text:GetText())
  end)

  it("Buy is green only when a press buys, and a press of the grey button still answers", function()
    local game, panel = watching()
    assert.are.equal("off", panel.buy.look)
    panel.buy:Click()
    assert.are.equal("Nothing under your price right now. Watching…", panel.status:GetText())
    game:answerCommodity(SILK, { { quantity = 12, unitPrice = 185 } })
    game:fire("COMMODITY_PRICE_UPDATED", 185, 2220)
    assert.are.equal("go", panel.buy.look)
    assert.are.equal("Buy 12 · 22s 20c", panel.buy:GetText())
    assert.are.equal("BUY NOW  12 for 22s 20c", plain(panel.big.text))
    assert.are.same({ "1s 85c", "12 pieces", "12 for 22s 20c" },
      { plain(panel.listed.values[1]), plain(panel.listed.values[2]), plain(panel.listed.values[3]) })
    panel.buy:Click()
    assert.are.equal(1, #game:calls_of("ConfirmCommoditiesPurchase"))
    assert.are.equal("off", panel.buy.look, "grey while the purchase is on its way")
  end)

  it("takes a typed item and price, with Enter or with Search", function()
    local game = play()
    local panel = game.env.ClothFlipPanel
    game:type(panel.item, tostring(WOOL), "Enter")
    assert.are.equal(WOOL, game.db.item)
    game:type(panel.price, "65")
    panel.search:Click()
    assert.are.equal(65, game.db.target)
    assert.is_true(game.ns.Modern.Watching())
  end)

  it("takes a shift-clicked item only while the box has the cursor", function()
    local game = play()
    local panel = game.env.ClothFlipPanel
    game.env.HandleModifiedItemClick = nil
    local link = "|cffffffff|Hitem:" .. SILK .. "::|h[Silk Cloth]|h|r"
    game.env.ChatFrameUtil.InsertLink(link)
    assert.is_nil(game.db.item)
    panel.item:SetFocus()
    game.env.ChatFrameUtil.InsertLink(link)
    assert.are.equal(SILK, game.db.item)
    assert.is_false(panel.item:HasFocus())
    local options = game.env.ClothFlipOptions
    options.add:SetFocus()
    game.env.ChatFrameUtil.InsertLink("item:12345")
    assert.are.equal("item:12345", options.add:GetText())
    assert.are.equal(SILK, game.db.item)
  end)

  it("saves a timing while you type, and Escape puts the old one back", function()
    local game = play()
    local box, before = game.env.ClothFlipPanel.refresh, game.db.refreshMs
    game:type(box, "3000")
    assert.are.equal(3000, game.db.refreshMs)
    box.scripts.OnEscapePressed(box)
    assert.are.equal(before, game.db.refreshMs)
    assert.are.equal(tostring(before), box:GetText())
    game:type(box, "3000", "Tab")
    assert.are.equal(3000, game.db.refreshMs)
    game:type(box, "soon", "Enter")
    assert.are.equal(3000, game.db.refreshMs)
    assert.are.equal(1, #game:said("not a whole number"))
  end)

  it("stays where it was dragged", function()
    local game, panel = watching()
    panel.points = { { "TOP", nil, "CENTER", 5, 7 } }
    panel.scripts.OnDragStop(panel)
    assert.are.same({ "TOP", "CENTER", 5, 7 }, game.db.position)
  end)
end)

describe("The reagent windows", function()
  local LIST = { { item = WOOL }, { item = SILK, sell = 240 } }
  local function copy() return { { item = LIST[1].item }, { item = SILK, sell = 240 } } end

  it("the pick list shows icon, price and why, marks the one watched, and a click searches", function()
    local game = play({ reagents = copy(), item = SILK, target = 1 })
    game.env.ClothFlipPanel.reagents:Click()
    local picker = game.env.ClothFlipReagentPicker
    assert.is_true(picker:IsShown())
    local wool, silk = picker.rows[1], picker.rows[2]
    assert.are.same({ "Wool Cloth", "no price yet", "" },
      { wool.name:GetText(), wool.why:GetText(), wool.price:GetText() })
    assert.are.same({ "Silk Cloth", "sell 2s 40c", "1s 90c" },
      { silk.name:GetText(), silk.why:GetText(), silk.price:GetText() })
    assert.are.equal("icon:" .. SILK, silk.icon.picture.texture)
    assert.are.same({ false, true }, { wool.selected, silk.selected })
    silk:Click()
    assert.is_false(picker:IsShown())
    assert.are.equal(190, game.db.target)
    assert.is_true(game.ns.Modern.Watching())
    game.env.ClothFlipPanel.reagents:Click()
    picker.close:Click()
    assert.is_false(picker:IsShown())
  end)

  it("the settings save while you type; Escape or an unreadable text puts the old value back", function()
    local game = play({ reagents = copy() })
    local page = game.env.ClothFlipOptions
    page.scripts.OnShow(page)
    local silk = page.list.rows[2]
    assert.are.same({ "2s40c", "", "1s 90c" }, { silk.sell:GetText(), silk.buy:GetText(), plain(silk.suggested) })
    game:type(silk.buy, "1s50")
    assert.are.equal(150, game.db.reagents[2].buy)
    silk.buy.scripts.OnEscapePressed(silk.buy)
    assert.is_nil(game.db.reagents[2].buy)
    game:type(silk.sell, "lots", "Enter")
    assert.are.equal(240, game.db.reagents[2].sell)
    assert.are.equal("2s40c", silk.sell:GetText())
    game:type(page.profit, "0")
    assert.are.equal("2s 28c", plain(silk.suggested), "the suggestion follows the typing")
    page.profit.scripts.OnEscapePressed(page.profit)
    assert.are.equal(20, game.db.profit)
    assert.are.equal("1s 90c", plain(silk.suggested))
  end)

  it("a reagent is added and removed, and the starter list asks first", function()
    local game = play({ reagents = copy() })
    local page = game.env.ClothFlipOptions
    game:type(page.add, tostring(BANDAGE))
    page.add.button:Click()
    assert.are.equal(BANDAGE, game.db.reagents[3].item)
    assert.are.equal("", page.add:GetText())
    page.list.rows[1].remove:Click()
    assert.are.equal(SILK, game.db.reagents[1].item)
    assert.are.equal("Silk Cloth", page.list.rows[1].name:GetText())
    assert.is_false(page.list.rows[3]:IsShown())
    page.starter:Click()
    assert.are.equal(2, #game.db.reagents)
    game.asked.OnAccept()
    assert.are.equal(21, #game.db.reagents)
  end)
end)

describe("The other windows", function()
  it("the sell list switches Auto and Keep per item", function()
    local game = play()
    local page = game.env.ClothFlipSellOptions
    page.scripts.OnShow(page)
    local row = page.list.rows[1]
    assert.are.same({ "Heavy Silk Bandage", true, "0", "4s 0c" },
      { row.name:GetText(), row.auto:GetChecked(), row.keep:GetText(), row.price:GetText() })
    row.auto:SetChecked(false) -- the game flips the box, then tells it
    row.auto:Click()
    assert.is_false(game.db.sell[1].auto)
    game:type(row.keep, "20", "Enter")
    assert.are.equal(20, game.db.sell[1].keep)
    game:type(row.keep, "some", "Enter")
    assert.are.equal(20, game.db.sell[1].keep)
    row.remove:Click()
    assert.are.equal(0, #game.db.sell)
    assert.is_true(page.list.empty:IsShown())
  end)

  it("the crafting time shows the icon of what is made, and does without when it is not known", function()
    local game = play()
    game:openProfession()
    game.env.C_TradeSkillUI.CraftRecipe(7929, 5)
    local timer = game.env.ClothFlipCraftTimer
    assert.are.equal("icon:" .. BANDAGE, timer.icon.picture.texture)
    assert.is_true(timer.icon:IsShown())
    game:craft(7929, 3)
    assert.are.equal(1, timer.bar:GetValue())
    game.env.C_TradeSkillUI.CraftRecipe(1, 5)
    assert.is_false(timer.icon:IsShown())
  end)

  it("every page is in the settings under ClothFlip, and each command opens its own", function()
    local game = play()
    local pages, opened = {}, {}
    game.env.Settings = {
      RegisterCanvasLayoutCategory = function(p, menu) pages[menu] = p; return { ID = menu } end,
      RegisterCanvasLayoutSubcategory = function(parent, p, menu)
        pages[menu] = p
        return { ID = parent.ID .. "/" .. menu }
      end,
      RegisterAddOnCategory = function(c) opened.main = c.ID end,
      OpenToCategory = function(id) table.insert(opened, id) end,
    }
    game:load()
    for _, command in ipairs({ "reagents", "sell", "craft", "mail", "stats" }) do game:slash(command) end
    assert.are.same({ "ClothFlip", "ClothFlip/Selling", "ClothFlip/Crafting", "ClothFlip/Mailbox",
      "ClothFlip/Statistics", main = "ClothFlip" }, opened)
    assert.is_not_nil(pages.Statistics)
  end)

  it("a long list scrolls with the wheel or the bar", function()
    local game = play()
    local scroll = game.env.ClothFlipOptions.list.scroll
    scroll.scripts.OnScrollRangeChanged(scroll, 0, 300)
    assert.is_true(scroll.bar:IsShown())
    scroll.scripts.OnMouseWheel(scroll, -1)
    assert.are.equal(52, scroll.bar:GetValue())
    scroll.scripts.OnScrollRangeChanged(scroll, 0, 0)
    assert.is_false(scroll.bar:IsShown())
  end)
end)
