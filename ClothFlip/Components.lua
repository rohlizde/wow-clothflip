-- The parts every ClothFlip window is made of: one font, one set of colours, and the window, page, button, box, list,
-- icon, table and chart built from them. A window takes its parts from here and never sets a colour, font or border
-- of its own (spec/style_spec.lua checks that), so a change of look is made in this file only.
-- The parts and what each is for: docs/style/README.md.
local _, ns = ...
local UI = {}
ns.UI = UI

UI.COLOR = {
  gold = { 1, 0.82, 0 }, text = { 0.95, 0.94, 0.9 }, dim = { 0.72, 0.69, 0.63 }, off = { 0.45, 0.43, 0.4 },
  loss = { 1, 0.48, 0.4 }, bar = { 0.79, 0.6, 0.12 }, panel = { 0.13, 0.115, 0.09 }, line = { 0.29, 0.26, 0.22 },
  edge = { 0.55, 0.45, 0.26 }, stripe = { 1, 1, 1, 0.04 }, hover = { 1, 0.82, 0, 0.1 },
  good = { 0.44, 0.88, 0.44 }, window = { 0.082, 0.075, 0.06, 0.97 }, title = { 0.17, 0.145, 0.1 },
  field = { 0.05, 0.047, 0.04 }, ready = { 0.09, 0.2, 0.1 }, picked = { 0.35, 0.27, 0.08 }, alert = { 0.1, 0.9, 0.2 },
}
-- Button faces, bottom colour then top colour.
local FACE = {
  normal = { { 0.26, 0.05, 0.03 }, { 0.42, 0.1, 0.07 } },
  selected = { { 0.35, 0.27, 0.06 }, { 0.54, 0.42, 0.09 } },
  off = { { 0.15, 0.14, 0.12 }, { 0.17, 0.16, 0.13 } },
  go = { { 0.09, 0.31, 0.1 }, { 0.18, 0.54, 0.21 } },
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

local function ground(frame, color, layer, sublevel)
  local texture = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel)
  texture:SetAllPoints()
  paint(texture, color)
  return texture
end

local function ink(text, name)
  local c = UI.COLOR[name]
  text:SetTextColor(c[1], c[2], c[3])
end

-- A texture that breathes between two strengths while on, and is not there while off.
local function pulse(texture, low, high, seconds)
  texture:SetAlpha(0)
  local group = texture:CreateAnimationGroup()
  group:SetLooping("BOUNCE")
  local fade = group:CreateAnimation("Alpha")
  fade:SetFromAlpha(low)
  fade:SetToAlpha(high)
  fade:SetDuration(seconds)
  return function(on)
    if on then return group:Play() end
    group:Stop()
    texture:SetAlpha(0)
  end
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
  ink(t, color or "text")
  t:SetJustifyH(justify or "LEFT")
  t:SetWordWrap(false)
  return t
end

-- Text of several lines.
function UI.Paragraph(parent, width, size, color, justify)
  local t = UI.Text(parent, size, color, justify)
  t:SetWidth(width)
  t:SetWordWrap(true)
  t:SetSpacing(2)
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

-- An amount for a place with little room: whole silver from 1 gold, whole gold from 1000 gold.
function UI.Round(copper)
  local size = math.abs(copper)
  local unit = size >= 1000 * 10000 and 10000 or size >= 10000 and 100 or 1
  size = math.floor(size / unit + 0.5) * unit
  return copper < 0 and -size or size
end

-- Money rounded so, for a table or a box. The full amount belongs in the tooltip of the place.
function UI.RoundMoney(copper)
  return UI.Money(UI.Round(copper))
end

-- Money as it is typed into a price box: "1g20s", nothing for no price.
function UI.PriceText(copper)
  if not copper then return "" end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  return (g > 0 and g .. "g" or "") .. (s > 0 and s .. "s" or "") .. (c > 0 and c .. "c" or "")
end

-- Money in few letters, for a chart, rounded as above: "61s 20c", "2g 61s", "1250g", "-8s 80c".
function UI.ShortMoney(copper)
  local sign = copper < 0 and "-" or ""
  copper = math.abs(UI.Round(copper))
  local parts = {}
  for _, p in ipairs({ { math.floor(copper / 10000), "g" }, { math.floor(copper / 100) % 100, "s" },
      { copper % 100, "c" } }) do
    if p[1] > 0 then table.insert(parts, p[1] .. p[2]) end
  end
  return sign .. (#parts > 0 and table.concat(parts, " ") or "0c")
end

-- The game's tooltip beside a frame while the mouse is on it: write(tooltip) fills it, and returns false for none.
function UI.Hover(frame, write)
  frame:EnableMouse(true)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if write(GameTooltip) ~= false then GameTooltip:Show() end
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.Tip(frame, text)
  UI.Hover(frame, function(tooltip) tooltip:SetText(text) end)
end

-- A name in the colour of the item's quality.
function UI.QualityName(name, quality)
  local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  return color and color.hex and color.hex .. name .. "|r" or name
end

-- A button. SetSelected marks the one of a group that is on; SetOn(false) greys it and takes no clicks.
-- SetGo(true): green and glowing, a press does the thing now; SetGo(false): grey, but a press still answers.
function UI.Button(parent, text, width, onClick, height)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width, height or 24)
  b.face = b:CreateTexture(nil, "BACKGROUND")
  b.face:SetAllPoints()
  UI.Border(b, UI.COLOR.edge)
  b.label = UI.Text(b, "normal", "gold", "CENTER")
  b.label:SetPoint("CENTER")
  local shine = b:CreateTexture(nil, "HIGHLIGHT")
  shine:SetAllPoints()
  shine:SetColorTexture(1, 1, 1, 0.12)
  b.on, b.selected = true, false
  local go, glow
  local function look()
    b.look = (not b.on or go == false) and "off" or go and "go" or b.selected and "selected" or "normal"
    gradient(b.face, FACE[b.look])
    ink(b.label, b.look == "off" and "off" or b.look == "normal" and "gold" or "text")
  end
  -- A text too long for the button is written smaller.
  function b.SetText(_, t)
    b.label:SetFontObject(font("normal"))
    b.label:SetText(t)
    if b.label:GetStringWidth() > width - 8 then b.label:SetFontObject(font("small")) end
  end
  function b.GetText() return b.label:GetText() end
  function b.SetSelected(_, selected) b.selected = selected; look() end
  function b.SetOn(_, on)
    b.on = on
    if on then b:Enable() else b:Disable() end
    look()
  end
  function b.SetGo(_, now)
    if go == now then return end
    if not glow then
      local light = b:CreateTexture(nil, "OVERLAY")
      light:SetPoint("TOPLEFT", -5, 5)
      light:SetPoint("BOTTOMRIGHT", 5, -5)
      paint(light, UI.COLOR.alert)
      light:SetBlendMode("ADD")
      glow = pulse(light, 0.08, 0.4, 0.3)
    end
    go = now
    glow(now)
    look()
  end
  b:SetScript("OnClick", function(self, which) if b.on then onClick(self, which) end end)
  b:SetText(text)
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

-- A small box with a label, a value, and a line of detail under it. tip: a line for the tooltip, or none.
function UI.Box(parent, label, width)
  local box = CreateFrame("Frame", nil, parent)
  box:SetSize(width, 58)
  ground(box, UI.COLOR.panel)
  UI.Border(box)
  box.label = UI.Text(box, "small", "dim")
  box.label:SetPoint("TOPLEFT", 8, -6)
  box.label:SetText(label)
  box.value = UI.Text(box, "normal", "text")
  box.value:SetPoint("TOPLEFT", 8, -21)
  box.value:SetWidth(width - 12)
  box.detail = UI.Text(box, "small", "dim")
  box.detail:SetPoint("TOPLEFT", 8, -39)
  function box.Set(_, value, detail, tip)
    box.value:SetText(value)
    box.detail:SetText(detail or "")
    box.tip = tip
  end
  UI.Hover(box, function(tooltip)
    if not box.tip then return false end
    tooltip:SetText(label)
    tooltip:AddLine(box.tip, 1, 1, 1)
  end)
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
  -- A picture that is not an item's, or one the game gave with the item; quality may be nil.
  function holder.SetPicture(_, texture, quality)
    local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    holder.picture:SetTexture(texture)
    UI.Border(holder, c and { c.r, c.g, c.b } or UI.COLOR.dim)
    holder:Show()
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
  ground(list, UI.COLOR.window)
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

-- A table: columns = { { text, right edge or left edge x, "LEFT" | "RIGHT", room } }.
-- room: the width a "LEFT" column has, icon included; a longer text is cut, with dots. A "RIGHT" column has the room
-- up to the column before it; a longer text is written smaller.
-- table:Fill(rows): each row { cells = {}, item = id of the icon, indent, total, onRight, tip }.
-- The mouse wheel, or the two small buttons, move through rows that do not fit.
local ROW, GAP = 22, 6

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
    text:SetWidth(c[3] == "LEFT" and c[4] or 0) -- 0: as wide as the text
    if c[3] == "LEFT" then text:SetPoint("LEFT", c[2], 0) else text:SetPoint("RIGHT", owner.frame, "LEFT", c[2], 0) end
    return text
  end

  -- The room of a "RIGHT" column, or nil when the column before it has no end.
  local function room(i)
    local c, before = t.columns[i], t.columns[i - 1]
    if c[3] ~= "RIGHT" or not before then return nil end
    local edge = before[3] == "RIGHT" and before[2] or before[4] and before[2] + before[4]
    return edge and c[2] - edge - GAP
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
            local taken = (row.item and 24 or 0) + (row.indent and 14 or 0)
            text:SetPoint("LEFT", t.columns[c][2] + taken, 0)
            if t.columns[c][4] then text:SetWidth(t.columns[c][4] - taken) end
          end
          text:SetFontObject(font("normal"))
          text:SetText(row.cells[c] or "")
          local most = room(c)
          if most and text:GetStringWidth() > most then text:SetFontObject(font("small")) end
          text:SetJustifyH(t.columns[c][3]) -- a font brings its own side and colour: set ours after it
          local color = UI.COLOR[row.total and "gold" or row.indent and c == t.iconColumn and "dim" or "text"]
          text:SetTextColor(color[1], color[2], color[3])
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

-- ── Windows and pages (2.7) ──────────────────────────────────────────────────────────────────────────────────

-- The frame of a window: dark, with the game's rounded thin edge in ClothFlip's brown.
function UI.Panel(name, parent, width, height)
  local p = CreateFrame("Frame", name, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  p:SetSize(width, height)
  local back, edge = UI.COLOR.window, UI.COLOR.edge
  if p.SetBackdrop then
    p:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    p:SetBackdropColor(back[1], back[2], back[3], back[4])
    p:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
  else
    ground(p, back)
    UI.Border(p, edge)
  end
  return p
end

-- A short list to pick from, beside the frame that opens it: choices = { { text, run, colour or nil } }.
-- menu:Toggle(frame) opens it under that frame, or closes it. A pick, a click elsewhere or Escape closes it too.
function UI.Menu(name, title, choices)
  local menu = UI.Panel(name, UIParent, 150, 37 + #choices * LIST_ROW)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetClampedToScreen(true)
  menu:EnableMouse(true)
  menu:Hide()
  local head = UI.Text(menu, "normal", "gold")
  head:SetPoint("TOPLEFT", 12, -9)
  head:SetText(title)
  local rule = menu:CreateTexture(nil, "ARTWORK")
  rule:SetPoint("TOPLEFT", 6, -28)
  rule:SetPoint("TOPRIGHT", -6, -28)
  rule:SetHeight(1)
  paint(rule, UI.COLOR.line)
  menu.rows = {}
  local width = head:GetStringWidth()
  for i, choice in ipairs(choices) do
    local row = CreateFrame("Button", nil, menu)
    row:SetPoint("TOPLEFT", 5, -31 - (i - 1) * LIST_ROW)
    ground(row, UI.COLOR.hover, "HIGHLIGHT")
    row.text = UI.Text(row, "normal", choice[3])
    row.text:SetPoint("LEFT", 7, 0)
    row.text:SetText(choice[1])
    row:SetScript("OnClick", function()
      menu:Hide()
      choice[2]()
    end)
    width = math.max(width, row.text:GetStringWidth())
    menu.rows[i] = row
  end
  width = math.max(150, math.ceil(width) + 28)
  menu:SetWidth(width)
  for _, row in ipairs(menu.rows) do row:SetSize(width - 10, LIST_ROW) end

  function menu.Toggle(_, anchor)
    if menu:IsShown() then return menu:Hide() end
    menu.anchor = anchor
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMLEFT", 6, 6)
    menu:Show()
  end
  -- A click elsewhere closes it. (A click on the frame that opened it is left to that frame: it closes it too.)
  if pcall(menu.RegisterEvent, menu, "GLOBAL_MOUSE_DOWN") then
    menu:SetScript("OnEvent", function()
      if menu:IsShown() and not menu:IsMouseOver() and not (menu.anchor and menu.anchor:IsMouseOver()) then
        menu:Hide()
      end
    end)
  end
  if UISpecialFrames then table.insert(UISpecialFrames, name) end -- Esc closes it
  return menu
end

-- A round button on the edge of the minimap, drawn as the buttons of other addons are (LibDBIcon's measures), and
-- named so that an addon that gathers minimap buttons finds it. how.angle: where on the edge, in degrees;
-- how.click(button); how.moved(angle) after a drag along the edge; how.tip: the lines of the tooltip.
function UI.MinimapButton(name, picture, how)
  local b = CreateFrame("Button", name, Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local retail = WOW_PROJECT_ID ~= nil and WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
  local back = b:CreateTexture(nil, "BACKGROUND")
  back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetTexture(picture)
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  ring:SetPoint("TOPLEFT")
  if retail then
    ring:SetSize(50, 50)
    back:SetSize(24, 24)
    back:SetPoint("CENTER", 0, 1)
    b.icon:SetSize(18, 18)
    b.icon:SetPoint("CENTER", 0, 1)
  else
    ring:SetSize(53, 53)
    back:SetSize(20, 20)
    back:SetPoint("TOPLEFT", 7, -5)
    b.icon:SetSize(17, 17)
    b.icon:SetPoint("TOPLEFT", 7, -6)
  end

  -- On the edge of a round map; along the sides of a square one.
  local function place(angle)
    local x, y = math.cos(math.rad(angle)), math.sin(math.rad(angle))
    local w, h = Minimap:GetWidth() / 2 + 5, Minimap:GetHeight() / 2 + 5
    if GetMinimapShape and GetMinimapShape() ~= "ROUND" then
      local far = math.sqrt(2) - 10 / math.max(w, h)
      x, y = math.max(-1, math.min(x * far, 1)), math.max(-1, math.min(y * far, 1))
    end
    b.angle = angle
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
  end
  local function follow()
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    place(math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360)
  end
  b:SetScript("OnDragStart", function()
    if b:GetParent() ~= Minimap then return end -- another addon has gathered the button and places it
    b:SetScript("OnUpdate", follow)
  end)
  b:SetScript("OnDragStop", function()
    if not b:GetScript("OnUpdate") then return end
    b:SetScript("OnUpdate", nil)
    how.moved(b.angle)
  end)
  b:SetScript("OnClick", function(self) how.click(self) end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    for i, line in ipairs(how.tip) do
      if i == 1 then GameTooltip:AddLine(line) else GameTooltip:AddLine(line, 1, 1, 1) end
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  place(how.angle)
  return b
end

-- A window with a title bar. how.moved(window): it can be dragged, and this runs after; how.close: an x in the bar.
-- how.strata: another height than above everything.
-- window:SetAlert(true): it pulses green.
UI.BAR = 30 -- the height of the title bar

function UI.Window(name, parent, title, width, height, how)
  local w = UI.Panel(name, parent, width, height)
  w:SetFrameStrata(how.strata or "DIALOG") -- above the auction house and profession windows
  w:EnableMouse(true)
  local light = w:CreateTexture(nil, "BACKGROUND", nil, 1)
  light:SetPoint("TOPLEFT", 3, -3)
  light:SetPoint("BOTTOMRIGHT", -3, 3)
  paint(light, UI.COLOR.alert)
  local alert = pulse(light, 0.05, 0.28, 0.45)
  function w.SetAlert(_, on) alert(on) end
  local bar = w:CreateTexture(nil, "BACKGROUND", nil, 2)
  bar:SetPoint("TOPLEFT", 3, -3)
  bar:SetPoint("TOPRIGHT", -3, -3)
  bar:SetHeight(UI.BAR - 3)
  paint(bar, UI.COLOR.title)
  local rule = w:CreateTexture(nil, "BORDER")
  rule:SetPoint("TOPLEFT", 3, -UI.BAR)
  rule:SetPoint("TOPRIGHT", -3, -UI.BAR)
  rule:SetHeight(1)
  paint(rule, UI.COLOR.edge)
  w.title = UI.Text(w, "normal", "gold")
  w.title:SetPoint("LEFT", w, "TOPLEFT", 12, -UI.BAR / 2 - 1)
  w.title:SetText(title)
  if how.close then
    w.close = UI.Button(w, "x", 22, function() w:Hide() end, 20)
    w.close:SetPoint("TOPRIGHT", -7, -6)
  end
  if how.moved then
    w:SetClampedToScreen(true)
    w:SetMovable(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", w.StartMoving)
    w:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      how.moved(self)
    end)
  end
  return w
end

-- A settings page (Esc > Options > AddOns > ClothFlip). The first one made is ClothFlip's own; the rest go under it.
local main
local categories = {}

function UI.Page(name, menu, heading, intro)
  local p = CreateFrame("Frame", name)
  p.name = menu
  local title = UI.Text(p, "large", "gold")
  title:SetPoint("TOPLEFT", 16, -14)
  title:SetText(heading)
  if intro then
    local text = UI.Paragraph(p, 580, "small", "dim")
    text:SetPoint("TOPLEFT", 16, -40)
    text:SetText(intro)
  end
  -- The settings window of newer clients, or the interface options of older ones.
  if main then p.parent = main.name end
  if Settings and Settings.RegisterCanvasLayoutCategory then
    if main then
      categories[p] = Settings.RegisterCanvasLayoutSubcategory(categories[main], p, menu)
    else
      categories[p] = Settings.RegisterCanvasLayoutCategory(p, menu)
      Settings.RegisterAddOnCategory(categories[p])
    end
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(p)
  end
  main = main or p
  return p
end

function UI.OpenPage(p)
  local category = categories[p]
  if category and Settings.OpenToCategory then
    Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(p)
    InterfaceOptionsFrame_OpenToCategory(p) -- the first call only opens the window on older clients
  end
end

-- A box to type in. how.enter(text): runs on Enter. Or a box that saves while you type:
-- how.save(text, typing) stores a readable value and returns false for one it refuses (typing: say nothing);
-- how.read() is the value stored; how.restore(before) puts it back, after Escape or a refused text.
function UI.EditBox(parent, width, letters, how)
  local b = CreateFrame("EditBox", nil, parent)
  b:SetSize(width, 22)
  b:SetFontObject(font("normal"))
  b:SetTextInsets(6, 4, 0, 0)
  b:SetAutoFocus(false)
  b:EnableMouse(true)
  if letters then b:SetMaxLetters(letters) end
  ground(b, UI.COLOR.field)
  UI.Border(b)
  local before, undo, icon
  b:SetScript("OnEditFocusGained", function()
    UI.Border(b, UI.COLOR.gold)
    if how.read then before = how.read() end
  end)
  b:SetScript("OnTextChanged", function(self, typed)
    if typed and how.save then how.save(self:GetText(), true) end
  end)
  b:SetScript("OnEnterPressed", function(self)
    if how.enter then how.enter(self:GetText()) end
    self:ClearFocus()
  end)
  b:SetScript("OnTabPressed", function(self) self:ClearFocus() end)
  b:SetScript("OnEscapePressed", function(self)
    undo = true
    self:ClearFocus()
  end)
  b:SetScript("OnEditFocusLost", function(self)
    UI.Border(b)
    local back = undo
    undo = nil
    if how.save and (back or how.save(self:GetText()) == false) then how.restore(before) end
  end)
  -- The icon of the item the box names, before the text.
  function b.SetItem(_, id)
    if not icon then
      icon = UI.Icon(b, 16)
      icon:SetPoint("LEFT", 4, 0)
      b.icon = icon
    end
    icon:SetItem(id)
    b:SetTextInsets(id and 25 or 6, 4, 0, 0)
  end
  return b
end

-- Shift-clicking an item while this box has the cursor runs onLink(link) (the link would go into the chat).
local takers

function UI.TakeItems(box, onLink)
  if not takers then
    takers = {}
    local function take(link)
      if type(link) ~= "string" or not link:find("item:") then return end
      for _, taker in ipairs(takers) do
        if taker.box:HasFocus() then return taker.onLink(link) end
      end
    end
    for _, name in ipairs({ "ChatEdit_InsertLink", "HandleModifiedItemClick" }) do
      if _G[name] then hooksecurefunc(name, take) end
    end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", take) end
  end
  table.insert(takers, { box = box, onLink = onLink })
end

-- At the foot of a page: a box and a button that add an item. add(text) returns true when it did.
function UI.AddItem(page, add)
  local label = UI.Text(page, "small", "dim")
  label:SetPoint("BOTTOMLEFT", 16, 32)
  label:SetText("Add (shift-click an item or type its id)")
  local box
  local function go()
    if add(box:GetText()) then box:SetText("") end
    box:ClearFocus()
  end
  box = UI.EditBox(page, 170, nil, { enter = go })
  box:SetPoint("LEFT", label, "RIGHT", 10, 0)
  UI.TakeItems(box, function(link) box:SetText(link) end)
  box.button = UI.Button(page, "Add", 56, go, 22)
  box.button:SetPoint("LEFT", box, "RIGHT", 8, 0)
  return box
end

function UI.CheckBox(parent, onClick)
  local c = CreateFrame("CheckButton", nil, parent)
  c:SetSize(20, 20)
  ground(c, UI.COLOR.field)
  UI.Border(c, UI.COLOR.edge)
  c:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
  ground(c, UI.COLOR.hover, "HIGHLIGHT")
  c:SetScript("OnClick", function(self) onClick(not not self:GetChecked()) end)
  return c
end

-- One line of a list: the item's icon and name; with onClick it is a button. row:Cell adds a text of its own.
function UI.Row(parent, width, height, onClick)
  local row = CreateFrame(onClick and "Button" or "Frame", nil, parent)
  row:SetSize(width, height)
  row.back = ground(row, UI.COLOR.stripe)
  row.icon = UI.Icon(row, height - 6)
  row.icon:SetPoint("LEFT", 4, 0)
  row.name = UI.Text(row, "normal")
  row.name:SetPoint("LEFT", height + 4, 0)
  if onClick then
    ground(row, UI.COLOR.hover, "HIGHLIGHT")
    row:SetScript("OnClick", function() onClick(row) end)
  end
  function row.Set(_, index, item, selected)
    row.index, row.selected = index, selected or false
    paint(row.back, UI.COLOR[selected and "picked" or "stripe"])
    row.back:SetShown(selected or index % 2 == 0)
    row.icon:SetItem(item)
    row.name:SetText(ns.ItemName(item))
  end
  -- x: the left edge of a "LEFT" text, the right edge of a "RIGHT" one.
  function row.Cell(_, x, justify, size, color)
    local text = UI.Text(row, size, color, justify)
    if justify == "RIGHT" then text:SetPoint("RIGHT", row, "LEFT", x, 0) else text:SetPoint("LEFT", x, 0) end
    return text
  end
  return row
end

-- Room for more than fits: put it on scroll.content and tell scroll:SetLength(height). The wheel and a bar move it.
function UI.Scroll(parent, width)
  local scroll = CreateFrame("ScrollFrame", nil, parent)
  scroll.content = CreateFrame("Frame", nil, scroll)
  scroll.content:SetSize(width, 1)
  scroll:SetScrollChild(scroll.content)
  local bar = CreateFrame("Slider", nil, parent)
  bar:SetOrientation("VERTICAL")
  bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
  bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
  bar:SetWidth(8)
  ground(bar, UI.COLOR.field)
  local thumb = bar:CreateTexture(nil, "ARTWORK")
  thumb:SetSize(8, 36)
  paint(thumb, UI.COLOR.edge)
  bar:SetThumbTexture(thumb)
  bar:SetMinMaxValues(0, 0)
  bar:SetValue(0)
  bar:Hide()
  scroll.bar = bar
  bar:SetScript("OnValueChanged", function(_, value) scroll:SetVerticalScroll(value) end)
  scroll:SetScript("OnScrollRangeChanged", function(_, _, range)
    bar:SetMinMaxValues(0, range or 0) -- also pulls the place back inside
    bar:SetShown((range or 0) > 0.5)
  end)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(_, delta) bar:SetValue(bar:GetValue() - delta * 52) end)
  function scroll.SetLength(_, height) scroll.content:SetHeight(math.max(height, 1)) end
  return scroll
end

-- A list of items under headings: heads = { { text, x, "LEFT" | "RIGHT" } }; make(row) adds what a row needs besides
-- the icon and the name. list:Fill(entries, set): set(row, entry) for each; entry.item is the item.
local LINE = 26

function UI.List(parent, width, heads, nothing, make)
  local list = CreateFrame("Frame", nil, parent)
  list.rows = {}
  for _, head in ipairs(heads) do
    local text = UI.Text(list, "normal", "gold", head[3])
    if head[3] == "RIGHT" then
      text:SetPoint("TOPRIGHT", list, "TOPLEFT", head[2], 0)
    else
      text:SetPoint("TOPLEFT", head[2], 0)
    end
    text:SetText(head[1])
  end
  local rule = list:CreateTexture(nil, "ARTWORK")
  rule:SetPoint("TOPLEFT", 0, -19)
  rule:SetSize(width, 1)
  paint(rule, UI.COLOR.line)
  local scroll = UI.Scroll(list, width)
  scroll:SetPoint("TOPLEFT", 0, -21)
  scroll:SetPoint("BOTTOMLEFT")
  scroll:SetWidth(width)
  list.scroll = scroll
  list.empty = UI.Text(list, "normal", "dim")
  list.empty:SetPoint("TOPLEFT", 4, -28)
  list.empty:SetText(nothing)
  function list.Fill(_, entries, set)
    for i, entry in ipairs(entries) do
      local row = list.rows[i]
      if not row then
        row = UI.Row(scroll.content, width, LINE)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * LINE)
        row.index = i
        make(row)
        list.rows[i] = row
      end
      row:Set(i, entry.item)
      set(row, entry)
      row:Show()
    end
    for i = #entries + 1, #list.rows do list.rows[i]:Hide() end
    scroll:SetLength(#entries * LINE)
    list.empty:SetShown(#entries == 0)
  end
  return list
end

-- Labels with their values, one under the other: facts:Set(i, value, label).
function UI.Facts(parent, width, labels)
  local facts = CreateFrame("Frame", nil, parent)
  facts:SetSize(width, #labels * 16 + 8)
  ground(facts, UI.COLOR.panel)
  UI.Border(facts)
  facts.labels, facts.values = {}, {}
  for i, label in ipairs(labels) do
    local y = -5 - (i - 1) * 16
    facts.labels[i] = UI.Text(facts, "small", "dim")
    facts.labels[i]:SetPoint("TOPLEFT", 8, y)
    facts.labels[i]:SetText(label)
    facts.values[i] = UI.Text(facts, "small", "text", "RIGHT")
    facts.values[i]:SetPoint("TOPRIGHT", -8, y)
  end
  function facts.Set(_, i, value, label)
    facts.values[i]:SetText(value)
    if label then facts.labels[i]:SetText(label) end
  end
  return facts
end

-- The one line that matters now, in a box: green while there is something to do.
function UI.Notice(parent, width, height)
  local notice = CreateFrame("Frame", nil, parent)
  notice:SetSize(width, height)
  notice.back = ground(notice, UI.COLOR.panel)
  notice.text = UI.Paragraph(notice, width - 8, "normal", "dim", "CENTER")
  notice.text:SetPoint("CENTER")
  function notice.Set(_, text, ready)
    notice.text:SetText(text)
    ink(notice.text, ready and "text" or "dim")
    paint(notice.back, UI.COLOR[ready and "ready" or "panel"])
    UI.Border(notice, UI.COLOR[ready and "good" or "line"])
  end
  notice:Set("", false)
  return notice
end

-- How far something is: bar:Set(done, of).
function UI.Progress(parent)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetHeight(5)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  local c = UI.COLOR.bar
  bar:SetStatusBarColor(c[1], c[2], c[3])
  ground(bar, UI.COLOR.line)
  function bar.Set(_, done, of)
    bar:SetMinMaxValues(0, of)
    bar:SetValue(done)
  end
  return bar
end

-- A question before something that cannot be undone.
function UI.Ask(key, text, onYes)
  local name = "CLOTHFLIP_" .. key
  StaticPopupDialogs[name] = {
    text = text, button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true, OnAccept = onYes,
  }
  StaticPopup_Show(name)
end
