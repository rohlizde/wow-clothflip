-- The addon's settings page (Esc → Options → AddOns → ClothFlip, or /cf reagents): the profit you want and the
-- reagent list, with what you sell each for, the market price seen, and the suggested most to pay.
-- Every box saves as you type a readable value; anything else is refused, with the reason in chat, when you leave it.
local _, ns = ...
local UI = ns.UI

local page
local WIDTH = 562

-- What r is resold at decides the most to pay for it.
local function showSuggested(row, r)
  local suggested = ns.SuggestedBuy(ns.SellPrice(r), ClothFlipDB.profit)
  row.suggested:SetText(suggested and UI.Color(ns.Money(suggested), "good") or UI.Color("—", "off"))
end

local function makeRow(row)
  local function priceBox(x, field)
    local function reagent() return ClothFlipDB.reagents[row.index] end
    local b = UI.EditBox(row, 72, 12, {
      read = function() return reagent() and reagent()[field] end,
      save = function(text, typing) return ns.SetReagentPrice(row.index, field, text, typing) end,
      restore = function(before)
        if reagent() then reagent()[field] = before end
        ns.ReagentsChanged()
      end,
    })
    b:SetPoint("LEFT", x, 0)
    return b
  end
  row.sell = priceBox(178, "sell")
  row.market = row:Cell(344, "RIGHT")
  row.suggested = row:Cell(438, "RIGHT")
  row.buy = priceBox(452, "buy")
  row.remove = UI.Button(row, "x", 22, function() ns.RemoveReagent(row.index) end, 20)
  row.remove:SetPoint("LEFT", 536, 0)
  UI.Tip(row.remove, "Remove from the list")
end

local function fill()
  if not page or not page:IsVisible() then return end
  if not page.profit:HasFocus() then page.profit:SetText(tostring(ClothFlipDB.profit)) end
  page.list:Fill(ClothFlipDB.reagents, function(row, r)
    if not row.sell:HasFocus() then row.sell:SetText(UI.PriceText(r.sell)) end
    if not row.buy:HasFocus() then row.buy:SetText(UI.PriceText(r.buy)) end
    local seen = ns.Market(r.item)
    row.market:SetText(seen and ns.Money(seen) or UI.Color("—", "off"))
    showSuggested(row, r)
  end)
end

local function build()
  page = UI.Page("ClothFlipOptions", "ClothFlip", "ClothFlip - reagents to flip",
    "Set what you resell each reagent for. ClothFlip suggests the most to pay so that, after the auction "
    .. "house keeps 5%, every piece earns your profit. With no sell price, the cheapest price ClothFlip saw while "
    .. "watching it (Market) is used. Your max, if set, replaces the suggestion. Pick a reagent with the Reagents "
    .. "button on the panel beside the auction house.")

  local profitLabel = UI.Text(page, "normal", "gold")
  profitLabel:SetPoint("TOPLEFT", 16, -104)
  profitLabel:SetText("Profit on what you pay (%)")
  page.profit = UI.EditBox(page, 44, 3, {
    read = function() return ClothFlipDB.profit end,
    save = function(text, typing)
      local ok = ns.SetProfit(text, typing)
      if ok and typing then -- the suggestions follow while you type
        for i, r in ipairs(ClothFlipDB.reagents) do
          if page.list.rows[i] then showSuggested(page.list.rows[i], r) end
        end
      end
      return ok
    end,
    restore = function(before)
      ClothFlipDB.profit = before
      ns.ReagentsChanged()
    end,
  })
  page.profit:SetPoint("LEFT", profitLabel, "RIGHT", 10, 0)

  page.list = UI.List(page, WIDTH, { { "Reagent", 4, "LEFT" }, { "Sell at", 178, "LEFT" }, { "Market", 344, "RIGHT" },
    { "Suggested", 438, "RIGHT" }, { "Your max", 452, "LEFT" } },
    "No reagents. Add one below, or press Starter list.", makeRow)
  page.list:SetPoint("TOPLEFT", 16, -134)
  page.list:SetPoint("BOTTOMRIGHT", -36, 64)

  page.add = UI.AddItem(page, ns.AddReagent)
  page.starter = UI.Button(page, "Starter list", 90, function()
    UI.Ask("STARTER", "Replace your reagent list with the starter list (cloth, herbs, ore, leather)? Your prices are "
      .. "lost.", ns.StarterReagents)
  end, 22)
  page.starter:SetPoint("BOTTOMRIGHT", -16, 26)
  page:SetScript("OnShow", fill)
end

function ns.BuildSettings()
  if not page then build() end
end

function ns.OpenSettings()
  ns.BuildSettings()
  UI.OpenPage(page)
end

ns.OnReagentsChanged(fill)
