-- The panel beside the auction house: the item, your price, Search and Buy, and what is listed now.
-- Drag it anywhere; it stays where you put it.
local _, ns = ...
local UI = ns.UI

local WIDTH = 236 -- inside the panel's margins
local panel

local function label(text, y)
  local l = UI.Text(panel, "small", "dim")
  l:SetPoint("TOPLEFT", 12, y)
  l:SetText(text)
end

local function build()
  panel = UI.Window("ClothFlipPanel", UIParent, "ClothFlip", 260, 324, { moved = function(self)
    local point, _, relativePoint, x, y = self:GetPoint()
    ClothFlipDB.position = { point, relativePoint, x, y }
  end })

  -- Pick a reagent from the list: its item and price are set and searching starts.
  panel.reagents = UI.Button(panel, "Reagents", 76, function() ns.TogglePicker(panel) end, 20)
  panel.reagents:SetPoint("TOPRIGHT", -7, -6)

  label("Item (click here, then shift-click the item)", -36)
  panel.item = UI.EditBox(panel, 156, nil, { enter = ns.SetItem })
  panel.item:SetPoint("TOPLEFT", 12, -50)
  UI.TakeItems(panel.item, function(link)
    panel.item:SetText(link)
    if ns.SetItem(link) then panel.item:ClearFocus() end
  end)
  -- The item the auction house (or Auctionator) is showing now.
  panel.useShown = UI.Button(panel, "Use shown", 74, function()
    if ns.shown then
      ns.SetItem(tostring(ns.shown))
    else
      ns.Print("search for the item in the auction house first, then press Use shown.")
    end
  end, 22)
  panel.useShown:SetPoint("TOPRIGHT", -12, -50)

  label("Most per piece (e.g. 2s or 1s99)", -76)
  panel.price = UI.EditBox(panel, 56, nil, { enter = ns.SetTarget })
  panel.price:SetPoint("TOPLEFT", 12, -90)
  panel.search = UI.Button(panel, "Search", 50, function() ClothFlip_Scan() end, 22)
  panel.search:SetPoint("LEFT", panel.price, "RIGHT", 4, 0)
  panel.buy = UI.Button(panel, "Buy", 122, function() ClothFlip_BuyNext() end, 22)
  panel.buy:SetPoint("LEFT", panel.search, "RIGHT", 4, 0)

  panel.big = UI.Notice(panel, WIDTH, 34)
  panel.big:SetPoint("TOPLEFT", 12, -118)
  panel.listed = UI.Facts(panel, WIDTH, { "Cheapest now", "Under your price", "Next buy", "Spent" })
  panel.listed:SetPoint("TOPLEFT", 12, -157)
  panel.status = UI.Paragraph(panel, WIDTH, "small", "text")
  panel.status:SetPoint("TOPLEFT", 12, -235)

  -- The two timings, to find the sweet spot. Saved as you type once the number is in range; checked, and explained
  -- in chat if it is not, when the box is left (Enter, Tab, a click elsewhere, Search or Buy).
  local function timing(text, x, which)
    local key = ns.TIMINGS[which].key
    local l = UI.Text(panel, "small", "dim")
    l:SetPoint("BOTTOMLEFT", x, 15)
    l:SetText(text)
    local b = UI.EditBox(panel, 44, 5, {
      read = function() return ClothFlipDB[key] end,
      save = function(typed, typing)
        ns.SetTiming(which, typed, typing)
        if not typing then ns.Refresh() end
      end,
      restore = function(before)
        ClothFlipDB[key] = before
        ns.Refresh()
      end,
    })
    b:SetPoint("LEFT", l, "RIGHT", 6, 0)
    return b
  end
  panel.refresh = timing("Search (ms)", 12, "refresh")
  panel.hold = timing("Hold (ms)", 138, "hold")
end

function ns.Refresh()
  if not panel or not panel:IsShown() then return end
  if not panel.item:HasFocus() then
    panel.item:SetText(ns.ItemName() or "")
    panel.item:SetItem(ClothFlipDB.item)
  end
  if not panel.price:HasFocus() then panel.price:SetText(UI.PriceText(ClothFlipDB.target)) end
  panel.search:SetText(ns.Modern.Watching() and "Stop" or "Search")
  panel.buy:SetText(ns.buyLabel or "Buy")
  ns.ShowBuyable(ns.Modern.Buyable())
  if not panel.refresh:HasFocus() then panel.refresh:SetText(tostring(ClothFlipDB.refreshMs)) end
  if not panel.hold:HasFocus() then panel.hold:SetText(tostring(ClothFlipDB.holdMs)) end
  local view = ns.view or {}
  local deal = view.deals and view.deals[1]
  panel.listed:Set(1, view.cheapest and ns.Money(view.cheapest) or "")
  panel.listed:Set(2, deal and UI.Color(("%d pieces"):format(view.pieces or 0), "good")
    or view.cheapest and "none" or "")
  panel.listed:Set(3, deal and ("%d for %s"):format(deal.count, ns.Money(deal.buyout)) or "")
  panel.listed:Set(4, ns.Money(ns.spent), ("Spent of %s (/cf budget)"):format(ns.Money(ClothFlipDB.budget)))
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

-- Green while a press of Buy would buy; grey otherwise. A center-screen warning when it starts.
local lit = false

function ns.ShowBuyable(pieces, total, note)
  if not panel then return end
  if pieces then
    panel.big:Set(("%s  %d for %s%s"):format(UI.Color("BUY NOW", "good"), pieces, ns.Money(total),
      note and (" (" .. note .. ")") or ""), true)
    if not lit then
      local warning = ("ClothFlip: BUY NOW - %d %s for %s"):format(pieces, ns.ItemName() or "", ns.Money(total))
      if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, warning, ChatTypeInfo.RAID_WARNING)
      elseif UIErrorsFrame then
        UIErrorsFrame:AddMessage(warning, 0.25, 1, 0.25)
      end
    end
  else
    panel.big:Set(ns.Modern.Watching() and "waiting for a price under yours" or "", false)
  end
  if lit ~= (pieces ~= nil) then
    lit = pieces ~= nil
    panel:SetAlert(lit)
  end
  panel.buy:SetGo(lit)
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
