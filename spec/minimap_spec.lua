-- The button on the minimap and its menu (2.8), and the statistics that keep to their columns.
local Game = require("support.game")

local SILK, BANDAGE = 4306, 6451
local NAMES = { [SILK] = "Silk Cloth", [BANDAGE] = "Heavy Silk Bandage" }

local function play(db)
  return Game.new({ names = NAMES, db = db, vendor = { [BANDAGE] = 400 }, ah = false,
    now = os.time({ year = 2026, month = 12, day = 31, hour = 12 }) })
end

local function plain(text) return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

describe("The minimap button", function()
  local function labels(menu)
    local found = {}
    for i, row in ipairs(menu.rows) do found[i] = row.text:GetText() end
    return found
  end

  it("is on the minimap after login, named so that button collectors find it", function()
    local game = play()
    local button = game.env.ClothFlipMinimapButton
    assert.is_true(button:IsShown())
    assert.are.equal(game.env.Minimap, button:GetParent())
    assert.are.equal("Interface\\Icons\\INV_Fabric_Silk_02", button.icon.texture)
    assert.is_nil(game.env.ClothFlipMenu, "the menu is made at the first click")
  end)

  it("a click opens the menu, a second click or a click elsewhere closes it", function()
    local game = play()
    local button = game.env.ClothFlipMinimapButton
    button:Click()
    local menu = game.env.ClothFlipMenu
    assert.is_true(menu:IsShown())
    assert.are.same({ "Statistics", "Reagents and prices", "Selling to vendors", "Crafting time", "Mailbox",
      "What's new", "Hide this button" }, labels(menu))
    button:Click()
    assert.is_false(menu:IsShown())

    button:Click()
    local over = { menu = true, button = false }
    menu.IsMouseOver = function() return over.menu end
    button.IsMouseOver = function() return over.button end
    game:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert.is_true(menu:IsShown(), "a press on the menu itself")
    over.menu, over.button = false, true
    game:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert.is_true(menu:IsShown(), "a press on the button: its click closes the menu")
    over.button = false
    game:fire("GLOBAL_MOUSE_DOWN", "LeftButton")
    assert.is_false(menu:IsShown())
  end)

  it("each line of the menu opens its page and closes the menu", function()
    local game = play()
    local opened = {}
    game.env.Settings = {
      RegisterCanvasLayoutCategory = function(_, menu) return { ID = menu } end,
      RegisterCanvasLayoutSubcategory = function(parent, _, menu) return { ID = parent.ID .. "/" .. menu } end,
      RegisterAddOnCategory = function() end,
      OpenToCategory = function(id) table.insert(opened, id) end,
    }
    game:load()
    local button = game.env.ClothFlipMinimapButton
    for i = 1, 5 do
      button:Click()
      game.env.ClothFlipMenu.rows[i]:Click()
      assert.is_false(game.env.ClothFlipMenu:IsShown())
    end
    assert.are.same({ "ClothFlip/Statistics", "ClothFlip", "ClothFlip/Selling", "ClothFlip/Crafting",
      "ClothFlip/Mailbox" }, opened)
    button:Click()
    game.env.ClothFlipMenu.rows[6]:Click()
    assert.is_true(game.env.ClothFlipChanges:IsShown())
  end)

  it("hides from the menu or with /cf minimap, comes back, and stays hidden over a reload", function()
    local game = play()
    local button = game.env.ClothFlipMinimapButton
    button:Click()
    game.env.ClothFlipMenu.rows[7]:Click()
    assert.is_false(button:IsShown())
    assert.is_false(game.db.minimap)
    assert.are.equal(1, #game:said("minimap button hidden. /cf minimap shows it again."))
    game:slash("minimap")
    assert.is_true(button:IsShown())
    game:slash("minimap off")
    assert.is_false(button:IsShown())
    game.env.ClothFlipMinimapButton = nil
    game:load()
    assert.is_nil(game.env.ClothFlipMinimapButton, "not made while it is switched off")
    assert.are.equal(2, #game:said("minimap button hidden"), "and nothing said at login")
    game:slash("minimap on")
    assert.is_true(game.env.ClothFlipMinimapButton:IsShown())
  end)

  it("a drag moves it along the edge of the minimap, and the place is kept", function()
    local game = play()
    local button = game.env.ClothFlipMinimapButton
    assert.are.equal(205, game.db.minimapAngle)
    button.scripts.OnDragStart(button)
    game.cursor = { 800, 900 } -- straight above the minimap's centre
    button.scripts.OnUpdate(button)
    button.scripts.OnDragStop(button)
    assert.are.equal(90, game.db.minimapAngle)
    local point, to, _, x, y = button:GetPoint()
    assert.are.same({ "CENTER", game.env.Minimap, 0, 75 }, { point, to, math.floor(x + 0.5), y })
    assert.is_nil(button.scripts.OnUpdate)

    button.parent = game.env.UIParent -- another addon has gathered the button
    button.scripts.OnDragStart(button)
    assert.is_nil(button.scripts.OnUpdate)
    button.scripts.OnDragStop(button)
    assert.are.equal(90, game.db.minimapAngle)
  end)
end)

describe("Money that keeps to its room", function()
  it("is whole silver from 1 gold and whole gold from 1000 gold", function()
    local UI = play().ns.UI
    assert.are.same({ 0, 9999, 10000, 651100, 1234600, 9999900, 10000000, 12350000, -651100, -99 },
      { UI.Round(0), UI.Round(9999), UI.Round(10049), UI.Round(651056), UI.Round(1234567), UI.Round(9999949),
        UI.Round(9999950), UI.Round(12345678), UI.Round(-651056), UI.Round(-99) })
  end)

  it("uses the game's coins, which leave out a part that is zero", function()
    local game = play()
    game.env.GetMoneyString = function(copper) -- as the game writes it, with letters for the coins
      local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
      local parts = {}
      if g > 0 then table.insert(parts, g .. "g") end
      if s > 0 then table.insert(parts, s .. "s") end
      if c > 0 or #parts == 0 then table.insert(parts, c .. "c") end
      return table.concat(parts, " ")
    end
    local UI = game.ns.UI
    assert.are.same({ "65g 11s", "34s 55c", "1235g", "-10g 26s", "65g 10s 56c" },
      { UI.RoundMoney(651056), UI.RoundMoney(3455), UI.RoundMoney(12345678), plain(UI.RoundMoney(-102612)),
        UI.Money(651056) })
  end)

  it("is as short above a bar of the chart", function()
    local UI = play().ns.UI
    assert.are.same({ "16g 48s", "2g 31s", "1235g", "-8s 80c", "0c" },
      { UI.ShortMoney(164806), UI.ShortMoney(23093), UI.ShortMoney(12345678), UI.ShortMoney(-880),
        UI.ShortMoney(0) })
  end)
end)

describe("Statistics: the columns", function()
  local function page(game)
    local p = game.env.ClothFlipStatistics
    p.scripts.OnShow(p)
    return p
  end
  -- 369 Silk Cloth for 65g 10s 56c; 2787 bandages sold for 111g 48s.
  local function day()
    local game = play()
    game.ns.RecordPurchase(SILK, 369, 651056)
    game.ns.RecordSale(SILK, 100, 1114800)
    return game, page(game)
  end

  it("no column starts before the one to its left ends", function()
    local _, p = day()
    for _, mode in ipairs({ "summary", "history" }) do
      p.modes.buttons[mode]:Click()
      local columns = p.table.columns
      for i = 2, #columns do
        local c, before = columns[i], columns[i - 1]
        local ends = before[3] == "RIGHT" and before[2] or before[2] + assert(before[4], "a LEFT column needs room")
        -- A count has at least 36 of room, an amount at least 58 ("999g 99s" in the small font).
        local needs = (c[1] == "Bought" or c[1] == "Made" or c[1] == "Sold" or c[1] == "Pieces") and 36 or 58
        if c[3] == "RIGHT" then
          assert.is_true(c[2] - ends >= needs, mode .. ": " .. c[1] .. " has " .. (c[2] - ends))
        else
          assert.is_true(c[2] >= ends, mode .. ": " .. c[1] .. " starts inside " .. before[1])
        end
      end
      assert.is_true(columns[#columns][2] <= 600)
    end
  end)

  it("shows money rounded, and in full in the tooltips", function()
    local game, p = day()
    assert.are.same({ "65g 11s 0c", "111g 48s 0c", "93g 84s 0c" },
      { p.spent.value:GetText(), p.earned.value:GetText(), p.profit.value:GetText() })
    assert.are.equal("65g 10s 56c", p.spent.tip)
    assert.is_nil(rawget(p.earned, "tip"), "nothing was rounded away")
    local row = p.table.lines[1].row
    assert.are.equal("65g 11s 0c", row.cells[3])
    assert.are.same({ "Silk Cloth", "Spent: 65g 10s 56c", "Not sold yet: 269" }, { row.tip[1], row.tip[2], row.tip[3] })
    p.modes.buttons.history:Click()
    local bought = p.table.lines[2].row
    assert.are.equal("-65g 11s 0c", plain(bought.cells[6]))
    assert.are.same({ "Silk Cloth", "Tester", "Money: -65g 10s 56c" }, -- the item, who bought it, the full amount
      { bought.tip[1], bought.tip[2], plain(bought.tip[3]) })
    assert.is_not_nil(game)
  end)
end)
