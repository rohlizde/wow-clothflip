-- The Selling settings page (Esc > Options > AddOns > ClothFlip > Selling, or /cf sell): the sell list, with Auto
-- (sold on its own when a vendor's window opens) and Keep (pieces held back) per item, and what the vendor pays.
local _, ns = ...

local page, category, rows, content
local ROW = 26
local COLUMNS = { name = 0, auto = 210, keep = 270, price = 350, remove = 470 }

local function makeRow(i)
  local row = CreateFrame("Frame", nil, content)
  row:SetSize(500, ROW)
  row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints()
  row.stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", COLUMNS.name + 4, 0)
  row.name:SetWidth(200)
  row.name:SetJustifyH("LEFT")

  row.auto = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
  row.auto:SetSize(24, 24)
  row.auto:SetPoint("LEFT", COLUMNS.auto + 8, 0)
  row.auto:SetScript("OnClick", function(self) ns.SetSellAuto(row.index, self:GetChecked()) end)

  row.keep = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
  row.keep:SetSize(50, 20)
  row.keep:SetPoint("LEFT", COLUMNS.keep + 6, 0)
  row.keep:SetAutoFocus(false)
  row.keep:SetMaxLetters(5)
  row.keep:SetScript("OnTextChanged", function(self, typed)
    if typed then ns.SetSellKeep(row.index, self:GetText(), true) end
  end)
  row.keep:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  row.keep:SetScript("OnTabPressed", function(self) self:ClearFocus() end)
  row.keep:SetScript("OnEscapePressed", function(self)
    self.undo = true
    self:ClearFocus()
  end)
  row.keep:SetScript("OnEditFocusGained", function(self)
    local entry = ClothFlipDB.sell[row.index]
    self.before = entry and entry.keep
  end)
  row.keep:SetScript("OnEditFocusLost", function(self)
    local entry = ClothFlipDB.sell[row.index]
    if self.undo or not ns.SetSellKeep(row.index, self:GetText()) then
      self.undo = nil
      if entry then entry.keep = self.before or 0 end
      ns.SellListChanged()
    end
  end)

  row.price = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  row.price:SetPoint("LEFT", COLUMNS.price + 4, 0)

  row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
  row.remove:SetSize(24, 20)
  row.remove:SetText("x")
  row.remove:SetPoint("LEFT", COLUMNS.remove, 0)
  row.remove:SetScript("OnClick", function() ns.RemoveSellItem(row.index) end)
  return row
end

local function fill()
  if not page or not page:IsVisible() then return end
  local list = ClothFlipDB.sell
  for i, entry in ipairs(list) do
    local row = rows[i] or makeRow(i)
    rows[i] = row
    row.index = i
    row.name:SetText(ns.ItemName(entry.item))
    row.auto:SetChecked(entry.auto)
    if not row.keep:HasFocus() then row.keep:SetText(tostring(entry.keep or 0)) end
    local price = ns.VendorPrice(entry.item)
    row.price:SetText(price == 0 and "|cffff6060not sold to vendors|r" or price and ns.Money(price) or "")
    row:Show()
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  content:SetHeight(math.max(#list, 1) * ROW)
  page.empty:SetShown(#list == 0)
end

ns.SellListChanged = fill

local function header(text, x)
  local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  h:SetPoint("TOPLEFT", 16 + x + 4, -96)
  h:SetText(text)
end

local function build()
  page = CreateFrame("Frame", "ClothFlipSellOptions")
  page.name = "Selling"
  page.parent = "ClothFlip"
  rows = {}

  local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("ClothFlip - selling to vendors")
  local intro = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  intro:SetPoint("TOPLEFT", 16, -40)
  intro:SetWidth(560)
  intro:SetJustifyH("LEFT")
  intro:SetText("At a vendor, the \"Sell list\" button beside its window sells every item below that is in your "
    .. "bags. Auto items are sold on their own as soon as a vendor's window opens. Keep holds back that many pieces "
    .. "(whole stacks only, so a few more may stay).")

  header("Item", COLUMNS.name)
  header("Auto", COLUMNS.auto)
  header("Keep", COLUMNS.keep)
  header("Vendor pays (each)", COLUMNS.price)

  local scroll = CreateFrame("ScrollFrame", "ClothFlipSellScroll", page, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 16, -112)
  scroll:SetPoint("BOTTOMRIGHT", -36, 64)
  content = CreateFrame("Frame", nil, scroll)
  content:SetSize(500, ROW)
  scroll:SetScrollChild(content)
  page.empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  page.empty:SetPoint("TOPLEFT", 20, -118)
  page.empty:SetText("Nothing on the sell list. Add an item below.")

  local addLabel = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  addLabel:SetPoint("BOTTOMLEFT", 16, 30)
  addLabel:SetText("Add (shift-click an item or type its id):")
  page.add = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
  page.add:SetSize(170, 20)
  page.add:SetPoint("LEFT", addLabel, "RIGHT", 12, 0)
  page.add:SetAutoFocus(false)
  local function add()
    if ns.AddSellItem(page.add:GetText()) then page.add:SetText("") end
    page.add:ClearFocus()
  end
  page.add:SetScript("OnEnterPressed", add)
  page.add:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  local addButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
  addButton:SetSize(60, 22)
  addButton:SetText("Add")
  addButton:SetPoint("LEFT", page.add, "RIGHT", 8, 0)
  addButton:SetScript("OnClick", add)

  local function take(link)
    if page.add:HasFocus() and type(link) == "string" and link:find("item:") then page.add:SetText(link) end
  end
  for _, name in ipairs({ "ChatEdit_InsertLink", "HandleModifiedItemClick" }) do
    if _G[name] then hooksecurefunc(name, take) end
  end
  if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", take) end

  page:SetScript("OnShow", fill)

  if ns.settingsCategory and Settings and Settings.RegisterCanvasLayoutSubcategory then
    category = Settings.RegisterCanvasLayoutSubcategory(ns.settingsCategory, page, "Selling")
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(page)
  end
end

function ns.BuildSellSettings()
  if not page then build() end
end

function ns.OpenSellSettings()
  if not page then build() end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(page)
    InterfaceOptionsFrame_OpenToCategory(page)
  end
end
