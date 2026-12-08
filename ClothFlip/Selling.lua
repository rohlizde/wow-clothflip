-- Selling at a vendor: a sell list of items (what you procured or made), each sold by the button beside the vendor's
-- window, or on its own when the vendor opens (Auto). Keep holds back that many pieces. The list is edited in the
-- settings (Esc > Options > AddOns > ClothFlip > Selling, or /cf sell).
--
-- Safety: the game sells an item from your bags only while a vendor's window is open; without one, the same action
-- uses the item (a bandage would be used on you). So every single sale checks that the vendor's window is still open
-- and that the bag slot still holds what was planned, and selling stops the moment the window closes.
local _, ns = ...

local GetItemInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
local STEP = 0.2 -- seconds between two sales; the game drops sales that come too fast

-- Heavy Silk Bandage, sold on its own: the example the owner asked for.
local STARTER = { 6451 }

local merchantOpen, selling, button = false, nil, nil

function ns.SellDefaults()
  if not ClothFlipDB.sell then
    ClothFlipDB.sell = {}
    for _, id in ipairs(STARTER) do table.insert(ClothFlipDB.sell, { item = id, auto = true, keep = 0 }) end
  end
  for _, entry in ipairs(ClothFlipDB.sell) do
    if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(entry.item) end
  end
end

-- What the vendor pays for one piece, or nil while the game has not loaded the item.
function ns.VendorPrice(id)
  local price = select(11, GetItemInfo(id))
  return type(price) == "number" and price or nil
end

local function container()
  return C_Container or {}
end

local function slotInfo(bag, slot)
  local api = container()
  if api.GetContainerItemInfo then
    local info = api.GetContainerItemInfo(bag, slot)
    if not info then return nil end
    return { item = info.itemID, count = info.stackCount, locked = info.isLocked, noValue = info.hasNoValue }
  end
  local _, count, locked, _, _, _, _, _, noValue, item = _G.GetContainerItemInfo(bag, slot)
  return item and { item = item, count = count, locked = locked, noValue = noValue } or nil
end

local function bagStacks()
  local stacks = {}
  local numSlots = container().GetContainerNumSlots or _G.GetContainerNumSlots
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (numSlots(bag) or 0) do
      local info = slotInfo(bag, slot)
      if info then
        table.insert(stacks, { bag = bag, slot = slot, item = info.item, count = info.count,
                               noValue = info.noValue or ns.VendorPrice(info.item) == 0 })
      end
    end
  end
  return stacks
end

function ns.SellRules(autoOnly)
  local rules = {}
  for _, entry in ipairs(ClothFlipDB.sell) do
    if not autoOnly or entry.auto then rules[entry.item] = { keep = entry.keep or 0 } end
  end
  return rules
end

-- What would be sold now: the stacks, and what the vendor pays for them in all.
function ns.SellingNow(autoOnly)
  local plan = ns.SellPlan(bagStacks(), ns.SellRules(autoOnly))
  local value = 0
  for _, s in ipairs(plan) do value = value + s.count * (ns.VendorPrice(s.item) or 0) end
  return plan, value
end

local function vendorStillOpen()
  return merchantOpen and (not MerchantFrame or MerchantFrame:IsShown())
end

local function finish(reason)
  local run = selling
  selling = nil
  if ns.RefreshSellButton then ns.RefreshSellButton() end
  if not run then return end
  local function report()
    local earned = GetMoney() - run.money
    if run.sold > 0 then
      ns.Print(("sold %d stack(s) for %s%s."):format(run.sold, ns.Money(math.max(earned, 0)),
        reason and (" - " .. reason) or ""))
    elseif reason then
      ns.Print("nothing sold: " .. reason)
    end
  end
  C_Timer.After(1, report) -- the money arrives a moment after the last sale
end

local function step()
  local run = selling
  if not run then return end
  if not vendorStillOpen() then return finish("the vendor's window closed, so selling stopped.") end
  local s = table.remove(run.plan, 1)
  if not s then return finish() end
  local now = slotInfo(s.bag, s.slot)
  -- Sell only what was planned, from the slot it was planned in: a moved or changed stack is left alone.
  if now and now.item == s.item and now.count == s.count and not now.locked then
    container().UseContainerItem(s.bag, s.slot)
    run.sold = run.sold + 1
  end
  C_Timer.After(STEP, step)
end

-- Sells the list (autoOnly: only the Auto items). Nothing happens without a vendor's window open.
function ns.SellNow(autoOnly)
  if selling then return end
  if not vendorStillOpen() then return ns.Print("open a vendor's window first.") end
  local plan = ns.SellingNow(autoOnly)
  if #plan == 0 then
    if not autoOnly then ns.Print("nothing from the sell list is in your bags (/cf sell to edit the list).") end
    return
  end
  selling = { plan = plan, sold = 0, money = GetMoney() }
  if ns.RefreshSellButton then ns.RefreshSellButton() end
  step()
end

-- ── The list ─────────────────────────────────────────────────────────────────────────────────────────────────────

local function changed()
  if ns.SellListChanged then ns.SellListChanged() end
  if ns.RefreshSellButton then ns.RefreshSellButton() end
end

function ns.AddSellItem(text)
  local id = ns.ItemIdFrom(text)
  local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
  if not id and text and text ~= "" and GetItemInfoInstant then id = GetItemInfoInstant(text) end
  if not id then
    ns.Print("could not find \"" .. tostring(text) .. "\". Shift-click the item into the box, or type its id.")
    return false
  end
  for _, entry in ipairs(ClothFlipDB.sell) do
    if entry.item == id then
      ns.Print(ns.ItemName(id) .. " is already on the sell list.")
      return false
    end
  end
  table.insert(ClothFlipDB.sell, { item = id, auto = false, keep = 0 })
  if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
  ns.Print("added " .. ns.ItemName(id) .. " to the sell list.")
  changed()
  return true
end

function ns.RemoveSellItem(index)
  local entry = table.remove(ClothFlipDB.sell, index)
  if entry then ns.Print("removed " .. ns.ItemName(entry.item) .. " from the sell list.") end
  changed()
end

function ns.SetSellAuto(index, auto)
  local entry = ClothFlipDB.sell[index]
  if not entry then return end
  entry.auto = not not auto
  changed()
end

-- Keep: a whole number of pieces, 0 or more. quiet: while typing. Returns false when refused.
function ns.SetSellKeep(index, text, quiet)
  local entry = ClothFlipDB.sell[index]
  if not entry then return false end
  local clean = tostring(text or ""):gsub("%s", "")
  local keep = clean == "" and 0 or (clean:match("^%d+$") and tonumber(clean))
  if not keep then
    if not quiet then
      ns.Print(("|cffff6060%s:|r keep \"%s\" is not a whole number of pieces."):format(ns.ItemName(entry.item),
        tostring(text)))
      changed()
    end
    return false
  end
  entry.keep = keep
  if not quiet then changed() end
  return true
end

-- ── The button beside the vendor's window ────────────────────────────────────────────────────────────────────────

-- 999 pieces fit the corner of an icon; more are shown as 1.2k.
function ns.ShortCount(n)
  if n < 1000 then return tostring(n) end
  return (("%.1f"):format(n / 1000):gsub("%.0$", "")) .. "k"
end

-- A square button like the game's "sell all junk" pouch, just left of it; a silk icon, the number of stacks it
-- would sell in the corner, grey when there is nothing to sell. Without the pouch (an older vendor window), it sits
-- beside the window instead.
local ICON = "Interface\\Icons\\INV_Fabric_Silk_02"

local NAME = "ClothFlipSellButton"

-- ── Its look: the junk pouch's own frame ─────────────────────────────────────────────────────────────────────────
-- The button wears exactly what the game's junk pouch wears: every border and frame texture of that button, copied
-- with its layer, size, position, colour and blend. Only the picture inside is ours. So it matches whatever this
-- client draws around the pouch. Without the pouch (an older vendor window), the game's item-slot template is used.

local function picture(texture, into)
  local atlas = texture.GetAtlas and texture:GetAtlas()
  if atlas then
    into:SetAtlas(atlas)
  else
    into:SetTexture(texture:GetTexture())
    into:SetTexCoord(texture:GetTexCoord())
  end
  into:SetVertexColor(texture:GetVertexColor())
  into:SetBlendMode(texture:GetBlendMode())
  into:SetAlpha(texture:GetAlpha())
end

-- Its anchors, moved from the pouch to our button.
local function placeLike(texture, into, from)
  into:ClearAllPoints()
  local points = texture.GetNumPoints and texture:GetNumPoints() or 0
  if points == 0 then return into:SetAllPoints() end
  for i = 1, points do
    local point, relativeTo, relativePoint, x, y = texture:GetPoint(i)
    into:SetPoint(point, (relativeTo == from or relativeTo == nil) and button or relativeTo, relativePoint, x, y)
  end
  if texture.GetSize then into:SetSize(texture:GetSize()) end
end

-- The pouch's own picture, which ours replaces: its Icon if it names one, else the textures drawn on the artwork.
local function isPouchPicture(junk, texture)
  if rawget(junk, "Icon") or rawget(junk, "icon") then
    return texture == rawget(junk, "Icon") or texture == rawget(junk, "icon")
  end
  local layer = texture:GetDrawLayer()
  return layer == "ARTWORK"
end

-- The button's own state textures (hover glow, pressed, normal, disabled): the game lists them among its regions
-- too, but they belong only to their state, so they are set as states below, never copied as a fixed part.
local function stateTextures(junk)
  local states = {}
  for _, part in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
    local get = junk["Get" .. part .. "Texture"]
    local texture = get and get(junk)
    if texture then states[texture] = true end
  end
  return states
end

local function dressLike(junk)
  local iconLike
  local states = stateTextures(junk)
  for _, texture in ipairs({ junk:GetRegions() }) do
    if texture.GetObjectType and texture:GetObjectType() == "Texture" and not states[texture] then
      if isPouchPicture(junk, texture) then
        iconLike = iconLike or texture
      else
        local layer, sublevel = texture:GetDrawLayer()
        local copy = button:CreateTexture(nil, layer, nil, sublevel)
        picture(texture, copy)
        placeLike(texture, copy, junk)
        copy:SetShown(texture:IsShown())
      end
    end
  end
  for _, part in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
    local texture = junk["Get" .. part .. "Texture"] and junk["Get" .. part .. "Texture"](junk)
    if texture and (texture.GetAtlas and texture:GetAtlas() or texture:GetTexture()) then
      button["Set" .. part .. "Texture"](button, texture:GetTexture() or "Interface\\Buttons\\WHITE8X8")
      local mine = button["Get" .. part .. "Texture"](button)
      if mine then
        picture(texture, mine)
        placeLike(texture, mine, junk)
      end
    end
  end
  local icon = button:CreateTexture(nil, "ARTWORK", nil, 7)
  if iconLike then placeLike(iconLike, icon, junk) else icon:SetAllPoints() end
  return icon
end

-- /cf look: what the pouch is made of, printed in chat, for when the button still does not look the same.
function ns.DescribePouch()
  local junk = _G.MerchantSellAllJunkButton
  if not junk then return ns.Print("this vendor window has no junk pouch (MerchantSellAllJunkButton).") end
  local function describe(label, texture)
    if not texture then return end
    local layer, sublevel = texture:GetDrawLayer()
    local w, h = texture:GetSize()
    ns.Print(("%s: %s %s/%s %dx%d %s"):format(label, tostring(texture:GetAtlas() or texture:GetTexture()),
      tostring(layer), tostring(sublevel), w or 0, h or 0, texture:IsShown() and "shown" or "hidden"))
  end
  ns.Print(("pouch %dx%d"):format(junk:GetSize()))
  for i, region in ipairs({ junk:GetRegions() }) do
    if region:GetObjectType() == "Texture" then describe("region " .. i, region) end
  end
  for _, part in ipairs({ "Normal", "Pushed", "Highlight", "Disabled" }) do
    local get = junk["Get" .. part .. "Texture"]
    describe(part, get and get(junk))
  end
end

-- On a vendor window without the pouch: the game's item slot, or a plain button dressed alike.
local function itemButton(parent)
  for _, kind in ipairs({ "ItemButton", "Button" }) do
    local ok, made = pcall(CreateFrame, kind, NAME, parent, "ItemButtonTemplate")
    if ok and made then return made, true end
  end
  return CreateFrame("Button", NAME, parent), false
end

local function buildButton()
  local junk = _G.MerchantSellAllJunkButton
  local icon, count, templated
  if junk then
    button = CreateFrame("Button", NAME, MerchantFrame or UIParent)
    button:SetSize(junk:GetSize())
    icon = dressLike(junk)
  else
    button, templated = itemButton(MerchantFrame or UIParent)
    button:SetSize(37, 37)
    if templated then
      icon = rawget(button, "icon") or _G[NAME .. "IconTexture"]
      count = rawget(button, "Count") or _G[NAME .. "Count"]
    end
    if type(icon) ~= "table" then
      icon = button:CreateTexture(nil, "ARTWORK")
      icon:SetAllPoints()
      button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
      button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    end
  end
  if type(count) ~= "table" then
    count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    count:SetPoint("BOTTOMRIGHT", -4, 3)
  end
  count:Show()
  button.icon, button.count = icon, count
  button.icon:SetTexture(ICON)
  local width, height = button:GetSize()
  -- A gold coin in the top-left corner: this button turns the items into gold.
  button.coin = button:CreateTexture(nil, "OVERLAY", nil, 2)
  button.coin:SetSize(math.floor(width * 0.42), math.floor(height * 0.42))
  button.coin:SetPoint("TOPLEFT", -3, 3)
  button.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:SetScript("OnClick", function(_, which)
    if which == "RightButton" then return ns.OpenSellSettings() end
    ns.SellNow(false)
  end)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Sell to this vendor (ClothFlip)")
    if selling then
      GameTooltip:AddLine("Selling…", 1, 1, 1)
    else
      local plan, value = ns.SellingNow(false)
      if #plan == 0 then
        GameTooltip:AddLine("Nothing from the list is in your bags.", 1, 1, 1)
      else
        local counts = {}
        for _, s in ipairs(plan) do counts[s.item] = (counts[s.item] or 0) + s.count end
        for item, pieces in pairs(counts) do
          GameTooltip:AddDoubleLine(ns.ItemName(item), pieces .. "x", 1, 1, 1, 1, 1, 1)
        end
        GameTooltip:AddLine("Click to sell. The vendor pays " .. ns.Money(value), 0.4, 1, 0.4)
      end
    end
    GameTooltip:AddLine("Right-click: edit the list (/cf sell)", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Left of the junk pouch; at a vendor who repairs, left of the repair buttons the game puts in the same strip.
local function place()
  local junk = _G.MerchantSellAllJunkButton
  button:ClearAllPoints()
  local leftmost = junk
  for _, name in ipairs({ "MerchantGuildBankRepairButton", "MerchantRepairAllButton", "MerchantRepairItemButton" }) do
    local other = _G[name]
    if junk and other and other:IsShown() then leftmost = other end
  end
  if leftmost then
    button:SetPoint("RIGHT", leftmost, "LEFT", -8, 0)
  elseif MerchantFrame then
    button:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 4, -40)
  else
    button:SetPoint("CENTER", 0, -200)
  end
end

-- Only on the vendor's own tab: the Buyback tab hides it, as the game hides its junk pouch there.
local function onMerchantTab()
  local tab = MerchantFrame and (MerchantFrame.selectedTab
    or (PanelTemplates_GetSelectedTab and PanelTemplates_GetSelectedTab(MerchantFrame)))
  return tab == nil or tab == 1
end

local function showOrHide()
  if not button then return end
  button:SetShown(merchantOpen and onMerchantTab())
end

function ns.RefreshSellButton()
  if not button or not merchantOpen then return end
  local plan = selling and {} or ns.SellingNow(false)
  local any = #plan > 0
  -- The pieces it would sell (a stack of crafted bandages grows; the number of stacks would stay at 1).
  local pieces, kinds, only = 0, 0, nil
  for _, s in ipairs(plan) do
    pieces = pieces + s.count
    if s.item ~= only then kinds, only = kinds + 1, s.item end
  end
  button.count:SetText(any and ns.ShortCount(pieces) or "")
  -- One kind of item: its own icon, so it is plain what the button sells. Several, or none: the silk icon.
  local itemIcon = kinds == 1 and ((C_Item and C_Item.GetItemIconByID) or _G.GetItemIcon)
  button.icon:SetTexture(itemIcon and itemIcon(only) or ICON)
  button.icon:SetDesaturated(not any)
  button.coin:SetDesaturated(not any)
  button.coin:SetAlpha(any and 1 or 0.5)
  button.icon:SetAlpha(any and 1 or 0.5)
  -- Grey, but still clickable for the right-click to the list.
  button.empty = not any
end

local events = CreateFrame("Frame")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("MERCHANT_CLOSED")
pcall(events.RegisterEvent, events, "BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", function(_, event)
  if event == "MERCHANT_SHOW" then
    merchantOpen = true
    if not button then
      buildButton()
      -- The game redraws the vendor's window on every tab switch.
      if _G.MerchantFrame_Update then hooksecurefunc("MerchantFrame_Update", showOrHide) end
    end
    place()
    showOrHide()
    ns.RefreshSellButton()
    C_Timer.After(0, function() -- the game shows or hides its repair buttons as the window opens
      if button and merchantOpen then place() end
    end)
    -- The Auto items, on their own, a moment after the window is up.
    C_Timer.After(0.3, function()
      if vendorStillOpen() and next(ns.SellRules(true)) then ns.SellNow(true) end
    end)
  elseif event == "MERCHANT_CLOSED" then
    merchantOpen = false
    if button then button:Hide() end
  elseif event == "BAG_UPDATE_DELAYED" then
    ns.RefreshSellButton()
  end
end)
