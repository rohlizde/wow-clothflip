-- What the whole mailbox holds, added up: a panel beside the Inbox with the number of messages, all the gold, and
-- each kind of item with its icon, pieces and name. It only reads the mailbox; it never takes or opens anything.
-- Items sent cash on delivery are not yours until you pay, so they are left out and named in the last line.
-- Esc > Options > AddOns > ClothFlip > Mailbox, or /cf mail, switches it on or off.
local _, ns = ...

local WIDTH, ROW, TOP, MAX_ROWS = 250, 26, 34, 12
local COIN = "Interface\\Icons\\INV_Misc_Coin_01"
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"

local panel, page, category, hookedLetter
local offset = 0 -- rows scrolled past

-- { messages, waiting, money, cod, codMoney, items = { { id, name, icon, quality, link, count, messages } } }, the
-- most pieces first. waiting: messages the game has not sent yet, as it lists only so many at a time.
function ns.MailSummary()
  local shown, total = GetInboxNumItems()
  shown = shown or 0
  local sum = { messages = shown, waiting = math.max(0, (total or shown) - shown), money = 0, cod = 0, codMoney = 0,
                items = {} }
  local byKey = {}
  for i = 1, shown do
    local _, _, _, _, money, cod, _, attached = GetInboxHeaderInfo(i)
    sum.money = sum.money + (money or 0)
    if cod and cod > 0 then
      sum.cod, sum.codMoney = sum.cod + 1, sum.codMoney + cod
    elseif attached and attached > 0 then
      local here = {} -- kinds already seen in this message
      for slot = 1, _G.ATTACHMENTS_MAX_RECEIVE or 16 do
        local name, id, icon, count, quality = GetInboxItem(i, slot)
        if id then
          name = name or ns.ItemName(id)
          local key = id .. ":" .. name -- "of the Bear" and "of the Owl" share an id
          local item = byKey[key]
          if not item then
            item = { id = id, name = name, icon = icon, quality = quality, link = GetInboxItemLink(i, slot),
                     count = 0, messages = 0 }
            byKey[key] = item
            table.insert(sum.items, item)
          end
          item.count = item.count + math.max(1, count or 1)
          if not here[key] then
            here[key] = true
            item.messages = item.messages + 1
          end
        end
      end
    end
  end
  table.sort(sum.items, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
  end)
  return sum
end

local function messages(n) return n .. (n == 1 and " message" or " messages") end

-- Where you dragged it, else right of the mailbox (or of the opened letter, which sits there), else left of it.
local function place()
  local mail, at = _G.MailFrame, ClothFlipDB.mailPlace
  panel:ClearAllPoints()
  if at then return panel:SetPoint("TOPLEFT", mail, "TOPLEFT", at.x, at.y) end
  local letter = _G.OpenMailFrame
  local beside = letter and letter:IsShown() and letter or mail
  local right, left = beside:GetRight(), mail:GetLeft()
  if right and left and UIParent:GetWidth() - right < WIDTH + 6 and left >= WIDTH + 6 then
    panel:SetPoint("TOPRIGHT", mail, "TOPLEFT", -6, 0)
  else
    panel:SetPoint("TOPLEFT", beside, "TOPRIGHT", 6, 0)
  end
end

local function makeRow(i)
  local row = CreateFrame("Frame", nil, panel)
  row:SetSize(WIDTH - 16, ROW)
  row:SetPoint("TOPLEFT", 8, -TOP - (i - 1) * ROW)
  row:EnableMouse(true)
  row.stripe = row:CreateTexture(nil, "BACKGROUND")
  row.stripe:SetAllPoints()
  row.stripe:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.05 or 0)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(22, 22)
  row.icon:SetPoint("LEFT", 2, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- without the icon's own border
  row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.count:SetPoint("LEFT", 28, 0)
  row.count:SetWidth(48)
  row.count:SetJustifyH("RIGHT")
  row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.name:SetPoint("LEFT", 82, 0)
  row.name:SetWidth(WIDTH - 16 - 84)
  row.name:SetJustifyH("LEFT")
  row.name:SetWordWrap(false)
  row.money = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  row.money:SetPoint("LEFT", 32, 0)
  row:SetScript("OnEnter", function(self)
    local item = self.item
    if not item then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if item.link then GameTooltip:SetHyperlink(item.link) else GameTooltip:SetText(item.name) end
    GameTooltip:AddLine(("%d in %s"):format(item.count, messages(item.messages)), 0.56, 0.84, 1)
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return row
end

local function build()
  -- A child of the Inbox, so it goes away with it: on the Send Mail tab and when the mailbox closes.
  panel = CreateFrame("Frame", "ClothFlipMailbox", _G.InboxFrame, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(WIDTH, TOP + ROW)
  panel:SetClampedToScreen(true)
  if panel.SetBackdrop then
    panel:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 14,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    panel:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
    panel:SetBackdropBorderColor(0.6, 0.5, 0.3, 1)
  end
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  panel.title:SetPoint("TOPLEFT", 10, -11)
  panel.rule = panel:CreateTexture(nil, "ARTWORK")
  panel.rule:SetPoint("TOPLEFT", 8, -TOP + 4)
  panel.rule:SetPoint("TOPRIGHT", -8, -TOP + 4)
  panel.rule:SetHeight(1)
  panel.rule:SetColorTexture(0.6, 0.5, 0.3, 0.6)
  panel.note = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  panel.note:SetPoint("BOTTOMLEFT", 10, 9)
  panel.note:SetWidth(WIDTH - 20)
  panel.note:SetJustifyH("LEFT")
  panel.rows = {}
  panel:EnableMouseWheel(true)
  panel:SetScript("OnMouseWheel", function(_, delta)
    offset = offset - delta
    ns.RefreshMailbox()
  end)
  panel:EnableMouse(true)
  panel:SetMovable(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self:SetUserPlaced(false) -- ClothFlip keeps the place itself, relative to the mailbox
    local mail = _G.MailFrame
    if self:GetLeft() and mail:GetLeft() then
      ClothFlipDB.mailPlace = { x = self:GetLeft() - mail:GetLeft(), y = self:GetTop() - mail:GetTop() }
    end
    place()
  end)
end

function ns.RefreshMailbox()
  if not (_G.MailFrame and _G.InboxFrame) then return end
  local sum = ClothFlipDB.mailSummary and ns.MailSummary()
  if not sum or sum.messages == 0 then
    offset = 0
    if panel then panel:Hide() end
    return
  end
  if not panel then build() end
  local letter = _G.OpenMailFrame
  if letter and not hookedLetter then
    hookedLetter = true
    letter:HookScript("OnShow", place)
    letter:HookScript("OnHide", place)
  end
  place()

  local lines = {}
  if sum.money > 0 then table.insert(lines, { money = sum.money }) end
  for _, item in ipairs(sum.items) do table.insert(lines, item) end
  local visible = math.min(#lines, MAX_ROWS)
  offset = math.max(0, math.min(offset, #lines - visible))
  for i = 1, visible do
    local row, line = panel.rows[i] or makeRow(i), lines[i + offset]
    panel.rows[i] = row
    if line.money then
      row.item = nil
      row.icon:SetTexture(COIN)
      row.count:SetText("")
      row.name:SetText("")
      row.money:SetText(ns.Money(line.money))
    else
      row.item = line
      local color = line.quality and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[line.quality]
      row.icon:SetTexture(line.icon or UNKNOWN)
      row.count:SetText(line.count .. " x")
      row.name:SetText(color and color.hex and (color.hex .. line.name .. "|r") or line.name)
      row.money:SetText("")
    end
    row:Show()
  end
  for i = visible + 1, #panel.rows do panel.rows[i]:Hide() end

  local notes = {}
  if #lines == 0 then table.insert(notes, "No gold or items to take.") end
  if #lines > visible then
    table.insert(notes, ("Lines %d-%d of %d, scroll for the rest."):format(offset + 1, offset + visible, #lines))
  end
  if sum.cod > 0 then
    table.insert(notes, ("Not counted: %s cash on delivery, %s to pay."):format(messages(sum.cod),
      ns.Money(sum.codMoney)))
  end
  if sum.waiting > 0 then
    table.insert(notes, ("%s more to come once these are emptied."):format(messages(sum.waiting)))
  end
  panel.title:SetText("Mailbox  ·  " .. messages(sum.messages))
  panel.note:SetText(table.concat(notes, "\n"))
  local noteHeight = #notes > 0 and panel.note:GetStringHeight() + 8 or 0
  panel:SetHeight(TOP + visible * ROW + noteHeight + 8)
  panel:Show()
end

-- The game announces the inbox in bursts while mail is taken: one redraw for each burst.
local soon = false
local function refreshSoon()
  if soon then return end
  soon = true
  C_Timer.After(0.1, function()
    soon = false
    ns.RefreshMailbox()
  end)
end

local atMailbox = false
local events = CreateFrame("Frame")
for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "GET_ITEM_INFO_RECEIVED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "MAIL_SHOW" then
    atMailbox, offset = true, 0
  elseif event == "MAIL_CLOSED" then
    atMailbox = false
  end
  if atMailbox then refreshSoon() end
end)

function ns.SetMailSummary(on)
  ClothFlipDB.mailSummary = not not on
  if page then page.toggle:SetChecked(ClothFlipDB.mailSummary) end
  ns.RefreshMailbox()
  ns.Print("mailbox summary " .. (ClothFlipDB.mailSummary and "shown beside the Inbox." or "hidden."))
end

-- The Mailbox settings page.
local function buildPage()
  page = CreateFrame("Frame", "ClothFlipMailOptions")
  page.name = "Mailbox"
  page.parent = "ClothFlip"
  local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("ClothFlip - mailbox")
  page.toggle = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
  page.toggle:SetPoint("TOPLEFT", 12, -44)
  page.toggle:SetScript("OnClick", function(self) ns.SetMailSummary(self:GetChecked()) end)
  local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  label:SetPoint("LEFT", page.toggle, "RIGHT", 4, 0)
  label:SetText("Show what the whole mailbox holds beside the Inbox")
  local about = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  about:SetPoint("TOPLEFT", 16, -78)
  about:SetWidth(560)
  about:SetJustifyH("LEFT")
  about:SetText("A panel beside the Inbox adds up every message: all the gold, and the pieces of each item. "
    .. "Cash on delivery items are not counted. Drag the panel by its title to move it; /cf mail reset puts it back. "
    .. "/cf mail on or /cf mail off does the same as this box.")
  page:SetScript("OnShow", function() page.toggle:SetChecked(ClothFlipDB.mailSummary) end)
  if ns.settingsCategory and Settings and Settings.RegisterCanvasLayoutSubcategory then
    category = Settings.RegisterCanvasLayoutSubcategory(ns.settingsCategory, page, "Mailbox")
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(page)
  end
end

function ns.BuildMailSettings()
  if not page then buildPage() end
end

function ns.MailCommand(rest)
  rest = (rest or ""):lower()
  if rest == "on" or rest == "off" then return ns.SetMailSummary(rest == "on") end
  if rest == "reset" then
    ClothFlipDB.mailPlace = nil
    if panel then place() end
    return ns.Print("mailbox summary back beside the Inbox.")
  end
  if not page then buildPage() end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(page)
    InterfaceOptionsFrame_OpenToCategory(page)
  end
end
