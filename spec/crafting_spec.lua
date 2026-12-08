-- The crafting time left (2.4): crafts left, time left and when it is done, beside the profession window.
local Game = require("support.game")

local BANDAGE = 7929 -- Heavy Silk Bandage, the recipe's spell

local function crafting(options)
  local game = Game.new({ ah = false, db = options and options.db, names = { [BANDAGE] = "Heavy Silk Bandage" } })
  game:openProfession()
  return game
end

local function panel(game) return game.env.ClothFlipCraftTimer end

describe("Crafting time left", function()
  it("after Create All shows the crafts left and the time they take, from the cast", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 10)
    game.casting = { game.now * 1000, (game.now + 3) * 1000 }
    game:fire("UNIT_SPELLCAST_START", "player", "guid", BANDAGE)
    assert.is_true(panel(game):IsShown())
    assert.are.equal("Heavy Silk Bandage", panel(game).title:GetText())
    -- the first cast's 3 s, then 9 more at 3 s plus a quarter second each
    assert.are.equal("10 left  ·  0:32", panel(game).left:GetText())
    assert.truthy(panel(game).done:GetText():match("^done about %d%d:%d%d$"))
  end)

  it("measures the real time per craft as it goes, and counts down", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 10)
    game:craft(BANDAGE, 3, 0.5)
    game:craft(BANDAGE, 3, 0.5)
    game:craft(BANDAGE, 3, 0.5)
    local left, seconds = game.ns.CraftingLeft()
    assert.are.equal(7, left)
    assert.are.equal(7 * 3.5 - 0.5, seconds)
    panel(game).scripts.OnUpdate(panel(game), 1) -- the panel redraws itself four times a second
    assert.are.equal("7 left  ·  0:24", panel(game).left:GetText())
  end)

  it("hides when the batch is done", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 2)
    game:craft(BANDAGE, 3)
    assert.is_true(panel(game):IsShown())
    game:craft(BANDAGE, 3)
    assert.is_false(panel(game):IsShown())
    assert.is_nil(game.ns.CraftingLeft())
  end)

  it("hides when the crafting is interrupted, as the game stops the rest", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 5)
    game:craft(BANDAGE, 3)
    game:fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", BANDAGE)
    assert.is_false(panel(game):IsShown())
  end)

  it("ignores other spells cast meanwhile", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 5)
    game:craft(BANDAGE, 3)
    game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 12345)
    game:fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 12345)
    assert.are.equal(4, (game.ns.CraftingLeft()))
  end)

  it("shows nothing for a single craft", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 1)
    game:craft(BANDAGE, 0) -- started, nothing to wait for
    assert.is_nil(game.env.ClothFlipCraftTimer)
  end)

  it("starts the next batch of the same recipe with the time it measured", function()
    local game = crafting()
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 3)
    game:craft(BANDAGE, 3, 1)
    game:craft(BANDAGE, 3, 1)
    game:craft(BANDAGE, 3, 1)
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 10)
    local _, seconds = game.ns.CraftingLeft()
    assert.are.equal(40, seconds)
  end)

  it("can be switched off and on in its settings, or with /cf craft off and on", function()
    local game = crafting()
    assert.is_true(game.db.craftTimer)
    game:slash("craft off")
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 10)
    game:craft(BANDAGE, 3)
    assert.is_nil(game.env.ClothFlipCraftTimer)
    assert.are.equal(9, (game.ns.CraftingLeft()), "it still counts, so switching on shows the right numbers")
    game.env.ClothFlipCraftOptions.toggle:SetChecked(true)
    game.env.ClothFlipCraftOptions.toggle:Click()
    assert.is_true(game.db.craftTimer)
    assert.is_true(panel(game):IsShown())
    assert.are.equal("9 left  ·  0:29", panel(game).left:GetText())
  end)

  it("stays hidden while the profession window is closed", function()
    local game = Game.new({ ah = false })
    game.env.C_TradeSkillUI.CraftRecipe(BANDAGE, 10)
    game:craft(BANDAGE, 3)
    assert.is_nil(game.env.ClothFlipCraftTimer)
    game:openProfession()
    assert.is_true(panel(game):IsShown())
  end)
end)
