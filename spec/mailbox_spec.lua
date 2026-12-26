-- What the whole mailbox holds (2.5): messages, gold and items added up, beside the Inbox.
local Game = require("support.game")

local SILK, WOOL = 4306, 2592

local function at(mail, options)
  options = options or {}
  local game = Game.new({ ah = false, db = options.db, names = { [SILK] = "Silk Cloth", [WOOL] = "Wool Cloth" } })
  game.mailTotal = options.total
  game:openMailbox(mail)
  return game
end

local function panel(game) return game.env.ClothFlipMailbox end

local function lines(game)
  local found = {}
  for _, row in ipairs(panel(game).rows) do
    if row:IsShown() then
      local money = row.money:GetText()
      table.insert(found, money ~= "" and money or row.count:GetText() .. " " .. row.name:GetText())
    end
  end
  return found
end

describe("Mailbox summary", function()
  it("adds up the gold and each item over every message", function()
    local mail = { { money = 10000 }, { money = 5000, items = { { WOOL, 7 } } } }
    for _ = 1, 11 do table.insert(mail, { items = { { SILK, 20 } } }) end
    local game = at(mail)
    assert.is_true(panel(game):IsShown())
    assert.are.equal("Mailbox  ·  13 messages", panel(game).title:GetText())
    assert.are.same({ "1g 50s 0c", "220 x Silk Cloth", "7 x Wool Cloth" }, lines(game))
    assert.are.equal("icon:" .. SILK, panel(game).rows[2].icon.picture:GetTexture())
    assert.are.equal(11, panel(game).rows[2].item.messages)
    assert.are.equal("", panel(game).note:GetText())
  end)

  it("counts several stacks in one message, and that message once", function()
    local game = at({ { items = { { SILK, 20 }, { SILK, 20 }, { SILK, 5 } } } })
    assert.are.equal("Mailbox  ·  1 message", panel(game).title:GetText())
    assert.are.same({ "45 x Silk Cloth" }, lines(game))
    assert.are.equal(1, panel(game).rows[1].item.messages)
  end)

  it("keeps items apart that share an id but not a name", function()
    local game = at({ { items = { { 1, 1, name = "Cape of the Bear" }, { 1, 1, name = "Cape of the Owl" } } } })
    assert.are.same({ "1 x Cape of the Bear", "1 x Cape of the Owl" }, lines(game))
  end)

  it("leaves out cash on delivery and says so", function()
    local game = at({ { cod = 30000, items = { { SILK, 20 } } }, { items = { { WOOL, 3 } } } })
    assert.are.same({ "3 x Wool Cloth" }, lines(game))
    assert.are.equal("Not counted: 1 message cash on delivery, 3g 0s 0c to pay.", panel(game).note:GetText())
  end)

  it("says when more messages wait on the server, and when there is nothing to take", function()
    local game = at({ {} }, { total = 13 })
    assert.are.same({}, lines(game))
    assert.are.equal("No gold or items to take.\n12 messages more to come once these are emptied.",
      panel(game).note:GetText())
  end)

  it("follows along as mail is taken, and hides when the mailbox is empty", function()
    local game = at({ { items = { { SILK, 20 } } }, { items = { { WOOL, 3 } } } })
    table.remove(game.mail, 1)
    game:fire("MAIL_INBOX_UPDATE")
    game:advance(0.2)
    assert.are.same({ "3 x Wool Cloth" }, lines(game))
    table.remove(game.mail, 1)
    game:fire("MAIL_INBOX_UPDATE")
    game:advance(0.2)
    assert.is_false(panel(game):IsShown())
  end)

  it("scrolls a long list, no further than its ends", function()
    local items = {}
    for id = 1, 14 do table.insert(items, { id, 100 - id, name = "Item " .. id }) end
    local game = at({ { items = items } })
    local p = panel(game)
    assert.are.equal(12, #lines(game))
    assert.are.equal("Lines 1-12 of 14, scroll for the rest.", p.note:GetText())
    for _ = 1, 5 do p.scripts.OnMouseWheel(p, -1) end
    assert.are.equal("97 x Item 3", lines(game)[1])
    assert.are.equal("86 x Item 14", lines(game)[12])
    for _ = 1, 5 do p.scripts.OnMouseWheel(p, 1) end
    assert.are.equal("99 x Item 1", lines(game)[1])
  end)

  it("moves beside an opened letter, and back", function()
    local game = at({ { money = 1 } })
    local env = game.env
    assert.are.equal(env.MailFrame, panel(game).points[1][2])
    env.OpenMailFrame.shown = true
    env.OpenMailFrame.scripts.OnShow(env.OpenMailFrame)
    assert.are.equal(env.OpenMailFrame, panel(game).points[1][2])
    env.OpenMailFrame:Hide()
    assert.are.equal(env.MailFrame, panel(game).points[1][2])
  end)

  it("stays where it is dragged until /cf mail reset", function()
    local game = at({ { money = 1 } })
    local p = panel(game)
    p.left, p.top = 516, 800
    p.scripts.OnDragStop(p)
    assert.are.same({ x = 500, y = -100 }, game.db.mailPlace)
    assert.are.same({ "TOPLEFT", game.env.MailFrame, "TOPLEFT", 500, -100 }, p.points[1])
    game:slash("mail reset")
    assert.is_nil(game.db.mailPlace)
    assert.are.equal("TOPRIGHT", p.points[1][3])
  end)

  it("can be switched off and on in its settings, or with /cf mail off and on", function()
    local game = at({ { items = { { SILK, 20 } } } })
    assert.is_true(game.db.mailSummary)
    game:slash("mail off")
    assert.is_false(panel(game):IsShown())
    game:fire("MAIL_INBOX_UPDATE")
    game:advance(0.2)
    assert.is_false(panel(game):IsShown())
    local toggle = game.env.ClothFlipMailOptions.toggle
    assert.is_false(toggle:GetChecked())
    toggle:SetChecked(true)
    toggle:Click()
    assert.is_true(panel(game):IsShown())
  end)

  it("stays off after a reload", function()
    local game = at({ { money = 1 } }, { db = { mailSummary = false } })
    assert.is_false(game.db.mailSummary)
    assert.is_nil(panel(game))
  end)
end)
