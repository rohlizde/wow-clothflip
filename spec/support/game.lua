-- A stand-in for the game, enough to load ClothFlip and drive it: a clock with timers, frames that take events,
-- the auction house (C_AuctionHouse) with listings you set, the chat, and the player's money.
-- Each Game.new() loads the addon afresh, in the .toc's order, into its own environment.
local Game = {}
Game.__index = Game

local ADDON = "ClothFlip"
local ROOT = (debug.getinfo(1, "S").source:match("^@(.*)spec/support/game%.lua$") or "./") .. ADDON .. "/"

local function tocFiles()
  local files = {}
  for line in io.lines(ROOT .. ADDON .. ".toc") do
    if line:match("%.lua%s*$") then table.insert(files, (line:gsub("%s+$", ""))) end
  end
  return files
end

-- A frame or texture: remembers text, shown state, scripts and events; any other method is accepted and does
-- nothing (returning another such object, for chained calls like CreateAnimationGroup():CreateAnimation()).
local function newWidget(game)
  local w = { text = "", shown = true, scripts = {}, events = {}, points = {}, width = 36, height = 36,
              desaturated = false, checked = false, regions = {}, kind = "Frame", atlas = false, texture = false,
              normal = false, pushed = false, highlight = false, disabled = false, alpha = 1, focus = false, value = 0 }
  local methods = {
    SetText = function(self, t) self.text = t == nil and "" or tostring(t) end,
    GetText = function(self) return self.text end,
    GetStringWidth = function(self) return #self.text * 6 end,
    HasFocus = function(self) return self.focus end,
    SetFocus = function(self)
      self.focus = true
      if self.scripts.OnEditFocusGained then self.scripts.OnEditFocusGained(self) end
    end,
    ClearFocus = function(self)
      if not self.focus then return end
      self.focus = false
      if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end
    end,
    SetValue = function(self, v)
      self.value = v
      if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
    end,
    GetValue = function(self) return self.value end,
    SetHeight = function(self, height) self.height = height end,
    IsShown = function(self) return self.shown end,
    IsVisible = function(self) return self.shown end,
    Show = function(self) self.shown = true end,
    Hide = function(self)
      local was = self.shown
      self.shown = false
      if was and self.scripts.OnHide then self.scripts.OnHide(self) end
    end,
    GetStringHeight = function() return 100 end,
    SetSize = function(self, width, height) self.width, self.height = width, height end,
    GetSize = function(self) return self.width, self.height end,
    SetPoint = function(self, ...) table.insert(self.points, { ... }) end,
    ClearAllPoints = function(self) self.points = {} end,
    SetDesaturated = function(self, v) self.desaturated = not not v end,
    SetTexture = function(self, t) self.texture = t end,
    SetChecked = function(self, v) self.checked = not not v end,
    GetChecked = function(self) return self.checked end,
    Enable = function(self) self.enabled = true end,
    Disable = function(self) self.enabled = false end,
    SetShown = function(self, v) self.shown = not not v end,
    SetScript = function(self, name, fn) self.scripts[name] = fn end,
    HookScript = function(self, name, fn)
      local before = self.scripts[name]
      self.scripts[name] = before and function(...) before(...); fn(...) end or fn
    end,
    GetLeft = function(self) return rawget(self, "left") end,
    GetRight = function(self) local l = rawget(self, "left"); return l and l + self.width end,
    GetTop = function(self) return rawget(self, "top") end,
    GetWidth = function(self) return self.width end,
    GetScript = function(self, name) return self.scripts[name] end,
    RegisterEvent = function(self, event)
      self.events[event] = true
      game.listeners[self] = true
    end,
    UnregisterEvent = function(self, event) self.events[event] = nil end,
    UnregisterAllEvents = function(self) self.events = {} end,
    GetPoint = function(self, i)
      local p = self.points[i or 1]
      if p then return unpack(p) end
      return "CENTER", nil, "CENTER", 0, 0
    end,
    GetNumPoints = function(self) return #self.points end,
    SetAllPoints = function(self) self.points = { { "ALL" } } end,
    GetRegions = function(self) return unpack(self.regions) end,
    CreateTexture = function(self, _, layer, _, sublevel)
      local t = newWidget(game)
      t.kind, t.layer, t.sublevel = "Texture", layer, sublevel
      table.insert(self.regions, t)
      return t
    end,
    CreateFontString = function(self)
      local f = newWidget(game)
      f.kind = "FontString"
      table.insert(self.regions, f)
      return f
    end,
    GetObjectType = function(self) return self.kind end,
    GetDrawLayer = function(self) return self.layer, self.sublevel end,
    SetAtlas = function(self, atlas) self.atlas = atlas end,
    GetAtlas = function(self) return self.atlas end,
    GetTexture = function(self) return self.texture end,
    GetTexCoord = function() return 0, 1, 0, 1 end,
    GetVertexColor = function() return 1, 1, 1, 1 end,
    GetBlendMode = function() return "BLEND" end,
    SetAlpha = function(self, a) self.alpha = a end,
    GetAlpha = function(self) return self.alpha end,
    SetNormalTexture = function(self, t) self.normal = self.normal or newWidget(game); self.normal.texture = t end,
    GetNormalTexture = function(self) return self.normal end,
    SetPushedTexture = function(self, t) self.pushed = self.pushed or newWidget(game); self.pushed.texture = t end,
    GetPushedTexture = function(self) return self.pushed end,
    SetHighlightTexture = function(self, t)
      if not self.highlight then
        self.highlight = newWidget(game)
        self.highlight.kind, self.highlight.layer = "Texture", "HIGHLIGHT"
        table.insert(self.regions, self.highlight) -- the game lists a button's state textures among its regions
      end
      self.highlight.texture = t
    end,
    GetHighlightTexture = function(self) return self.highlight end,
    SetDisabledTexture = function(self, t)
      self.disabled = self.disabled or newWidget(game)
      self.disabled.texture = t
    end,
    GetDisabledTexture = function(self) return self.disabled end,
    GetID = function() return 1 end,
    GetParent = function(self) return rawget(self, "parent") end,
    Click = function(self) if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end,
  }
  return setmetatable(w, {
    __index = function(_, key)
      if methods[key] then return methods[key] end
      return function() return newWidget(game) end
    end,
  })
end

function Game.new(options)
  options = options or {}
  local game = setmetatable({
    now = options.now or 100, timers = {}, listeners = {}, chat = {}, calls = {}, money = options.money or 1000000,
    ready = true, commodity = {}, items = {}, names = options.names or {}, db = options.db,
    bags = {}, vendor = options.vendor or {}, used = {}, recipes = options.recipes or {}, buyback = {},
  }, Game)
  local env = setmetatable({}, { __index = _G })
  env._G = env
  game.env = env

  env.GetTime = function() return game.now end
  env.time = function(parts) return parts and os.time(parts) or math.floor(game.now) end
  env.GetRealmName = function() return options.realm or "Testrealm" end
  env.UnitName = function() return "Tester" end
  env.CreateFont = function() return newWidget(game) end
  env.GetMoney = function() return game.money end
  env.C_Timer = { After = function(seconds, fn) table.insert(game.timers, { at = game.now + seconds, fn = fn }) end }
  env.CreateFrame = function(_, name, parent, template)
    local frame = newWidget(game)
    frame.parent = parent
    if template == "ItemButtonTemplate" then -- the game's item slot: an icon and a count of its own
      frame.icon, frame.Count, frame.template = newWidget(game), newWidget(game), template
    end
    if name then env[name] = frame end -- the game makes a named frame a global
    return frame
  end
  env.UIParent = newWidget(game)
  -- The minimap, 140 wide with its centre at 800, 700; game.cursor is where the mouse is.
  env.Minimap = newWidget(game)
  env.Minimap:SetSize(140, 140)
  env.Minimap.GetCenter = function() return 800, 700 end
  env.Minimap.GetHeight = function() return 140 end
  env.Minimap.GetEffectiveScale = function() return 1 end
  game.cursor = { 0, 0 }
  env.GetCursorPosition = function() return game.cursor[1], game.cursor[2] end
  env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) table.insert(game.chat, message) end }
  -- Runs fn after the named global function (or table's function), as the game does.
  env.hooksecurefunc = function(a, b, c)
    local owner, name, fn = env, a, b
    if type(a) == "table" then owner, name, fn = a, b, c end
    local original = owner[name]
    if type(original) ~= "function" then return end
    owner[name] = function(...)
      local results = { original(...) }
      fn(...)
      return unpack(results)
    end
  end
  env.PlaySound = function() end
  env.ChatFrameUtil = { InsertLink = function() end } -- what a shift-click on an item calls
  env.SOUNDKIT = { RAID_WARNING = 8959 }
  env.GetMoneyString = nil -- ns.Money falls back to plain text: "1g 2s 3c"
  env.SlashCmdList = {}
  env.StaticPopupDialogs = {}
  env.StaticPopup_Show = function(name) game.asked = env.StaticPopupDialogs[name] end -- game.asked.OnAccept(): Yes
  env.UIErrorsFrame = { AddMessage = function() end }
  env.C_AddOns = {
    GetAddOnMetadata = function(_, field)
      for line in io.lines(ROOT .. ADDON .. ".toc") do
        local value = line:match("^## " .. field .. ":%s*(.-)%s*$")
        if value then return value end
      end
    end,
  }
  env.C_Item = {
    GetItemNameByID = function(id) return game.names[id] end,
    GetItemInfo = function(id)
      return game.names[id], nil, nil, nil, nil, nil, nil, nil, nil, nil, game.vendor[id]
    end,
    GetItemInfoInstant = function(text) return tonumber(text) end,
    RequestLoadItemDataByID = function() end,
    GetItemIconByID = function(id) return "icon:" .. id end,
  }

  -- Bags 0 to 4; game.bags[bag][slot] = { item, count }. Using an item sells it only while a vendor's window is
  -- open; otherwise the item is used (game.used), which ClothFlip must never cause.
  env.NUM_BAG_SLOTS = 4
  env.MerchantFrame = newWidget(game)
  env.MerchantFrame.shown = false
  env.MerchantFrame.selectedTab = 1
  env.MerchantFrame_Update = function() end -- the game redraws the window on a tab switch
  if options.junkButton ~= false then
    -- The game's "sell all junk" pouch: a dark slot, the pouch picture (its Icon), a gold edge, a highlight.
    local junk = newWidget(game)
    junk:SetSize(37, 37)
    local slot = junk:CreateTexture(nil, "BACKGROUND")
    slot:SetAtlas("slot-dark")
    slot:SetPoint("TOPLEFT", junk, "TOPLEFT", -2, 2)
    slot:SetSize(41, 41)
    junk.Icon = junk:CreateTexture(nil, "ARTWORK")
    junk.Icon:SetTexture("pouch")
    junk.Icon:SetPoint("CENTER", junk, "CENTER", 0, 0)
    junk.Icon:SetSize(33, 33)
    local edge = junk:CreateTexture(nil, "OVERLAY", nil, 1)
    edge:SetAtlas("edge-gold")
    edge:SetAllPoints()
    junk:SetHighlightTexture("glow")
    env.MerchantSellAllJunkButton = junk
    env.MerchantRepairAllButton = newWidget(game)
    env.MerchantRepairAllButton.shown = false -- shown only at a vendor who repairs
  end
  env.GameTooltip = newWidget(game)
  -- The profession window and crafting: CraftRecipe(recipe, count) is what Create All calls; game.casting is the
  -- cast in progress, { startMs, endMs }, for UnitCastingInfo.
  env.date = os.date
  env.ProfessionsFrame = newWidget(game)
  env.ProfessionsFrame.shown = false
  env.C_TradeSkillUI = { CraftRecipe = function(...)
    table.insert(game.calls, { name = "CraftRecipe", at = game.now, args = { ... } })
  end,
  -- game.recipes[spell] = { item, makes, reagents = { { item, pieces } } }
  GetRecipeSchematic = function(spell)
    local r = game.recipes[spell]
    if not r then return { reagentSlotSchematics = {} } end
    local slots = {}
    for _, reagent in ipairs(r.reagents) do
      table.insert(slots, { reagentType = 1, quantityRequired = reagent[2], reagents = { { itemID = reagent[1] } } })
    end
    table.insert(slots, { reagentType = 0, quantityRequired = 1, reagents = { { itemID = 99999 } } }) -- optional
    return { outputItemID = r.item, quantityMin = r.makes or 1, quantityMax = r.makes or 1,
             reagentSlotSchematics = slots }
  end }
  -- What the vendor bought and still has: { item, count, price for all }.
  env.C_MerchantFrame = { GetBuybackItemID = function(i) return game.buyback[i] and game.buyback[i][1] end }
  env.GetBuybackItemInfo = function(i)
    local b = game.buyback[i]
    if b then return game.names[b[1]], "icon", b[3], b[2] end
  end
  env.BuybackItem = function(i)
    if game.bagsFull then return end
    local b = game.buyback[i]
    env.C_Timer.After(0.1, function() -- the server answers a moment later
      game:put(4, 16, b[1], b[2])
      game.money = game.money - b[3]
      game:fire("BAG_UPDATE_DELAYED")
    end)
  end
  env.C_Spell = { GetSpellName = function(id) return game.names[id] end }
  env.UnitCastingInfo = function()
    local c = game.casting
    if c then return "cast", "", "", c[1], c[2] end
  end
  env.C_Container = {
    GetContainerNumSlots = function(bag) return game.bags[bag] and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot)
      local s = game.bags[bag] and game.bags[bag][slot]
      if not s then return nil end
      return { itemID = s.item, stackCount = s.count, isLocked = false, hasNoValue = (game.vendor[s.item] or 0) == 0 }
    end,
    UseContainerItem = function(bag, slot)
      local s = game.bags[bag] and game.bags[bag][slot]
      if not s then return end
      if env.MerchantFrame.shown then
        if (game.vendor[s.item] or 0) == 0 then return end -- the vendor refuses it
        game.money = game.money + s.count * game.vendor[s.item]
        table.insert(game.buyback, { s.item, s.count, s.count * game.vendor[s.item] })
        game.bags[bag][slot] = nil
        table.insert(game.calls, { name = "sold", at = game.now, args = { s.item, s.count } })
      else
        table.insert(game.used, s.item)
      end
    end,
  }

  -- The mailbox: game.mail[i] = { money, cod, items = { { id, count, name, quality } } }; game.mailTotal when the
  -- server holds more messages than it lists.
  game.mail = {}
  env.MailFrame, env.InboxFrame, env.OpenMailFrame = newWidget(game), newWidget(game), newWidget(game)
  env.UIParent.width = 1600
  env.MailFrame.left, env.MailFrame.top, env.MailFrame.width = 16, 900, 338
  env.OpenMailFrame.shown = false
  env.GetInboxNumItems = function() return #game.mail, game.mailTotal or #game.mail end
  env.GetInboxHeaderInfo = function(i)
    local m = game.mail[i]
    local items = m.items and #m.items or 0
    return nil, "stationery", "sender", "subject", m.money or 0, m.cod or 0, 30, items > 0 and items or nil
  end
  env.GetInboxItem = function(i, slot)
    local item = (game.mail[i].items or {})[slot]
    if item then return item.name or game.names[item[1]], item[1], "icon:" .. item[1], item[2], item.quality or 1 end
  end
  env.GetInboxItemLink = function(i, slot)
    local item = (game.mail[i].items or {})[slot]
    return item and "item:" .. item[1]
  end

  local function call(name)
    return function(...)
      table.insert(game.calls, { name = name, at = game.now, args = { ... } })
    end
  end
  env.C_AuctionHouse = {
    IsThrottledMessageSystemReady = function() return game.ready end,
    MakeItemKey = function(id) return { itemID = id } end,
    SendSearchQuery = call("SendSearchQuery"),
    StartCommoditiesPurchase = call("StartCommoditiesPurchase"),
    ConfirmCommoditiesPurchase = call("ConfirmCommoditiesPurchase"),
    CancelCommoditiesPurchase = call("CancelCommoditiesPurchase"),
    PlaceBid = call("PlaceBid"),
    GetNumCommoditySearchResults = function() return #game.commodity end,
    GetCommoditySearchResultInfo = function(_, i) return game.commodity[i] end,
    GetNumItemSearchResults = function() return #game.items end,
    GetItemSearchResultInfo = function(_, i) return game.items[i] end,
  }

  game:load()
  if options.ah ~= false then game:fire("AUCTION_HOUSE_SHOW") end
  return game
end

-- Load the addon, or load it again as /reload does.
function Game:load()
  self.ns, self.listeners = {}, {}
  for _, file in ipairs(tocFiles()) do
    local chunk = assert(loadfile(ROOT .. file))
    setfenv(chunk, self.env)
    chunk(ADDON, self.ns)
  end
  self.env.ClothFlipDB = self.db
  self:fire("ADDON_LOADED", ADDON)
  self.db = self.env.ClothFlipDB
end

function Game:fire(event, ...)
  local listeners = {}
  for frame in pairs(self.listeners) do
    if frame.events[event] and frame.scripts.OnEvent then table.insert(listeners, frame) end
  end
  for _, frame in ipairs(listeners) do frame.scripts.OnEvent(frame, event, ...) end
end

-- Move the clock on, running every timer that comes due, in time order.
function Game:advance(seconds)
  local stop = self.now + seconds
  while true do
    local soonest
    for i, timer in ipairs(self.timers) do
      if timer.at <= stop and (not soonest or timer.at < self.timers[soonest].at) then soonest = i end
    end
    if not soonest then break end
    local timer = table.remove(self.timers, soonest)
    self.now = math.max(self.now, timer.at)
    timer.fn()
  end
  self.now = stop
end

-- What the auction house lists now. commodity rows: { quantity, unitPrice, mine }; item rows: { auctionID,
-- quantity, buyout, mine }.
function Game:listCommodity(itemId, rows)
  self.commodity = {}
  for _, r in ipairs(rows) do
    table.insert(self.commodity, { itemID = itemId, quantity = r.quantity, unitPrice = r.unitPrice,
                                   containsOwnerItem = r.mine or false })
  end
end

function Game:listItems(rows)
  self.items = {}
  for _, r in ipairs(rows) do
    table.insert(self.items, { auctionID = r.auctionID, quantity = r.quantity, buyoutAmount = r.buyout,
                               containsOwnerItem = r.mine or false })
  end
end

-- The search answers: the commodity list, or the item list, for that item.
function Game:answerCommodity(itemId, rows)
  self:listCommodity(itemId, rows)
  self:fire("COMMODITY_SEARCH_RESULTS_UPDATED", itemId)
end

function Game:answerItems(itemId, rows)
  self:listItems(rows)
  self:fire("ITEM_SEARCH_RESULTS_UPDATED", { itemID = itemId })
end

function Game:calls_of(name)
  local found = {}
  for _, c in ipairs(self.calls) do
    if c.name == name then table.insert(found, c) end
  end
  return found
end

function Game:said(pattern)
  local found = {}
  for _, line in ipairs(self.chat) do
    if line:find(pattern) then table.insert(found, line) end
  end
  return found
end

function Game:put(bag, slot, item, count)
  self.bags[bag] = self.bags[bag] or {}
  self.bags[bag][slot] = { item = item, count = count }
end

function Game:openVendor()
  self.env.MerchantFrame.shown = true
  self:fire("MERCHANT_SHOW")
end

-- 1: the vendor's goods; 2: Buyback.
function Game:merchantTab(tab)
  self.env.MerchantFrame.selectedTab = tab
  self.env.MerchantFrame_Update()
end

function Game:closeVendor()
  self.env.MerchantFrame.shown = false
  self:fire("MERCHANT_CLOSED")
end

function Game:openMailbox(mail)
  self.mail = mail
  self:fire("MAIL_SHOW")
  self:fire("MAIL_INBOX_UPDATE")
  self:advance(0.2)
end

function Game:openProfession()
  self.env.ProfessionsFrame.shown = true
  self:fire("TRADE_SKILL_SHOW")
end

-- One craft of spell that takes `cast` seconds: it starts, runs, and succeeds `pause` seconds later.
function Game:craft(spell, cast, pause)
  self.casting = { self.now * 1000, (self.now + cast) * 1000 }
  self:fire("UNIT_SPELLCAST_START", "player", "guid", spell)
  self:advance(cast)
  self.casting = nil
  self:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", spell)
  self:advance(pause or 0)
end

-- Type into a box as a player does: click it, type; key: "Enter", "Escape", "Tab", or nil to stay in the box.
function Game:type(box, text, key) -- luacheck: ignore 212/self
  box:SetFocus()
  box:SetText(text)
  if box.scripts.OnTextChanged then box.scripts.OnTextChanged(box, true) end
  if key then box.scripts["On" .. key .. "Pressed"](box) end
end

function Game:slash(text)
  self.env.SlashCmdList.CLOTHFLIP(text)
end

function Game:press(which)
  if which == "search" then self.env.ClothFlip_Scan() else self.env.ClothFlip_BuyNext() end
end

return Game
