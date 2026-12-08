-- The addon's settings page (Esc → Options → AddOns → ClothFlip, or /cf reagents): the profit you want and the
-- reagent list, with what you sell each for, the market price seen, and the suggested most to pay.
-- Every box saves as you type a readable value; anything else is refused, with the reason in chat, when you leave it.
local _, ns = ...

local page, category, rows, scroll, content
local ROW = 26

-- Columns: reagent, sell at, market seen, suggested, your max, remove.
local COLUMNS = { name = 0, sell = 178, market = 262, suggested = 346, buy = 430, remove = 512 }

local function money(copper)
  return copper and ns.Money(copper) or "|cff666666—|r"
end

local function priceText(copper)
  if not copper then return "" end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  return (g > 0 and g .. "g" or "") .. (s > 0 and s .. "s" or "") .. (c > 0 and c .. "c" or "")
end

local function priceBox(parent, x, field)
  local b = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  b:SetSize(66, 20)
  b:SetPoint("LEFT", x + 6, 0)
  b:SetAutoFocus(false)
  b:SetMaxLetters(12)
  b.field = field
  b:SetScript("OnTextChanged", function(self, typed)
    if typed then ns.SetReagentPrice(parent.index, self.field, self:GetText(), true) end
  end)
  b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  b:SetScript("OnTabPressed", function(self) self:ClearFocus() end)
  b:SetScript("OnEscapePressed", function(self)
    self.undo = true
    self:ClearFocus()
  end)
  b:SetScript("OnEditFocusGained", function(self)
    local r = ClothFlipDB.reagents[parent.index]
    self.before = r and r[self.field]
  end)
  b:SetScript("OnEditFocusLost", function(self)
    local r = ClothFlipDB.reagents[parent.index]
    if self.undo then
      self.undo = nil
      if r then r[self.field] = self.before end
      ns.ReagentsChanged()
    elseif not ns.SetReagentPrice(parent.index, self.field, self:GetText()) then
      if r then r[self.field] = self.before end
      ns.ReagentsChanged()
    end
  end)
  return b
end

local function makeRow(i)
  local row = CreateFrame("Frame", nil, content)
  row:SetSize(540, ROW)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints()
  row.stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", COLUMNS.name + 4, 0)
  row.name:SetWidth(170)
  row.name:SetJustifyH("LEFT")
  row.sell = priceBox(row, COLUMNS.sell, "sell")
  row.market = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.market:SetPoint("LEFT", COLUMNS.market + 4, 0)
  row.suggested = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.suggested:SetPoint("LEFT", COLUMNS.suggested + 4, 0)
  row.buy = priceBox(row, COLUMNS.buy, "buy")
  row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  row.remove:SetSize(24, 20)
  row.remove:SetText("x")
  row.remove:SetPoint("LEFT", COLUMNS.remove, 0)
  row.remove:SetScript("OnClick", function() ns.RemoveReagent(row.index) end)
  row.remove:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Remove from the list")
    GameTooltip:Show()
  end)
  row.remove:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function fill()
  if not page or not page:IsVisible() then return end
  if not page.profit:HasFocus() then page.profit:SetText(tostring(ClothFlipDB.profit)) end
  local list = ClothFlipDB.reagents
  for i, r in ipairs(list) do
    local row = rows[i] or makeRow(i)
    rows[i] = row
    row.index = i
    row.name:SetText(ns.ItemName(r.item))
    if not row.sell:HasFocus() then row.sell:SetText(priceText(r.sell)) end
    if not row.buy:HasFocus() then row.buy:SetText(priceText(r.buy)) end
    local seen = ns.Market(r.item)
    row.market:SetText(money(seen))
    local suggested = ns.SuggestedBuy(ns.SellPrice(r), ClothFlipDB.profit)
    row.suggested:SetText(suggested and ("|cff60ff60" .. ns.Money(suggested) .. "|r") or money(nil))
    row:Show()
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  content:SetHeight(math.max(#list, 1) * ROW)
  page.empty:SetShown(#list == 0)
end

local function header(text, x, width)
  local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  h:SetPoint("TOPLEFT", 16 + x + 4, -128)
  h:SetWidth(width)
  h:SetJustifyH("LEFT")
  h:SetText(text)
end

local function build()
  page = CreateFrame("Frame", "ClothFlipOptions")
  page.name = "ClothFlip"
  rows = {}

  local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("ClothFlip — reagents to flip")
  local intro = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  intro:SetPoint("TOPLEFT", 16, -40)
  intro:SetWidth(560)
  intro:SetJustifyH("LEFT")
  intro:SetText("Set what you resell each reagent for. ClothFlip suggests the most to pay so that, after the auction "
    .. "house keeps 5%, every piece earns your profit. With no sell price, the cheapest price ClothFlip saw while "
    .. "watching it (Market) is used. Your max, if set, replaces the suggestion. Pick a reagent with the Reagents "
    .. "button on the panel beside the auction house.")

  local profitLabel = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  profitLabel:SetPoint("TOPLEFT", 16, -96)
  profitLabel:SetText("Profit on what you pay (%)")
  page.profit = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
  page.profit:SetSize(44, 20)
  page.profit:SetPoint("LEFT", profitLabel, "RIGHT", 12, 0)
  page.profit:SetAutoFocus(false)
  page.profit:SetMaxLetters(3)
  page.profit:SetScript("OnTextChanged", function(self, typed)
    if typed and ns.SetProfit(self:GetText(), true) then
      for _, row in ipairs(rows) do
        local r = ClothFlipDB.reagents[row.index]
        if r and row:IsShown() then
          local suggested = ns.SuggestedBuy(ns.SellPrice(r), ClothFlipDB.profit)
          row.suggested:SetText(suggested and ("|cff60ff60" .. ns.Money(suggested) .. "|r") or money(nil))
        end
      end
    end
  end)
  page.profit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  page.profit:SetScript("OnTabPressed", function(self) self:ClearFocus() end)
  page.profit:SetScript("OnEscapePressed", function(self)
    self.undo = true
    self:ClearFocus()
  end)
  page.profit:SetScript("OnEditFocusGained", function(self) self.before = ClothFlipDB.profit end)
  page.profit:SetScript("OnEditFocusLost", function(self)
    if self.undo then
      self.undo = nil
      ClothFlipDB.profit = self.before or ClothFlipDB.profit
      ns.ReagentsChanged()
    elseif not ns.SetProfit(self:GetText()) then
      ClothFlipDB.profit = self.before or ClothFlipDB.profit
      ns.ReagentsChanged()
    end
  end)

  header("Reagent", COLUMNS.name, 170)
  header("Sell at", COLUMNS.sell, 80)
  header("Market", COLUMNS.market, 80)
  header("Suggested", COLUMNS.suggested, 80)
  header("Your max", COLUMNS.buy, 80)

  scroll = CreateFrame("ScrollFrame", "ClothFlipOptionsScroll", page, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, -144)
  scroll:SetPoint("BOTTOMRIGHT", -36, 64)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(540, ROW)
  scroll:SetScrollChild(content)
  page.empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  page.empty:SetPoint("TOPLEFT", 20, -150)
  page.empty:SetText("No reagents. Add one below, or press Starter list.")

  local addLabel = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  addLabel:SetPoint("BOTTOMLEFT", 16, 30)
  addLabel:SetText("Add (shift-click an item or type its id):")
  page.add = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
  page.add:SetSize(170, 20)
  page.add:SetPoint("LEFT", addLabel, "RIGHT", 12, 0)
  page.add:SetAutoFocus(false)
  local function add()
    if ns.AddReagent(page.add:GetText()) then page.add:SetText("") end
    page.add:ClearFocus()
  end
  page.add:SetScript("OnEnterPressed", add)
  page.add:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local addButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  addButton:SetSize(60, 22)
  addButton:SetText("Add")
  addButton:SetPoint("LEFT", page.add, "RIGHT", 8, 0)
  addButton:SetScript("OnClick", add)
  local starter = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  starter:SetSize(100, 22)
  starter:SetText("Starter list")
  starter:SetPoint("BOTTOMRIGHT", -16, 26)
  starter:SetScript("OnClick", function()
    StaticPopupDialogs.CLOTHFLIP_STARTER = StaticPopupDialogs.CLOTHFLIP_STARTER or {
      text = "Replace your reagent list with the starter list (cloth, herbs, ore, leather)? Your prices are lost.",
      button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
      OnAccept = function() ns.StarterReagents() end,
    }
    StaticPopup_Show("CLOTHFLIP_STARTER")
  end)

  -- Shift-clicking an item while the Add box has the cursor puts the item there.
  local function take(link)
    if page.add:HasFocus() and type(link) == "string" and link:find("item:") then page.add:SetText(link) end
  end
  for _, name in ipairs({ "ChatEdit_InsertLink", "HandleModifiedItemClick" }) do
    if _G[name] then hooksecurefunc(name, take) end
  end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", take) end

  page:SetScript("OnShow", fill)

  -- The settings window of newer clients, or the interface options of older ones.
  if Settings and Settings.RegisterCanvasLayoutCategory then
    category = Settings.RegisterCanvasLayoutCategory(page, "ClothFlip")
    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(page)
  end
end

function ns.OpenSettings()
  if not page then build() end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(page)
    InterfaceOptionsFrame_OpenToCategory(page) -- the first call only opens the window on older clients
  end
end

function ns.BuildSettings()
  if not page then build() end
end

ns.OnReagentsChanged(fill)
