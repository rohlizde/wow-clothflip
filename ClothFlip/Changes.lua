-- What changed in each version, newest first. After an update, the first login shows what is new since the version
-- you last saw, once (/cf changes shows it again). The README's "Changes" section says the same.
local _, ns = ...

ns.CHANGES = {
  { version = "2.5.0", lines = {
    "Statistics: Esc > Options > AddOns > ClothFlip > Statistics, or /cf stats. What you bought with ClothFlip, "
      .. "crafted from it and sold to vendors, the profit and the crafting time: per day, week, month and all time, "
      .. "for one material or all.",
    "It counts from now on; earlier purchases are not known. /cf stats reset starts again.",
    "A purchase the game confirms just after you close the auction house, or pick another item, is no longer lost.",
  } },
  { version = "2.4.0", lines = {
    "Crafting time left: after Create All, a panel at the bottom right of the profession window shows the crafts "
      .. "left, the time left and when it should be done. It learns each recipe's real pace as you craft.",
    "Switch it off or on in Esc > Options > AddOns > ClothFlip > Crafting, or /cf craft off and /cf craft on.",
  } },
  { version = "2.3.9", lines = {
    "The gold coin is gone from the sell button.",
  } },
  { version = "2.3.8", lines = {
    "With nothing to sell, the sell button is greyed like the junk pouch, no longer also faded, so its raised "
      .. "edge stays as crisp as the pouch's.",
  } },
  { version = "2.3.7", lines = {
    "The sell button's gold glow shows only on hover, as the junk pouch's does.",
  } },
  { version = "2.3.6", lines = {
    "The sell button wears the junk pouch's own frame, copied from it, so the two look the same.",
    "/cf look prints what the pouch's frame is made of, in case they still differ.",
  } },
  { version = "2.3.5", lines = {
    "The sell button looks like the game's own item slots: the same frame, border and count as the vendor's goods.",
  } },
  { version = "2.3.4", lines = {
    "The sell button hides on the vendor's Buyback tab, as the junk pouch does.",
  } },
  { version = "2.3.3", lines = {
    "A gold coin on the sell button's corner, so it reads as selling, not buying.",
  } },
  { version = "2.3.2", lines = {
    "The number on the sell button counts pieces, not stacks: it grows with every bandage you craft.",
    "With one kind of item to sell, the button shows that item's icon; with several, the silk icon.",
  } },
  { version = "2.3.1", lines = {
    "The sell button is now a square silk icon inside the vendor's window, just left of the junk pouch. "
      .. "The number on it is how many stacks it would sell; it is grey when there is nothing.",
  } },
  { version = "2.3.0", lines = {
    "Selling to vendors: a \"Sell list\" button beside a vendor's window sells the items on your sell list "
      .. "(hover it to see what and for how much; right-click to edit the list).",
    "Auto items sell on their own as soon as a vendor's window opens. Heavy Silk Bandage starts on the list as Auto.",
    "Keep holds back that many pieces of an item. The list is in Esc > Options > AddOns > ClothFlip > Selling, "
      .. "or /cf sell.",
  } },
  { version = "2.2.0", lines = {
    "This window: after an update, what is new shows once. /cf changes shows it again.",
  } },
  { version = "2.1.0", lines = {
    "/cf record keeps every step at the auction house; /cf record again stops. Send it when something goes wrong: "
      .. "the session is replayed as a test, so the bug cannot come back.",
  } },
  { version = "2.0.0", lines = {
    "Reagents button on the panel: click a reagent and its item and price are set and searching starts.",
    "Reagent list in Esc > Options > AddOns > ClothFlip (or /cf reagents): your sell price, the market price "
      .. "seen, the suggested most to pay for your profit after the auction house's 5%, and an optional own maximum.",
    "/cf profit 20 sets the profit you want, in percent of what you pay.",
  } },
  { version = "1.9.0", lines = {
    "When a press would buy, the panel pulses green, Buy glows and a big BUY NOW line shows what it buys.",
  } },
  { version = "1.8.0", lines = {
    "Search and Hold timings are in milliseconds and saved as you type, no Enter needed.",
  } },
}

-- "2.10.1" against "2.9": true when a is newer than b. A missing b is older than everything.
function ns.Newer(a, b)
  if not b then return true end
  local pa, pb = {}, {}
  for n in tostring(a):gmatch("%d+") do table.insert(pa, tonumber(n)) end
  for n in tostring(b):gmatch("%d+") do table.insert(pb, tonumber(n)) end
  for i = 1, math.max(#pa, #pb) do
    local x, y = pa[i] or 0, pb[i] or 0
    if x ~= y then return x > y end
  end
  return false
end

-- The versions newer than `seen`, up to the one installed; with nothing seen yet, only the installed one.
function ns.ChangesSince(seen)
  local found = {}
  for _, entry in ipairs(ns.CHANGES) do
    if not ns.Newer(entry.version, ns.version) and (seen and ns.Newer(entry.version, seen)
        or not seen and entry.version == ns.version) then
      table.insert(found, entry)
    end
  end
  return found
end

local window

local function build()
  window = CreateFrame("Frame", "ClothFlipChanges", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  window:SetSize(420, 300)
  window:SetPoint("CENTER", 0, 80)
  window:SetFrameStrata("DIALOG")
  window:EnableMouse(true)
  window:SetMovable(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", window.StopMovingOrSizing)
  if window.SetBackdrop then
    window:SetBackdrop({
      bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
      edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
      tile = true, tileSize = 32, edgeSize = 24,
      insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
  end
  window.title = window:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  window.title:SetPoint("TOP", 0, -16)
  local scroll = CreateFrame("ScrollFrame", "ClothFlipChangesScroll", window, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 18, -44)
  scroll:SetPoint("BOTTOMRIGHT", -38, 48)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(360, 10)
  scroll:SetScrollChild(content)
  window.text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  window.text:SetPoint("TOPLEFT")
  window.text:SetWidth(360)
  window.text:SetJustifyH("LEFT")
  window.text:SetSpacing(3)
  window.content = content
  local ok = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
  ok:SetSize(100, 24)
  ok:SetPoint("BOTTOM", 0, 16)
  ok:SetText("Got it")
  ok:SetScript("OnClick", function() window:Hide() end)
  window:SetScript("OnHide", function() ClothFlipDB.seenVersion = ns.version end)
  if UISpecialFrames then table.insert(UISpecialFrames, "ClothFlipChanges") end -- Esc closes it
  window.ok = ok
end

function ns.ShowChanges(entries)
  entries = entries or ns.CHANGES
  if #entries == 0 then return end
  if not window then build() end
  local parts = {}
  for _, entry in ipairs(entries) do
    table.insert(parts, "|cffffd100" .. entry.version .. "|r")
    for _, line in ipairs(entry.lines) do table.insert(parts, "  - " .. line) end
    table.insert(parts, "")
  end
  window.title:SetText("ClothFlip " .. ns.version .. " - what's new")
  window.text:SetText(table.concat(parts, "\n"))
  window.content:SetHeight((window.text.GetStringHeight and window.text:GetStringHeight() or 200) + 8)
  window:Show()
end

-- At login, once per new version.
function ns.ShowNewChanges()
  if not ns.Newer(ns.version, ClothFlipDB.seenVersion) then return end
  local entries = ns.ChangesSince(ClothFlipDB.seenVersion)
  if #entries == 0 then
    ClothFlipDB.seenVersion = ns.version
    return
  end
  ns.ShowChanges(entries)
end
