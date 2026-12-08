-- The what's-new window (2.2): shown once after an update, with what changed since the version last seen.
local Game = require("support.game")

describe("What's new", function()
  it("has notes for the version in ClothFlip.toc, newest first", function()
    local ns = Game.new().ns
    assert.are.equal(ns.version, ns.CHANGES[1].version, "write what changed before raising the version")
    for i = 2, #ns.CHANGES do
      assert.is_true(ns.Newer(ns.CHANGES[i - 1].version, ns.CHANGES[i].version))
    end
  end)

  it("compares versions by number", function()
    local ns = Game.new().ns
    assert.is_true(ns.Newer("2.10.0", "2.9.1"))
    assert.is_true(ns.Newer("2.1", nil))
    assert.is_false(ns.Newer("2.1.0", "2.1"))
    assert.is_false(ns.Newer("1.9.0", "2.0.0"))
  end)

  it("shows what is new since the version last seen, once, after login", function()
    local game = Game.new({ db = { seenVersion = "1.9.0" } })
    local shown, expected = {}, {}
    for _, entry in ipairs(game.ns.ChangesSince("1.9.0")) do table.insert(shown, entry.version) end
    for _, entry in ipairs(game.ns.CHANGES) do
      if game.ns.Newer(entry.version, "1.9.0") then table.insert(expected, entry.version) end
    end
    assert.are.same(expected, shown)
    assert.are.equal("2.0.0", shown[#shown])
    local opened = {}
    game.ns.ShowChanges = function(entries) table.insert(opened, entries) end
    game:fire("PLAYER_LOGIN")
    game:advance(3.1)
    assert.are.equal(1, #opened)
    game.db.seenVersion = game.ns.version -- closing the window marks it seen
    game:fire("PLAYER_LOGIN")
    game:advance(3.1)
    assert.are.equal(1, #opened, "not again for the same version")
  end)

  it("shows only this version's notes the first time ClothFlip records a version", function()
    local ns = Game.new().ns
    local shown = ns.ChangesSince(nil)
    assert.are.equal(1, #shown)
    assert.are.equal(ns.version, shown[1].version)
  end)

  it("marks the version seen when the window is closed", function()
    local game = Game.new({ db = { seenVersion = "2.0.0" } })
    game.ns.ShowNewChanges()
    assert.are.equal("2.0.0", game.db.seenVersion)
    assert.is_true(game.env.ClothFlipChanges:IsShown())
    assert.are.equal("2.0.0", game.db.seenVersion, "not seen until the window is closed")
    game.env.ClothFlipChanges.ok:Click()
    assert.are.equal(game.ns.version, game.db.seenVersion)
    assert.is_false(game.env.ClothFlipChanges:IsShown())
  end)
end)
