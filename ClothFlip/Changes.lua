-- What changed in each version, newest first. After an update, the first login shows what is new since the version
-- you last saw, once (/cf changes shows it again). The README's "Changes" section says the same.
local _, ns = ...
local UI = ns.UI

ns.CHANGES = {
  { version = "2.8.0", lines = {
    "Statistics: the columns no longer run into each other. Money is rounded to fit, to whole silver from 1 gold "
      .. "and to whole gold from 1000 gold; hover a row or a box for the full amount. A long item name is cut short.",
    "A ClothFlip button on the minimap: click it for a menu with Statistics, the settings pages and this window. "
      .. "Drag it along the edge of the minimap to move it.",
    "/cf minimap hides the button, or shows it again.",
  } },
  { version = "2.7.0", lines = {
    "One look for every ClothFlip window: the auction house panel, the reagent list, the settings pages, the crafting "
      .. "time, the mailbox and this window now match the Statistics page, with the icon of each item.",
    "The Buy button is green when a press buys, and grey at all other times.",
    "The first press of the Reagents button after a login opens the list; it needed two.",
    "Nothing else changed in what the buttons, commands and settings do.",
  } },
  { version = "2.6.0", lines = {
    "Statistics: Esc > Options > AddOns > ClothFlip > Statistics, or /cf stats. What you bought with ClothFlip, "
      .. "crafted from it and sold to vendors, the profit and the crafting time: per day, week, month and all time, "
      .. "for one material or all.",
    "It counts from now on; earlier purchases are not known. /cf stats reset starts again.",
    "A purchase the game confirms just after you close the auction house, or pick another item, is no longer lost.",
  } },
  { version = "2.5.0", lines = {
    "Mailbox summary: a panel beside the Inbox adds up every message, with all the gold and each item's icon, "
      .. "pieces and name. Hover an item for its tooltip; drag the panel by its title to move it.",
    "Switch it off or on in Esc > Options > AddOns > ClothFlip > Mailbox, or /cf mail off and /cf mail on.",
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
  window = UI.Window("ClothFlipChanges", UIParent, "", 420, 300, { close = true, moved = function() end })
  window:SetPoint("CENTER", 0, 80)
  local scroll = UI.Scroll(window, 374)
  scroll:SetPoint("TOPLEFT", 14, -UI.BAR - 10)
  scroll:SetPoint("BOTTOMRIGHT", -30, 46)
  window.scroll = scroll
  window.text = UI.Paragraph(scroll.content, 374, "normal", "text")
  window.text:SetPoint("TOPLEFT")
  window.ok = UI.Button(window, "Got it", 90, function() window:Hide() end)
  window.ok:SetPoint("BOTTOM", 0, 12)
  window:SetScript("OnHide", function() ClothFlipDB.seenVersion = ns.version end)
  if UISpecialFrames then table.insert(UISpecialFrames, "ClothFlipChanges") end -- Esc closes it
end

function ns.ShowChanges(entries)
  entries = entries or ns.CHANGES
  if #entries == 0 then return end
  if not window then build() end
  local parts = {}
  for _, entry in ipairs(entries) do
    table.insert(parts, UI.Color(entry.version, "gold"))
    for _, line in ipairs(entry.lines) do table.insert(parts, "  - " .. line) end
    table.insert(parts, "")
  end
  window.title:SetText("ClothFlip " .. ns.version .. " - what's new")
  window.text:SetText(table.concat(parts, "\n"))
  window.scroll:SetLength(window.text:GetStringHeight() + 8)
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
