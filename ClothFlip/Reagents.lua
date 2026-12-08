-- The reagent list: items you flip, what you sell each for, and the most to pay so a flip leaves your profit.
-- Picking one sets the item and the price and starts searching. The list is edited in the addon's settings.
local _, ns = ...

-- A starter list when there is none yet: cloth, herbs, ore and leather. Sell prices start empty; until you set
-- one, the cheapest price ClothFlip has seen while watching the item is used.
local STARTER = {
  2589, 2592, 4306, 4338, 14047,          -- linen, wool, silk, mageweave, runecloth
  2447, 765, 2450, 3820, 3355, 8831,      -- peacebloom, silverleaf, briarthorn, stranglekelp, wild steelbloom,
                                          -- purple lotus
  2770, 2771, 2772, 3858, 10620,          -- copper, tin, iron, mithril, thorium ore
  2318, 2319, 4234, 4304, 8170,           -- light, medium, heavy, thick, rugged leather
}

ns.PROFIT = { min = 0, max = 500, default = 20 }

function ns.ReagentDefaults()
  ClothFlipDB.profit = ClothFlipDB.profit or ns.PROFIT.default
  ClothFlipDB.market = ClothFlipDB.market or {}
  if not ClothFlipDB.reagents then
    ClothFlipDB.reagents = {}
    for _, id in ipairs(STARTER) do table.insert(ClothFlipDB.reagents, { item = id }) end
  end
  for _, r in ipairs(ClothFlipDB.reagents) do
    if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(r.item) end
  end
end

function ns.StarterReagents()
  ClothFlipDB.reagents = nil
  ns.ReagentDefaults()
  ns.ReagentsChanged()
end

-- The cheapest price others listed it at, the last time ClothFlip looked.
function ns.RememberMarket(id, copper)
  if not id or not copper or copper <= 0 then return end
  ClothFlipDB.market[id] = { price = math.floor(copper + 0.5), at = time() }
end

function ns.Market(id)
  local seen = ClothFlipDB.market and ClothFlipDB.market[id]
  return seen and seen.price, seen and seen.at
end

-- The price it is resold at: yours, or else the market seen.
function ns.SellPrice(r)
  return r.sell or ns.Market(r.item)
end

-- The most to pay: yours if you set one, else the suggestion. (copper, "yours" | "suggested" | nil)
function ns.BuyPrice(r)
  if r.buy then return r.buy, "yours" end
  local suggested = ns.SuggestedBuy(ns.SellPrice(r), ClothFlipDB.profit)
  return suggested, suggested and "suggested" or nil
end

function ns.AddReagent(text)
  local id = ns.ItemIdFrom(text)
  local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
  if not id and text and text ~= "" and GetItemInfoInstant then id = GetItemInfoInstant(text) end
  if not id then
    ns.Print("could not find \"" .. tostring(text) .. "\". Shift-click the item into the box, or type its id.")
    return false
  end
  for _, r in ipairs(ClothFlipDB.reagents) do
    if r.item == id then
      ns.Print(ns.ItemName(id) .. " is already in the list.")
      return false
    end
  end
  table.insert(ClothFlipDB.reagents, { item = id })
  if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
  ns.Print("added " .. ns.ItemName(id) .. " to the reagents.")
  ns.ReagentsChanged()
  return true
end

function ns.RemoveReagent(index)
  local r = table.remove(ClothFlipDB.reagents, index)
  if r then ns.Print("removed " .. ns.ItemName(r.item) .. " from the reagents.") end
  ns.ReagentsChanged()
end

-- field: "sell" or "buy". Empty text clears it (the market or the suggestion is used then).
-- quiet: while typing; stores a readable price and says nothing. Returns false when the text was refused.
function ns.SetReagentPrice(index, field, text, quiet)
  local r = ClothFlipDB.reagents[index]
  if not r then return false end
  local clean = tostring(text or ""):gsub("%s", "")
  if clean == "" then
    r[field] = nil
  else
    local copper = ns.ParseMoney(clean)
    if not copper or copper <= 0 then
      if not quiet then
        ns.Print(("|cffff6060%s:|r could not read \"%s\". Write it like 3s89, 3.89s or 1g20s."):format(
          ns.ItemName(r.item), tostring(text)))
      end
      return false
    end
    r[field] = copper
  end
  if not quiet then ns.ReagentsChanged() end
  return true
end

function ns.SetProfit(text, quiet)
  local clean = tostring(text or ""):gsub("%s", ""):gsub("%%$", "")
  local pct = clean:match("^%d+$") and tonumber(clean)
  if not pct or pct < ns.PROFIT.min or pct > ns.PROFIT.max then
    if not quiet then
      ns.Print(("|cffff6060profit:|r \"%s\" is not a whole percent from %d to %d (now %d)."):format(
        tostring(text), ns.PROFIT.min, ns.PROFIT.max, ClothFlipDB.profit))
      ns.ReagentsChanged()
    end
    return false
  end
  ClothFlipDB.profit = pct
  if not quiet then ns.ReagentsChanged() end
  return true
end

-- Pick a reagent: its item and price become the ones watched, and searching starts (or restarts).
function ns.FlipReagent(index)
  local r = ClothFlipDB.reagents[index]
  if not r then return end
  local price = ns.BuyPrice(r)
  if not price then
    return ns.Print(("%s has no sell price yet and has not been seen on the auction house. Set its sell price in "
      .. "the settings (/cf reagents), or search for it once with any price."):format(ns.ItemName(r.item)))
  end
  if not ns.ahOpen then return ns.Print("open the auction house first.") end
  if ns.Modern.Watching() then ns.Modern.Toggle() end
  if not ns.SetItem(tostring(r.item)) then return end
  ClothFlipDB.target = price
  ns.Record("set", "target", price)
  ns.Modern.Recheck()
  if ns.Refresh then ns.Refresh() end -- the boxes show the new item and price before Search reads them
  ns.Print(("%s: buying at or under %s (sell %s, profit %d%%)."):format(ns.ItemName(r.item), ns.Money(price),
    ns.SellPrice(r) and ns.Money(ns.SellPrice(r)) or "?", ClothFlipDB.profit))
  ClothFlip_Scan()
end

-- One line per reagent, for the panel's list: "Silk Cloth   1s 20c  (sell 1s 80c)".
function ns.ReagentLine(r)
  local price, source = ns.BuyPrice(r)
  if not price then return ns.ItemName(r.item) .. "  |cff999999no price yet|r" end
  local why = source == "yours" and "your max" or r.sell and ("sell " .. ns.Money(r.sell))
    or ("market " .. ns.Money(ns.SellPrice(r)))
  return ("%s  |cffffffff%s|r  |cff999999(%s)|r"):format(ns.ItemName(r.item), ns.Money(price), why)
end

local listeners = {}

function ns.OnReagentsChanged(listener)
  table.insert(listeners, listener)
end

function ns.ReagentsChanged()
  for _, listener in ipairs(listeners) do listener() end
end

-- ── The pick list beside the panel ───────────────────────────────────────────────────────────────────────────

local picker

local function buildPicker(anchor)
  picker = CreateFrame("Frame", "ClothFlipReagentPicker", anchor, BackdropTemplateMixin and "BackdropTemplate" or nil)
  picker:SetWidth(300)
  picker:SetFrameStrata("DIALOG")
  picker:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 2, 0)
  picker:EnableMouse(true)
  if picker.SetBackdrop then
    picker:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 24,
      insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
  end
  local title = picker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -14)
  title:SetText("Pick a reagent to flip")
  picker.hint = picker:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  picker.hint:SetPoint("TOP", 0, -30)
  picker.rows = {}
  picker.edit = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
  picker.edit:SetSize(120, 22)
  picker.edit:SetText("Edit the list…")
  picker.edit:SetPoint("BOTTOMLEFT", 14, 12)
  picker.edit:SetScript("OnClick", function() ns.OpenSettings() end)
  picker.close = CreateFrame("Button", nil, picker, "UIPanelButtonTemplate")
  picker.close:SetSize(70, 22)
  picker.close:SetText("Close")
  picker.close:SetPoint("BOTTOMRIGHT", -14, 12)
  picker.close:SetScript("OnClick", function() picker:Hide() end)
end

local ROW = 20

local function fillPicker()
  if not picker or not picker:IsShown() then return end
  local list = ClothFlipDB.reagents
  picker.hint:SetText(("Profit %d%% after the auction house's 5%%. Click to search."):format(ClothFlipDB.profit))
  for i, r in ipairs(list) do
    local row = picker.rows[i]
    if not row then
      row = CreateFrame("Button", nil, picker)
      row:SetSize(272, ROW)
      row:SetPoint("TOPLEFT", 14, -46 - (i - 1) * ROW)
      row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
      row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      row.text:SetPoint("LEFT", 4, 0)
      row.text:SetPoint("RIGHT", -4, 0)
      row.text:SetJustifyH("LEFT")
      row:SetScript("OnClick", function(self)
        ns.FlipReagent(self.index)
        picker:Hide()
      end)
      picker.rows[i] = row
    end
    row.index = i
    local current = r.item == ClothFlipDB.item
    row.text:SetText((current and "|cff40ff40> |r" or "") .. ns.ReagentLine(r))
    row:Show()
  end
  for i = #list + 1, #picker.rows do picker.rows[i]:Hide() end
  if #list == 0 then picker.hint:SetText("The list is empty. Add reagents in the settings.") end
  picker:SetHeight(46 + math.max(#list, 1) * ROW + 44)
end

function ns.TogglePicker(anchor)
  if not picker then buildPicker(anchor) end
  if picker:IsShown() then return picker:Hide() end
  picker:Show()
  fillPicker()
end

function ns.HidePicker()
  if picker then picker:Hide() end
end

ns.OnReagentsChanged(fillPicker)
