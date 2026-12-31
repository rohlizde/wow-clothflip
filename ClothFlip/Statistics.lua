-- The Statistics page (Esc > Options > AddOns > ClothFlip > Statistics, or /cf stats): what was bought with ClothFlip,
-- crafted and sold in a day, a week, a month or since the start, and the profit. The numbers come from History.lua,
-- everything drawn from Components.lua.
local _, ns = ...
local UI = ns.UI

local WIDTH = 600
local page
local view = { period = "day", mode = "summary", at = nil } -- at: a moment inside the period shown; nil: today

-- ── Periods, by the clock of the computer; a week starts on Monday ───────────────────────────────────────────

-- Midnight, `days` and `months` away from the day of t. The game's clock works out month ends and summer time.
local function midnight(t, days, months, firstOfMonth)
  local d = date("*t", t)
  return time({ year = d.year, month = d.month + (months or 0), day = (firstOfMonth and 1 or d.day) + (days or 0),
                hour = 0, min = 0, sec = 0 })
end

function ns.Period(kind, t)
  if kind == "day" then return midnight(t), midnight(t, 1) end
  if kind == "week" then
    local since = (date("*t", t).wday + 5) % 7 -- days since Monday
    return midnight(t, -since), midnight(t, 7 - since)
  end
  if kind == "month" then return midnight(t, 0, 0, true), midnight(t, 0, 1, true) end
  return 0, math.huge
end

-- "1h 5m 3s", half a second rounded up. (To the millisecond first: 50 times 3.07 is a hair under 153.5 to a computer.)
function ns.Duration(seconds)
  seconds = math.floor(math.floor(seconds * 1000 + 0.5) / 1000 + 0.5)
  local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
  return (h > 0 and h .. "h " or "") .. ((h > 0 or m > 0) and m .. "m " or "") .. s .. "s"
end

local function day(t) return (date("%d %b", t):gsub("^0", "")) end

local function title(from, to)
  if view.period == "day" then return date("%a, ", from) .. day(from) .. date(" %Y", from) end
  if view.period == "week" then
    local last = midnight(to, -1)
    return day(from) .. " to " .. day(last) .. date(" %Y", last)
  end
  if view.period == "month" then return date("%B %Y", from) end
  local start = ns.HistoryStart()
  return start and ("Since " .. day(start) .. date(" %Y", start)) or "All time"
end

-- ── What is shown ────────────────────────────────────────────────────────────────────────────────────────────

local function material()
  local chosen = ClothFlipDB.statsMaterial
  if chosen == "all" then return nil end
  local bought = ns.MaterialsBought()
  for _, id in ipairs(bought) do if id == chosen then return id end end
  return bought[1] -- nothing chosen yet: the one bought last
end

function ns.PickStatistics(id)
  ClothFlipDB.statsMaterial = id
  ns.RefreshStatistics()
end

-- The columns share the 600 of the page: a money column has room for "999g 99s", a count for five figures, and the
-- name of the item takes what is left. Money is rounded to fit (UI.RoundMoney); the tooltip of a row has it in full.
local SUMMARY = { { "Item", 4, "LEFT", 170 }, { "Bought", 218, "RIGHT" }, { "Spent", 292, "RIGHT" },
  { "Made", 334, "RIGHT" }, { "Time", 410, "RIGHT" }, { "Sold", 452, "RIGHT" }, { "Earned", 526, "RIGHT" },
  { "Profit", 598, "RIGHT" } }
local HISTORY = { { "Time", 4, "LEFT", 76 }, { "Event", 82, "LEFT", 76 }, { "Item", 160, "LEFT", 176 },
  { "Pieces", 380, "RIGHT" }, { "Crafting time", 462, "RIGHT" }, { "Money", 534, "RIGHT" },
  { "Profit", 598, "RIGHT" } }
local EVENT = { buy = "Bought", make = "Made", sell = "Sold", back = "Bought back", drop = "Removed" }

local function askDrop(item)
  local n = ns.PiecesInStock(item)
  if n == 0 then return ns.Print("no " .. ns.ItemName(item) .. " is left in the statistics.") end
  UI.Ask("DROP", ("Take %d %s out of the ClothFlip statistics (used, given away or destroyed)? The profit so far "
    .. "does not change."):format(n, ns.ItemName(item):gsub("%%", "%%%%")), function() ns.DropStock(item) end)
end

-- A line with the full amount, where the page shows it rounded.
local function exact(lines, label, copper)
  if copper and UI.Round(copper) ~= copper then table.insert(lines, label .. ": " .. UI.Money(copper)) end
  return lines
end

-- For a box: the full amount when the box shows it rounded, or nothing.
local function inFull(copper)
  return UI.Round(copper) ~= copper and UI.Money(copper) or nil
end

local function tip(item, part, amounts)
  local lines = { ns.ItemName(item) }
  for _, amount in ipairs(amounts) do exact(lines, amount[1], amount[2]) end
  table.insert(lines, ("Not sold yet: %d"):format(ns.PiecesInStock(item)))
  if part then
    table.insert(lines, "* A reagent was not bought with ClothFlip: its cost is unknown, the real profit is lower.")
  end
  table.insert(lines, "Right-click: take the pieces not sold yet out of the statistics.")
  return lines
end

local function some(n) return n ~= 0 and tostring(n) or "" end

local function summaryRows(stats, one)
  local rows = {}
  for _, g in ipairs(stats.groups) do
    table.insert(rows, { item = g.item, tip = tip(g.item, false, { { "Spent", g.bought > 0 and g.spent } }),
      onRight = function() askDrop(g.item) end,
      cells = { ns.ItemName(g.item), some(g.bought), g.bought > 0 and UI.RoundMoney(g.spent) or "" } })
    for _, p in ipairs(g.products) do
      local traded = p.sold ~= 0 or p.earned ~= 0
      table.insert(rows, { item = p.item, indent = true,
        tip = tip(p.item, p.part, { { "Earned", traded and p.earned }, { "Profit", traded and p.profit } }),
        onRight = function() askDrop(p.item) end,
        cells = { ns.ItemName(p.item) .. (p.part and " *" or ""), "", "", some(p.made),
          p.made > 0 and ns.Duration(p.seconds) or "", some(p.sold), traded and UI.RoundMoney(p.earned) or "",
          traded and UI.RoundMoney(p.profit) or "" } })
    end
  end
  if not one and #rows > 0 then
    local full = exact(exact(exact({}, "Spent", stats.spent), "Earned", stats.earned), "Profit", stats.profit)
    if #full > 0 then table.insert(full, 1, "All materials") end
    table.insert(rows, { total = true, tip = #full > 0 and full or nil, cells = { "All materials", "",
      UI.RoundMoney(stats.spent), "", ns.Duration(stats.seconds), "", UI.RoundMoney(stats.earned),
      UI.RoundMoney(stats.profit) } })
  end
  return rows
end

local function historyRows(from, to, one)
  local rows = {}
  for _, h in ipairs(ns.HistoryBetween(from, to, one)) do
    local e = h.event
    local paid = e.k == "buy" or e.k == "back"
    local money = e.v and (paid and -e.v or e.v)
    local lines = exact(exact({ ns.ItemName(e.i), e.w }, "Money", money), "Profit", h.profit)
    table.insert(rows, { item = e.i, tip = #lines > 1 and lines or nil, cells = {
      day(e.t) .. date(" %H:%M", e.t), EVENT[e.k], ns.ItemName(e.i) .. (e.part and " *" or ""), tostring(e.n),
      e.s and ns.Duration(e.s) or "", money and UI.RoundMoney(money) or "",
      h.profit and UI.RoundMoney(h.profit) or "",
    } })
  end
  return rows
end

-- The bars: the days of the week or month, the seven days up to the day shown, or the last twelve months.
local function bars(from, to, one)
  local data = {}
  local function add(start, stop, label, name, faded)
    table.insert(data, { value = ns.Statistics(start, stop, one).profit, label = label, tip = name, faded = faded })
  end
  if view.period == "all" then
    local first = ns.HistoryStart() or time()
    local month = math.max(midnight(first, 0, 0, true), midnight(time(), 0, -11, true))
    while month <= time() do
      local following = midnight(month, 0, 1, true)
      add(month, following, date("%b", month), date("%B %Y", month))
      month = following
    end
    return data
  end
  local start = view.period == "day" and midnight(from, -6) or from
  while start < to do
    local following = midnight(start, 1)
    local d = date("*t", start)
    local label = view.period == "month" and (d.day % 5 == 1 and d.day < 31 and tostring(d.day) or "")
      or date("%a ", start) .. d.day
    add(start, following, label, date("%a, ", start) .. day(start), view.period == "day" and start ~= from)
    start = following
  end
  return data
end

function ns.RefreshStatistics()
  if not page or not page:IsVisible() then return end
  local one, now = material(), time()
  local from, to = ns.Period(view.period, view.at or now)
  local stats = ns.Statistics(from, to, one)

  page.periods:Select(view.period)
  page.modes:Select(view.mode)
  page.when:SetText(title(from, to))
  local start = ns.HistoryStart()
  page.earlier:SetOn(view.period ~= "all" and start ~= nil and from > start)
  page.later:SetOn(view.period ~= "all" and to <= now)
  local choices = { { "all", "All materials" } }
  for _, id in ipairs(ns.MaterialsBought()) do table.insert(choices, { id, ns.ItemName(id), id }) end
  page.materials.icon:SetItem(nil)
  page.materials:SetChoices(choices, one or "all")

  local stock = ns.StockCost(one)
  page.spent:Set(UI.RoundMoney(stats.spent), nil, inFull(stats.spent))
  page.earned:Set(UI.RoundMoney(stats.earned), nil, inFull(stats.earned))
  page.profit:Set(UI.RoundMoney(stats.profit), nil, inFull(stats.profit))
  page.crafting:Set(ns.Duration(stats.seconds),
    stats.made > 0 and ("%.2fs each"):format(stats.seconds / stats.made) or "")
  page.stock:Set(UI.RoundMoney(stock), nil, inFull(stock))

  local summary = view.mode == "summary"
  page.chartTitle:SetShown(summary)
  page.chart:SetShown(summary)
  if summary then
    page.chartTitle:SetText("Profit per " .. (view.period == "all" and "month" or "day")
      .. (view.period == "day" and ", last 7 days" or ""))
    page.chart:Fill(bars(from, to, one))
  end
  local top = summary and 340 or 184
  page.table:ClearAllPoints()
  page.table:SetPoint("TOPLEFT", 16, -top)
  local height = page:GetHeight()
  page.table:SetRoom((type(height) == "number" and height > 0 and height or 600) - top - 10)
  page.table:SetColumns(summary and SUMMARY or HISTORY, summary and 1 or 3)
  page.table:Fill(summary and summaryRows(stats, one) or historyRows(from, to, one), start
    and "Nothing recorded in this period." or "Nothing yet. Buy with ClothFlip, and it shows here.")
end

-- by: -1 for the period before, 1 for the one after.
function ns.MoveStatistics(by)
  local from, to = ns.Period(view.period, view.at or time())
  view.at = by < 0 and from - 1 or to
  if view.at > time() then view.at = nil end
  ns.RefreshStatistics()
end

function ns.ShowStatistics(period, mode)
  if period and period ~= view.period then view.period, view.at = period, nil end
  view.mode = mode or view.mode
  ns.RefreshStatistics()
end

function ns.AskClearHistory()
  UI.Ask("CLEAR_HISTORY", "Delete the whole ClothFlip history of this realm? It cannot be undone.", function()
    ns.ClearHistory()
    ns.Print("the history of this realm is deleted.")
  end)
end

-- ── The page ─────────────────────────────────────────────────────────────────────────────────────────────────

local function build()
  page = UI.Page("ClothFlipStatistics", "Statistics", "ClothFlip - statistics")

  page.periods = UI.Group(page, { { "day", "Day", 54 }, { "week", "Week", 58 }, { "month", "Month", 62 },
    { "all", "All time", 72 } }, function(key) ns.ShowStatistics(key) end)
  page.periods:SetPoint("TOPLEFT", 16, -44)
  page.later = UI.Button(page, ">", 28, function() ns.MoveStatistics(1) end)
  page.later:SetPoint("TOPRIGHT", page, "TOPLEFT", 16 + WIDTH, -44)
  page.when = UI.Text(page, "normal", "text", "CENTER")
  page.when:SetPoint("RIGHT", page.later, "LEFT", -4, 0)
  page.when:SetWidth(170)
  page.earlier = UI.Button(page, "<", 28, function() ns.MoveStatistics(-1) end)
  page.earlier:SetPoint("RIGHT", page.when, "LEFT", -4, 0)

  page.materials = UI.Dropdown(page, 210, ns.PickStatistics)
  page.materials:SetPoint("TOPLEFT", 16, -76)
  page.modes = UI.Group(page, { { "summary", "Summary", 80 }, { "history", "History", 72 } },
    function(key) ns.ShowStatistics(nil, key) end)
  page.modes:SetPoint("TOPRIGHT", page, "TOPLEFT", 16 + WIDTH, -76)

  local width = (WIDTH - 4 * 6) / 5
  for i, box in ipairs({ { "spent", "Spent" }, { "earned", "Earned" }, { "profit", "Profit" },
      { "crafting", "Crafting time" }, { "stock", "Not sold yet (cost)" } }) do
    page[box[1]] = UI.Box(page, box[2], width)
    page[box[1]]:SetPoint("TOPLEFT", 16 + (i - 1) * (width + 6), -110)
  end

  page.chartTitle = UI.Text(page, "normal", "gold")
  page.chartTitle:SetPoint("TOPLEFT", 16, -180)
  page.chart = UI.Chart(page, WIDTH, 130)
  page.chart:SetPoint("TOPLEFT", 16, -200)
  page.table = UI.Table(page, WIDTH)

  page:SetScript("OnShow", ns.RefreshStatistics)
  ns.OnHistoryChanged(ns.RefreshStatistics)
end

function ns.BuildStatistics()
  if not page then build() end
end

function ns.OpenStatistics()
  ns.BuildStatistics()
  UI.OpenPage(page)
end
