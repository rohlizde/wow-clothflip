-- A small panel beside the auction house: the cloth, the price limit, Scan, Buy, the status line.
local _, ns = ...

local panel

local function button(parent, text, width, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width, 24)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

local function build()
  panel = CreateFrame("Frame", "ClothFlipPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(240, 196)
  panel:SetFrameStrata("HIGH")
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
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)

  local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOP", 0, -14)
  title:SetText("ClothFlip")

  local previous = button(panel, "<", 24, function()
    local current = ns.Cloth()
    for i, cloth in ipairs(ns.CLOTH) do
      if cloth == current then ClothFlipDB.cloth = ns.CLOTH[(i - 2) % #ns.CLOTH + 1].key end
    end
    ns.deals = {}
    ns.SetStatus("Press Scan.")
  end)
  previous:SetPoint("TOPLEFT", 14, -34)
  local nextOne = button(panel, ">", 24, function()
    local current = ns.Cloth()
    for i, cloth in ipairs(ns.CLOTH) do
      if cloth == current then ClothFlipDB.cloth = ns.CLOTH[i % #ns.CLOTH + 1].key end
    end
    ns.deals = {}
    ns.SetStatus("Press Scan.")
  end)
  nextOne:SetPoint("TOPRIGHT", -14, -34)
  panel.cloth = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  panel.cloth:SetPoint("TOP", 0, -40)

  panel.limit = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.limit:SetPoint("TOP", 0, -64)
  panel.limit:SetWidth(212)

  local scan = button(panel, "Scan", 100, function() ClothFlip_Scan() end)
  scan:SetPoint("TOPLEFT", 14, -92)
  panel.buy = button(panel, "Buy", 100, function() ClothFlip_BuyNext() end)
  panel.buy:SetPoint("TOPRIGHT", -14, -92)

  panel.next = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  panel.next:SetPoint("TOP", 0, -122)
  panel.next:SetWidth(212)

  panel.status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  panel.status:SetPoint("TOP", 0, -142)
  panel.status:SetWidth(212)
  panel.status:SetJustifyH("CENTER")
end

function ns.Refresh()
  if not panel or not panel:IsShown() then return end
  local limit, reason = ns.Limit()
  panel.cloth:SetText(ns.Cloth().name)
  panel.limit:SetText(("Up to %s a piece (%s)\nSpent %s of %s"):format(
    ns.Money(limit), reason, ns.Money(ns.spent), ns.Money(ClothFlipDB.budget)))
  local deal = ns.deals[1]
  if deal then
    panel.next:SetText(("Next: %d for %s (%s each)"):format(deal.count, ns.Money(deal.buyout), ns.Money(deal.unit)))
  else
    panel.next:SetText("")
  end
  panel.buy:Enable() -- a press with nothing to buy looks again, or says why
  panel.status:SetText(ns.status)
end

function ns.Show()
  if not panel then build() end
  local host = AuctionHouseFrame or AuctionFrame
  panel:ClearAllPoints()
  if host then
    panel:SetPoint("TOPLEFT", host, "TOPRIGHT", 4, -12)
  else
    panel:SetPoint("CENTER")
  end
  panel:Show()
  ns.SetStatus("Press Scan.")
  ns.Print(("ready for %s (new auction house: %s). Press Scan, then Buy."):format(
    ns.Cloth().name, ns.Backend() == ns.Modern and "yes" or "no"))
end

function ns.Hide()
  if panel then panel:Hide() end
end
