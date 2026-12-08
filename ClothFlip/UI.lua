-- The panel beside the auction house: the item, your price, Search and Buy, and what is listed now.
-- Drag it anywhere; it stays where you put it.
local _, ns = ...

local panel

local function button(parent, text, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 26)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function label(parent, text, y)
  local l = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  l:SetPoint("TOPLEFT", 16, y)
  l:SetText(text)
  return l
end

local function box(parent, y, width, onSet)
  local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  b:SetSize(width, 20)
  b:SetPoint("TOPLEFT", 22, y)
  b:SetAutoFocus(false)
  b:SetScript("OnEnterPressed", function(self)
    onSet(self:GetText())
    self:ClearFocus()
  end)
  b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  return b
end

-- Shift-clicking an item while the Item box has the cursor puts the item there (as it would into chat).
local function catchLinks()
  local function take(link)
    if panel and panel.item:HasFocus() and type(link) == "string" and link:find("item:") then
      panel.item:SetText(link)
      if ns.SetItem(link) then panel.item:ClearFocus() end
    end
  end
  for _, name in ipairs({ "ChatEdit_InsertLink", "HandleModifiedItemClick" }) do
    if _G[name] then hooksecurefunc(name, take) end
  end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", take) end
end

local function build()
  panel = CreateFrame("Frame", "ClothFlipPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(260, 324)
  panel:SetFrameStrata("DIALOG") -- above the auction house and profession windows
  panel:SetClampedToScreen(true)
  if panel.SetBackdrop then
    panel:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 24,
      insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
  end
  panel:EnableMouse(true)
  panel:SetMovable(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, relativePoint, x, y = self:GetPoint()
    ClothFlipDB.position = { point, relativePoint, x, y }
  end)

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -14)
  title:SetText("ClothFlip")

  -- Pick a reagent from the list: its item and price are set and searching starts.
  panel.reagents = button(panel, "Reagents", 76, function() ns.TogglePicker(panel) end)
  panel.reagents:SetHeight(20)
  panel.reagents:SetPoint("TOPRIGHT", -12, -10)

  label(panel, "Item (click here, then shift-click the item)", -34)
  panel.item = box(panel, -48, 150, function(text) ns.SetItem(text) end)
  -- The item the auction house (or Auctionator) is showing now.
  panel.useShown = button(panel, "Use shown", 64, function()
    if ns.shown then
      ns.SetItem(tostring(ns.shown))
    else
      ns.Print("search for the item in the auction house first, then press Use shown.")
    end
  end)
  panel.useShown:SetPoint("TOPRIGHT", -14, -45)

  label(panel, "Most per piece (e.g. 2s or 1s99)", -74)
  panel.price = box(panel, -88, 100, function(text) ns.SetTarget(text) end)

  panel.search = button(panel, "Search", 108, function() ClothFlip_Scan() end)
  panel.search:SetPoint("TOPLEFT", 16, -116)
  panel.buy = button(panel, "Buy", 120, function() ClothFlip_BuyNext() end)
  panel.buy:SetPoint("TOPRIGHT", -16, -116)

  -- When a press would buy: the panel pulses green, the Buy button glows, a big line says what it buys.
  panel.flash = panel:CreateTexture(nil, "BACKGROUND", nil, 1)
  panel.flash:SetPoint("TOPLEFT", 6, -6)
  panel.flash:SetPoint("BOTTOMRIGHT", -6, 6)
  panel.flash:SetColorTexture(0.1, 0.9, 0.2, 1)
  panel.flash:SetAlpha(0)
  panel.pulse = panel.flash:CreateAnimationGroup()
  panel.pulse:SetLooping("BOUNCE")
  local fade = panel.pulse:CreateAnimation("Alpha")
  fade:SetFromAlpha(0.08)
  fade:SetToAlpha(0.35)
  fade:SetDuration(0.45)

  panel.glow = panel:CreateTexture(nil, "OVERLAY")
  panel.glow:SetPoint("TOPLEFT", panel.buy, "TOPLEFT", -6, 6)
  panel.glow:SetPoint("BOTTOMRIGHT", panel.buy, "BOTTOMRIGHT", 6, -6)
  panel.glow:SetColorTexture(0.2, 1, 0.3, 1)
  panel.glow:SetBlendMode("ADD")
  panel.glow:SetAlpha(0)
  panel.glowPulse = panel.glow:CreateAnimationGroup()
  panel.glowPulse:SetLooping("BOUNCE")
  local shine = panel.glowPulse:CreateAnimation("Alpha")
  shine:SetFromAlpha(0.15)
  shine:SetToAlpha(0.7)
  shine:SetDuration(0.3)

  panel.big = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  panel.big:SetPoint("TOP", 0, -150)
  panel.big:SetWidth(236)

  -- The two timings, to find the sweet spot: type a number of seconds and press Enter.
  local function timing(text, x, which)
    local l = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    l:SetPoint("BOTTOMLEFT", x, 22)
    l:SetText(text)
    local b = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    b:SetSize(42, 20)
    b:SetPoint("LEFT", l, "RIGHT", 8, 0)
    b:SetAutoFocus(false)
    b:SetMaxLetters(5)
    b.which = which
    -- Saved as you type (no Enter needed) once the number is in range; checked, and explained in chat if it is
    -- not, when the box is left (Enter, Tab, a click elsewhere, Search or Buy). Escape undoes the typing.
    b:SetScript("OnEditFocusGained", function(self) self.before = ClothFlipDB[ns.TIMINGS[self.which].key] end)
    b:SetScript("OnTextChanged", function(self, typed)
      if typed then ns.SetTiming(self.which, self:GetText(), true) end
    end)
    b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    b:SetScript("OnTabPressed", function(self) self:ClearFocus() end)
    b:SetScript("OnEscapePressed", function(self)
      self.undo = true
      self:ClearFocus()
    end)
    b:SetScript("OnEditFocusLost", function(self)
      if self.undo then
        self.undo = nil
        if self.before then ClothFlipDB[ns.TIMINGS[self.which].key] = self.before end
      else
        ns.SetTiming(self.which, self:GetText())
      end
      ns.Refresh()
    end)
    return b
  end
  panel.refresh = timing("Search (ms)", 16, "refresh")
  panel.hold = timing("Hold (ms)", 140, "hold")

  panel.listed = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.listed:SetPoint("TOPLEFT", 16, -176)
  panel.listed:SetWidth(228)
  panel.listed:SetJustifyH("LEFT")

  panel.status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.status:SetPoint("TOPLEFT", 16, -226)
  panel.status:SetWidth(228)
  panel.status:SetJustifyH("LEFT")

  catchLinks()
end

local function priceText(copper)
  if not copper then return "" end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  return (g > 0 and g .. "g" or "") .. (s > 0 and s .. "s" or "") .. (c > 0 and c .. "c" or "")
end

function ns.Refresh()
  if not panel or not panel:IsShown() then return end
  if not panel.item:HasFocus() then panel.item:SetText(ns.ItemName() or "") end
  if not panel.price:HasFocus() then panel.price:SetText(priceText(ClothFlipDB.target)) end
  panel.search:SetText(ns.Modern.Watching() and "Stop" or "Search")
  panel.buy:SetText(ns.buyLabel or "Buy")
  local pieces, total, note = ns.Modern.Buyable()
  ns.ShowBuyable(pieces, total, note)
  if not panel.refresh:HasFocus() then panel.refresh:SetText(tostring(ClothFlipDB.refreshMs)) end
  if not panel.hold:HasFocus() then panel.hold:SetText(tostring(ClothFlipDB.holdMs)) end
  local view, lines = ns.view or {}, {}
  if view.cheapest then table.insert(lines, "Cheapest now: " .. ns.Money(view.cheapest) .. " a piece") end
  local deal = view.deals and view.deals[1]
  if deal then
    table.insert(lines, ("|cff60ff60Under your price: %d piece(s)|r"):format(view.pieces or 0))
    table.insert(lines, ("Next buy: %d for %s"):format(deal.count, ns.Money(deal.buyout)))
  end
  table.insert(lines, ("Spent %s of %s (/cf budget)"):format(ns.Money(ns.spent), ns.Money(ClothFlipDB.budget)))
  panel.listed:SetText(table.concat(lines, "\n"))
  panel.status:SetText(ns.status)
end

-- Search and Buy take what is in the boxes, Enter pressed or not.
function ns.ApplyBoxes()
  if not panel then return end
  local item = panel.item:GetText()
  if item ~= "" and item ~= (ns.ItemName() or "") then ns.SetItem(item) end
  local price = panel.price:GetText()
  if price ~= "" and ns.ParseMoney(price) ~= ClothFlipDB.target then ns.SetTarget(price) end
  panel.item:ClearFocus()
  panel.price:ClearFocus()
  panel.refresh:ClearFocus() -- leaving a timing box saves it
  panel.hold:ClearFocus()
end

-- Lit while a press of Buy would buy; dim otherwise. A center-screen warning when it starts.
local lit = false

function ns.ShowBuyable(pieces, total, note)
  if not panel then return end
  if pieces then
    panel.big:SetText(("|cff40ff40BUY NOW|r  %d for %s%s"):format(pieces, ns.Money(total),
      note and (" (" .. note .. ")") or ""))
    panel.buy:SetAlpha(1)
    if not lit then
      lit = true
      panel.pulse:Play()
      panel.glowPulse:Play()
      local warning = ("ClothFlip: BUY NOW - %d %s for %s"):format(pieces, ns.ItemName() or "", ns.Money(total))
      if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, warning, ChatTypeInfo.RAID_WARNING)
      elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(warning, 0.25, 1, 0.25)
      end
    end
  else
    panel.big:SetText(ns.Modern.Watching() and "|cff999999waiting for a price under yours|r" or "")
    panel.buy:SetAlpha(0.55)
    if lit then
      lit = false
      panel.pulse:Stop()
      panel.glowPulse:Stop()
      panel.flash:SetAlpha(0)
      panel.glow:SetAlpha(0)
    end
  end
end

function ns.Show()
  if not panel then build() end
  panel:ClearAllPoints()
  local saved = ClothFlipDB.position
  local host = AuctionHouseFrame or AuctionFrame
  if saved then
    panel:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
  elseif host then
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, -12)
  else
    panel:SetPoint("CENTER")
  end
  panel:Show()
  ns.SetStatus(ClothFlipDB.item and ClothFlipDB.target and "Press Search to start watching."
    or "Set the item and your price, then press Search.")
end

function ns.Hide()
  if panel then panel:Hide() end
end
