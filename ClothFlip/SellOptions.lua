-- The Selling settings page (Esc > Options > AddOns > ClothFlip > Selling, or /cf sell): the sell list, with Auto
-- (sold on its own when a vendor's window opens) and Keep (pieces held back) per item, and what the vendor pays.
local _, ns = ...
local UI = ns.UI

local page
local WIDTH = 500

local function makeRow(row)
  local function entry() return ClothFlipDB.sell[row.index] end
  row.auto = UI.CheckBox(row, function(on) ns.SetSellAuto(row.index, on) end)
  row.auto:SetPoint("LEFT", 222, 0)
  row.keep = UI.EditBox(row, 52, 5, {
    read = function() return entry() and entry().keep end,
    save = function(text, typing) return ns.SetSellKeep(row.index, text, typing) end,
    restore = function(before)
      if entry() then entry().keep = before or 0 end
      ns.SellListChanged()
    end,
  })
  row.keep:SetPoint("LEFT", 272, 0)
  row.price = row:Cell(456, "RIGHT")
  row.remove = UI.Button(row, "x", 22, function() ns.RemoveSellItem(row.index) end, 20)
  row.remove:SetPoint("LEFT", 474, 0)
  UI.Tip(row.remove, "Remove from the list")
end

local function fill()
  if not page or not page:IsVisible() then return end
  page.list:Fill(ClothFlipDB.sell, function(row, entry)
    row.auto:SetChecked(entry.auto)
    if not row.keep:HasFocus() then row.keep:SetText(tostring(entry.keep or 0)) end
    local price = ns.VendorPrice(entry.item)
    row.price:SetText(price == 0 and UI.Color("not sold to vendors", "loss") or price and ns.Money(price) or "")
  end)
end

ns.SellListChanged = fill

local function build()
  page = UI.Page("ClothFlipSellOptions", "Selling", "ClothFlip - selling to vendors",
    "At a vendor, the \"Sell list\" button beside its window sells every item below that is in your "
    .. "bags. Auto items are sold on their own as soon as a vendor's window opens. Keep holds back that many pieces "
    .. "(whole stacks only, so a few more may stay).")
  page.list = UI.List(page, WIDTH, { { "Item", 4, "LEFT" }, { "Auto", 220, "LEFT" }, { "Keep", 272, "LEFT" },
    { "Vendor pays (each)", 456, "RIGHT" } }, "Nothing on the sell list. Add an item below.", makeRow)
  page.list:SetPoint("TOPLEFT", 16, -92)
  page.list:SetPoint("BOTTOMRIGHT", -36, 64)
  page.add = UI.AddItem(page, ns.AddSellItem)
  page:SetScript("OnShow", fill)
end

function ns.BuildSellSettings()
  if not page then build() end
end

function ns.OpenSellSettings()
  ns.BuildSellSettings()
  UI.OpenPage(page)
end
