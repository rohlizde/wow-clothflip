-- The parts every ClothFlip window is made of: one font, one set of colours, and the title, button, box, list,
-- icon, table and chart built from them. A window takes its parts from here and never sets a colour or a font of
-- its own, so the whole addon looks the same and a change of look is made in this file only.
-- The Statistics page uses it since 2.5.0; docs/style/README.md is the plan for the other windows.
local _, ns = ...
local UI = {}
ns.UI = UI

UI.COLOR = {
  gold = { 1, 0.82, 0 }, text = { 0.95, 0.94, 0.9 }, dim = { 0.72, 0.69, 0.63 }, off = { 0.45, 0.43, 0.4 },
  loss = { 1, 0.48, 0.4 }, bar = { 0.79, 0.6, 0.12 }, panel = { 0.13, 0.115, 0.09 }, line = { 0.29, 0.26, 0.22 },
  edge = { 0.55, 0.45, 0.26 }, stripe = { 1, 1, 1, 0.04 }, hover = { 1, 0.82, 0, 0.1 },
}
-- Button faces, bottom colour then top colour.
local FACE = {
  normal = { { 0.26, 0.05, 0.03 }, { 0.42, 0.1, 0.07 } },
  selected = { { 0.35, 0.27, 0.06 }, { 0.54, 0.42, 0.09 } },
  off = { { 0.15, 0.14, 0.12 }, { 0.17, 0.16, 0.13 } },
  list = { { 0.13, 0.115, 0.09 }, { 0.17, 0.155, 0.125 } },
}

-- The game's own plain font (Arial Narrow, or what this language uses in its place), in three sizes.
local fonts = {}
local SIZES = { small = 12, normal = 14, large = 18 }

local function font(size)
  if not fonts[size] then
    local path = _G.NumberFontNormal and _G.NumberFontNormal:GetFont() or "Fonts\\ARIALN.TTF"
    local f = CreateFont("ClothFlipFont" .. size)
    f:SetFont(path, SIZES[size], "")
    f:SetShadowColor(0, 0, 0, 1)
    f:SetShadowOffset(1, -1)
    fonts[size] = f
  end
  return fonts[size]
end

local function paint(texture, color)
  texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

local function gradient(texture, face)
  local low, high = face[1], face[2]
  if CreateColor and texture.SetGradient then
    texture:SetColorTexture(1, 1, 1, 1)
    if pcall(texture.SetGradient, texture, "VERTICAL", CreateColor(low[1], low[2], low[3], 1),
        CreateColor(high[1], high[2], high[3], 1)) then
      return
    end
  end
  paint(texture, high)
end

-- A line of one pixel around a frame.
function UI.Border(frame, color)
  local lines = rawget(frame, "border") or {}
  frame.border = lines
  for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
      { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local line = lines[i] or frame:CreateTexture(nil, "BORDER")
    lines[i] = line
    line:SetPoint(side[1])
    line:SetPoint(side[2])
    if i <= 2 then line:SetHeight(1) else line:SetWidth(1) end
    paint(line, color or UI.COLOR.line)
  end
end

function UI.Text(parent, size, color, justify)
  local t = parent:CreateFontString(nil, "OVERLAY")
  t:SetFontObject(font(size or "normal"))
  local c = UI.COLOR[color or "text"]
  t:SetTextColor(c[1], c[2], c[3])
  t:SetJustifyH(justify or "LEFT")
  t:SetWordWrap(false)
  return t
end

function UI.Color(text, name)
  local c = UI.COLOR[name]
  return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, text)
end

-- Money with the game's coins; a loss is red with a minus sign.
function UI.Money(copper)
  if copper < 0 then return UI.Color("-", "loss") .. UI.Color(ns.Money(-copper), "loss") end
  return ns.Money(copper)
end

-- Money in few letters, for a chart: "2g 61s 20c", "-8s 80c".
function UI.ShortMoney(copper)
  local sign = copper < 0 and "-" or ""
  copper = math.abs(copper)
  local parts = {}
  for _, p in ipairs({ { math.floor(copper / 10000), "g" }, { math.floor(copper / 100) % 100, "s" },
      { copper % 100, "c" } }) do
    if p[1] > 0 then table.insert(parts, p[1] .. p[2]) end
  end
  return sign .. (#parts > 0 and table.concat(parts, " ") or "0c")
end

-- A button. SetSelected marks the one of a group that is on; SetOn(false) greys it.
function UI.Button(parent, text, width, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, 24)
  b.face = b:CreateTexture(nil, "BACKGROUND")
  b.face:SetAllPoints()
  UI.Border(b, UI.COLOR.edge)
  b.label = UI.Text(b, "normal", "gold", "CENTER")
  b.label:SetPoint("CENTER")
  b.label:SetText(text)
  local glow = b:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints()
  glow:SetColorTexture(1, 1, 1, 0.12)
  b.on, b.selected = true, false
  local function look()
    gradient(b.face, not b.on and FACE.off or b.selected and FACE.selected or FACE.normal)
    local c = UI.COLOR[not b.on and "off" or b.selected and "text" or "gold"]
    b.label:SetTextColor(c[1], c[2], c[3])
  end
  function b.SetSelected(_, selected) b.selected = selected; look() end
  function b.SetOn(_, on)
    b.on = on
    if on then b:Enable() else b:Disable() end
    look()
  end
  b:SetScript("OnClick", function(self, which) if b.on then onClick(self, which) end end)
  look()
  return b
end

-- A row of buttons, one selected: choices = { { key, text, width } }. group:Select(key) marks it.
function UI.Group(parent, choices, onPick)
  local group = CreateFrame("Frame", nil, parent)
  group.buttons = {}
  local x = 0
  for _, choice in ipairs(choices) do
    local key = choice[1]
    local b = UI.Button(group, choice[2], choice[3], function() onPick(key) end)
    b:SetPoint("LEFT", x, 0)
    group.buttons[key] = b
    x = x + choice[3] + 4
  end
  group:SetSize(x - 4, 24)
  function group.Select(_, key)
    for k, b in pairs(group.buttons) do b:SetSelected(k == key) end
  end
  return group
end

-- A small box with a label, a value, and a line of detail under it.
function UI.Box(parent, label, width)
  local box = CreateFrame("Frame", nil, parent)
  box:SetSize(width, 58)
  local back = box:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  paint(back, UI.COLOR.panel)
  UI.Border(box)
  box.label = UI.Text(box, "small", "dim")
  box.label:SetPoint("TOPLEFT", 8, -6)
  box.label:SetText(label)
  box.value = UI.Text(box, "normal", "text")
  box.value:SetPoint("TOPLEFT", 8, -21)
  box.value:SetWidth(width - 12)
  box.detail = UI.Text(box, "small", "dim")
  box.detail:SetPoint("TOPLEFT", 8, -39)
  function box.Set(_, value, detail)
    box.value:SetText(value)
    box.detail:SetText(detail or "")
  end
  return box
end

-- The game's icon of an item, with a line in the colour of the item's quality.
function UI.Icon(parent, size)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(size, size)
  holder.picture = holder:CreateTexture(nil, "ARTWORK")
  holder.picture:SetPoint("TOPLEFT", 1, -1)
  holder.picture:SetPoint("BOTTOMRIGHT", -1, 1)
  holder.picture:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- without the grey edge drawn into every icon
  function holder.SetItem(_, id)
    local iconOf = (C_Item and C_Item.GetItemIconByID) or _G.GetItemIcon
    local qualityOf = C_Item and C_Item.GetItemQualityByID
    if id then
      holder.picture:SetTexture(iconOf and iconOf(id))
      local quality = qualityOf and qualityOf(id)
      local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
      UI.Border(holder, c and { c.r, c.g, c.b } or UI.COLOR.dim)
    end
    holder:SetShown(id ~= nil)
  end
  return holder
end

-- A list that opens under a button. SetChoices({ { key, text, item } }); the wheel scrolls a long list.
local LIST_ROWS, LIST_ROW = 14, 22

function UI.Dropdown(parent, width, onPick)
  local d = UI.Button(parent, "", width, function(self) self:Toggle() end)
  d.choices, d.offset, d.rows = {}, 0, {}
  gradient(d.face, FACE.list)
  d.label:ClearAllPoints()
  d.label:SetPoint("LEFT", 28, 0)
  d.label:SetPoint("RIGHT", -20, 0)
  d.label:SetJustifyH("LEFT")
  d.label:SetTextColor(unpack(UI.COLOR.text))
  d.icon = UI.Icon(d, 18)
  d.icon:SetPoint("LEFT", 5, 0)
  local arrow = d:CreateTexture(nil, "ARTWORK")
  arrow:SetSize(16, 16)
  arrow:SetPoint("RIGHT", -3, 0)
  arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")

  local list = CreateFrame("Frame", nil, d)
  d.list = list
  list:SetFrameStrata("FULLSCREEN_DIALOG")
  list:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -2)
  list:SetWidth(width)
  list:EnableMouse(true)
  local back = list:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0.07, 0.06, 0.05, 0.98)
  UI.Border(list, UI.COLOR.edge)
  list:Hide()

  local function fill()
    local shown = math.min(#d.choices, LIST_ROWS)
    d.offset = math.max(0, math.min(d.offset, #d.choices - shown))
    for i = 1, shown do
      local row = d.rows[i]
      if not row then
        row = CreateFrame("Button", nil, list)
        row:SetSize(width - 4, LIST_ROW)
        row:SetPoint("TOPLEFT", 2, -2 - (i - 1) * LIST_ROW)
        local hover = row:CreateTexture(nil, "HIGHLIGHT")
        hover:SetAllPoints()
        paint(hover, UI.COLOR.hover)
        row.icon = UI.Icon(row, 16)
        row.icon:SetPoint("LEFT", 5, 0)
        row.text = UI.Text(row, "normal")
        row.text:SetPoint("LEFT", 26, 0)
        row:SetScript("OnClick", function(self)
          list:Hide()
          onPick(self.key)
        end)
        d.rows[i] = row
      end
      local choice = d.choices[i + d.offset]
      row.key = choice[1]
      row.text:SetText(choice[2])
      row.icon:SetItem(choice[3])
      row:Show()
    end
    for i = shown + 1, #d.rows do d.rows[i]:Hide() end
    list:SetHeight(shown * LIST_ROW + 4)
  end
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, delta)
    d.offset = d.offset - delta
    fill()
  end)
  d:SetScript("OnHide", function() list:Hide() end)

  function d.Toggle() if list:IsShown() then list:Hide() else fill(); list:Show() end end
  function d.SetChoices(_, choices, current)
    d.choices = choices
    for _, choice in ipairs(choices) do
      if choice[1] == current then
        d.label:SetText(choice[2])
        d.icon:SetItem(choice[3])
      end
    end
    if list:IsShown() then fill() end
  end
  return d
end

-- A table: columns = { { text, right edge or left edge x, "LEFT" | "RIGHT" } }.
-- table:Fill(rows): each row { cells = {}, item = id of the icon, indent, total, onRight, tip }.
-- The mouse wheel, or the two small buttons, move through rows that do not fit.
local ROW = 22

function UI.Table(parent, width)
  local t = CreateFrame("Frame", nil, parent)
  t:SetWidth(width)
  t.heads, t.lines, t.rows, t.offset, t.visible = {}, {}, {}, 0, 10
  t.rule = t:CreateTexture(nil, "ARTWORK")
  t.rule:SetPoint("TOPLEFT", 0, -20)
  t.rule:SetSize(width, 1)
  paint(t.rule, UI.COLOR.line)
  t.empty = UI.Text(t, "normal", "dim")
  t.empty:SetPoint("TOPLEFT", 4, -28)
  t.place = UI.Text(t, "small", "dim", "RIGHT")

  local function cell(owner, i, size, color)
    local c = t.columns[i]
    local text = owner[i]
    if not text then
      text = UI.Text(owner.frame, size, color)
      owner[i] = text
    end
    text:ClearAllPoints()
    text:SetJustifyH(c[3])
    if c[3] == "LEFT" then text:SetPoint("LEFT", c[2], 0) else text:SetPoint("RIGHT", owner.frame, "LEFT", c[2], 0) end
    return text
  end

  local head = CreateFrame("Frame", nil, t)
  head:SetPoint("TOPLEFT")
  head:SetSize(width, 20)
  t.heads.frame = head

  local function line(i)
    local l = t.lines[i]
    if l then return l end
    local f = CreateFrame("Button", nil, t)
    f:SetSize(width, ROW)
    f:SetPoint("TOPLEFT", 0, -21 - (i - 1) * ROW)
    f:RegisterForClicks("RightButtonUp")
    l = { frame = f }
    f.stripe = f:CreateTexture(nil, "BACKGROUND")
    f.stripe:SetAllPoints()
    f.top = f:CreateTexture(nil, "ARTWORK")
    f.top:SetPoint("TOPLEFT")
    f.top:SetSize(width, 1)
    paint(f.top, UI.COLOR.edge)
    local hover = f:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    paint(hover, UI.COLOR.hover)
    l.icon = UI.Icon(f, 18)
    f:SetScript("OnClick", function() if l.row and l.row.onRight then l.row.onRight() end end)
    f:SetScript("OnEnter", function(self)
      if not (l.row and l.row.tip) then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
      for n, text in ipairs(l.row.tip) do
        if n == 1 then GameTooltip:AddLine(text) else GameTooltip:AddLine(text, 1, 1, 1, true) end
      end
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t.lines[i] = l
    return l
  end

  local function draw()
    local shown = math.min(#t.rows, t.visible)
    t.offset = math.max(0, math.min(t.offset, #t.rows - shown))
    for i = 1, shown do
      local l, row = line(i), t.rows[i + t.offset]
      l.row = row
      l.icon:ClearAllPoints()
      l.icon:SetPoint("LEFT", t.iconAt + (row.indent and 14 or 0), 0)
      l.icon:SetItem(row.item)
      for c = 1, math.max(#t.columns, #l) do
        if t.columns[c] then
          local text = cell(l, c, "normal")
          if c == t.iconColumn then
            text:SetPoint("LEFT", t.columns[c][2] + (row.item and 24 or 0) + (row.indent and 14 or 0), 0)
          end
          local color = UI.COLOR[row.total and "gold" or row.indent and c == t.iconColumn and "dim" or "text"]
          text:SetTextColor(color[1], color[2], color[3])
          text:SetText(row.cells[c] or "")
        else
          l[c]:SetText("")
        end
      end
      if (i + t.offset) % 2 == 0 then paint(l.frame.stripe, UI.COLOR.stripe) end
      l.frame.stripe:SetShown((i + t.offset) % 2 == 0)
      l.frame.top:SetShown(row.total or false)
      l.frame:Show()
    end
    for i = shown + 1, #t.lines do t.lines[i].frame:Hide() end
    local more = #t.rows > t.visible
    t.place:SetText(more and ("%d to %d of %d"):format(t.offset + 1, t.offset + shown, #t.rows) or "")
    t.up:SetShown(more)
    t.down:SetShown(more)
    t.up:SetOn(t.offset > 0)
    t.down:SetOn(t.offset + shown < #t.rows)
  end

  local function move(by)
    t.offset = t.offset + by
    draw()
  end
  t.down = UI.Button(t, "v", 24, function() move(t.visible) end)
  t.up = UI.Button(t, "^", 24, function() move(-t.visible) end)
  t.down:SetPoint("BOTTOMRIGHT", 0, 0)
  t.up:SetPoint("RIGHT", t.down, "LEFT", -4, 0)
  t.place:SetPoint("RIGHT", t.up, "LEFT", -8, 0)
  t:EnableMouseWheel(true)
  t:SetScript("OnMouseWheel", function(_, delta) move(-3 * delta) end)

  -- iconColumn: the column with the item's icon before its text.
  function t.SetColumns(_, columns, iconColumn)
    if t.columns ~= columns then t.offset = 0 end
    t.columns, t.iconColumn, t.iconAt = columns, iconColumn, columns[iconColumn][2]
    for i = 1, math.max(#columns, #t.heads) do
      if columns[i] then cell(t.heads, i, "normal", "gold"):SetText(columns[i][1]) else t.heads[i]:SetText("") end
    end
  end

  function t.SetRoom(_, height)
    t:SetHeight(height)
    t.visible = math.max(3, math.floor((height - 21 - 26) / ROW))
  end

  function t.Fill(_, rows, nothing)
    t.rows = rows
    t.empty:SetText(#rows == 0 and nothing or "")
    draw()
  end
  return t
end

-- Bars from a zero line, gold up and red down. chart:Fill({ { value, label, tip, faded } }).
function UI.Chart(parent, width, height)
  local chart = CreateFrame("Frame", nil, parent)
  chart:SetSize(width, height)
  chart.bars = {}
  chart.zero = chart:CreateTexture(nil, "ARTWORK")
  chart.zero:SetHeight(1)
  paint(chart.zero, UI.COLOR.edge)

  local function bar(i)
    local b = chart.bars[i]
    if b then return b end
    b = CreateFrame("Frame", nil, chart)
    b:EnableMouse(true)
    b.fill = b:CreateTexture(nil, "ARTWORK")
    b.label = UI.Text(b, "small", "dim", "CENTER")
    b.label:SetPoint("BOTTOM", 0, 0)
    b.amount = UI.Text(b, "small", "text", "CENTER")
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(self.tip)
      GameTooltip:AddLine(UI.Money(self.value), 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    chart.bars[i] = b
    return b
  end

  function chart.Fill(_, data)
    local high, low, best, worst = 0, 0, nil, nil
    for i, d in ipairs(data) do
      if d.value > high then high, best = d.value, i end
      if d.value < low then low, worst = d.value, i end
    end
    local bottom = 18 + (low < 0 and 14 or 0)            -- the day names, and the amount under a loss
    local room = height - bottom - 16                    -- the amount above the highest bar
    local scale = high - low > 0 and room / (high - low) or 0
    local zero, slot = bottom - low * scale, width / #data
    chart.zero:ClearAllPoints()
    chart.zero:SetPoint("BOTTOMLEFT", 0, zero)
    chart.zero:SetWidth(width)
    for i, d in ipairs(data) do
      local b = bar(i)
      b.value, b.tip = d.value, d.tip
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", (i - 1) * slot, 0)
      b:SetSize(slot, height)
      b.label:SetText(d.label)
      local tall = math.max(math.abs(d.value) * scale, 2)
      b.fill:ClearAllPoints()
      b.fill:SetPoint(d.value < 0 and "TOP" or "BOTTOM", b, "BOTTOM", 0, zero)
      b.fill:SetSize(math.min(slot - 4, 40), tall)
      paint(b.fill, UI.COLOR[d.value < 0 and "loss" or "bar"])
      b.fill:SetAlpha(d.faded and 0.45 or 1)
      b.fill:SetShown(d.value ~= 0)
      b.amount:ClearAllPoints()
      if d.value < 0 then
        b.amount:SetPoint("TOP", b, "BOTTOM", 0, zero - tall - 1)
      else
        b.amount:SetPoint("BOTTOM", b, "BOTTOM", 0, zero + tall + 2)
      end
      -- Many bars: only the best and the worst carry their amount; the others show it under the mouse.
      b.amount:SetText(d.value ~= 0 and (#data <= 12 or i == best or i == worst) and UI.ShortMoney(d.value) or "")
      b:Show()
    end
    for i = #data + 1, #chart.bars do chart.bars[i]:Hide() end
  end
  return chart
end

-- A question before something that cannot be undone.
function UI.Ask(key, text, onYes)
  local name = "CLOTHFLIP_" .. key
  StaticPopupDialogs[name] = {
    text = text, button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true, OnAccept = onYes,
  }
  StaticPopup_Show(name)
end
