-- How long the crafting still takes: after Create All (or any count above 1), a small panel at the bottom right of
-- the profession window shows the crafts left, the time left, and the clock time it should be done.
-- The time per craft is measured as you craft (the cast plus the pause the game takes between crafts) and kept
-- per recipe, so the next batch starts with a good guess. Esc > Options > AddOns > ClothFlip > Crafting, or
-- /cf craft, switches it on or off.
local _, ns = ...

local batch    -- { spell, total, done, started, lastDone, castEnds, castLength, gaps }
local panel, page, category

local function now() return GetTime() end

local function remembered(spell)
  return spell and ClothFlipDB.craftCycle and ClothFlipDB.craftCycle[spell]
end

-- Seconds per craft: what this batch has measured, else what the last batch of this recipe did, else the cast.
local function cycle()
  local gaps = batch.gaps
  if #gaps > 0 then
    local sum = 0
    for _, g in ipairs(gaps) do sum = sum + g end
    return sum / #gaps
  end
  return remembered(batch.spell) or (batch.castLength and batch.castLength + 0.25) or 3
end

-- The crafts left and the seconds they take, or nil when nothing is being crafted.
function ns.CraftingLeft()
  if not batch then return nil end
  local left = batch.total - batch.done
  local per = cycle()
  local t = now()
  local seconds
  if batch.castEnds and batch.castEnds > t then
    seconds = (batch.castEnds - t) + (left - 1) * per
  else
    local since = t - (batch.lastDone or batch.started)
    seconds = math.max((left - 1) * per, left * per - since)
  end
  return left, math.max(0, seconds)
end

local function clock(seconds)
  seconds = math.floor(seconds + 0.5)
  local h, m, s = math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60
  if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
  return ("%d:%02d"):format(m, s)
end
ns.Clock = clock

local function professionWindow()
  for _, frame in ipairs({ _G.ProfessionsFrame, _G.TradeSkillFrame }) do
    if frame and frame:IsShown() then return frame end
  end
end

local function spellName(spell)
  if not spell then return "Crafting" end
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spell)
    or GetSpellInfo and GetSpellInfo(spell)
  return name or "Crafting"
end

local function build()
  panel = CreateFrame("Frame", "ClothFlipCraftTimer", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  panel:SetSize(200, 74)
  panel:SetFrameStrata("HIGH")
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
  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  panel.title:SetPoint("TOPLEFT", 10, -9)
  panel.title:SetWidth(180)
  panel.title:SetJustifyH("LEFT")
  panel.left = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  panel.left:SetPoint("TOPLEFT", 10, -25)
  panel.left:SetWidth(180)
  panel.left:SetJustifyH("LEFT")
  panel.done = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  panel.done:SetPoint("TOPLEFT", 10, -43)
  panel.done:SetWidth(180)
  panel.done:SetJustifyH("LEFT")
  panel.bar = CreateFrame("StatusBar", nil, panel)
  panel.bar:SetPoint("BOTTOMLEFT", 10, 9)
  panel.bar:SetPoint("BOTTOMRIGHT", -10, 9)
  panel.bar:SetHeight(5)
  panel.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  panel.bar:SetStatusBarColor(0.35, 0.8, 0.35)
  panel.bar.back = panel.bar:CreateTexture(nil, "BACKGROUND")
  panel.bar.back:SetAllPoints()
  panel.bar.back:SetColorTexture(1, 1, 1, 0.08)
  panel.shown = nil
  panel:Hide()
  local since = 0
  panel:SetScript("OnUpdate", function(_, elapsed)
    since = since + (elapsed or 0)
    if since < 0.25 then return end
    since = 0
    ns.RefreshCraftTimer()
  end)
end

function ns.RefreshCraftTimer()
  local window = professionWindow()
  if not (ClothFlipDB.craftTimer and batch and batch.total > 1 and window) then
    if panel then panel:Hide() end
    return
  end
  if not panel then build() end
  if panel.anchor ~= window then
    panel:ClearAllPoints()
    panel:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", 2, 0)
    panel.anchor = window
  end
  local left, seconds = ns.CraftingLeft()
  panel.title:SetText(spellName(batch.spell))
  panel.left:SetText(("%d left  ·  %s"):format(left, clock(seconds)))
  local at = date and date("%H:%M", time() + math.floor(seconds + 0.5))
  panel.done:SetText(at and ("done about " .. at) or "")
  panel.bar:SetMinMaxValues(0, batch.total)
  panel.bar:SetValue(batch.done)
  panel:Show()
end

local function finish()
  batch = nil
  ns.RefreshCraftTimer()
end

-- What a recipe makes and takes: { item, makes, reagents = { [item] = pieces } }, or nil when the game does not say.
local BASIC = 1 -- the reagents every craft takes (Enum.CraftingReagentType.Basic)

local function recipeOf(spell)
  if not (spell and C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
  local ok, plan = pcall(C_TradeSkillUI.GetRecipeSchematic, spell, false)
  if not ok or type(plan) ~= "table" or not plan.outputItemID then return nil end
  local reagents = {}
  for _, slot in ipairs(plan.reagentSlotSchematics or {}) do
    local id = slot.reagents and slot.reagents[1] and slot.reagents[1].itemID
    if slot.reagentType == BASIC and id then reagents[id] = (reagents[id] or 0) + slot.quantityRequired end
  end
  return { item = plan.outputItemID, makes = plan.quantityMin or 1, reagents = reagents }
end

-- A craft was asked for: count of it, from the profession window (or another addon's button).
local function started(spell, count)
  count = tonumber(count) or 1
  if count < 1 then return end
  batch = { spell = spell, total = count, done = 0, started = now(), gaps = {},
            recipe = recipeOf(spell) }
  ns.RefreshCraftTimer()
end

do -- the game looks these up on each call, so the hooks see every craft, whoever's button asked for it
  if C_TradeSkillUI and C_TradeSkillUI.CraftRecipe then
    hooksecurefunc(C_TradeSkillUI, "CraftRecipe", function(recipe, count) started(recipe, count) end)
  end
  if _G.DoTradeSkill then
    hooksecurefunc("DoTradeSkill", function(_, count) started(nil, count) end)
  end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED",
  "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, unit, _, spell)
  if event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_CLOSE" then return ns.RefreshCraftTimer() end
  if unit ~= "player" or not batch then return end
  if batch.spell == nil and event == "UNIT_SPELLCAST_START" then batch.spell = spell end
  if spell ~= batch.spell then return end
  local t = now()
  if event == "UNIT_SPELLCAST_START" then
    local _, _, _, startMs, endMs = UnitCastingInfo("player")
    if startMs and endMs then
      batch.castStart, batch.castEnds = startMs / 1000, endMs / 1000
      batch.castLength = (endMs - startMs) / 1000
    end
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    batch.done = batch.done + 1
    if batch.lastDone then
      table.insert(batch.gaps, t - batch.lastDone)
      if #batch.gaps > 10 then table.remove(batch.gaps, 1) end
      ClothFlipDB.craftCycle = ClothFlipDB.craftCycle or {}
      ClothFlipDB.craftCycle[spell] = cycle()
    end
    -- For the statistics: the first craft takes its cast, each later one also the pause before it.
    batch.recipe = batch.recipe or recipeOf(spell)
    if batch.recipe then
      batch.entry = ns.RecordCraft(batch.recipe, t - (batch.lastDone or batch.castStart or batch.started), batch.entry)
    end
    batch.lastDone, batch.castEnds = t, nil
    if batch.done >= batch.total then return finish() end
  else -- interrupted or failed: the game stops the rest of the batch
    return finish()
  end
  ns.RefreshCraftTimer()
end)

function ns.SetCraftTimer(on)
  ClothFlipDB.craftTimer = not not on
  if page and page.toggle then page.toggle:SetChecked(ClothFlipDB.craftTimer) end
  ns.RefreshCraftTimer()
  ns.Print("crafting time left " .. (ClothFlipDB.craftTimer and "shown beside the profession window." or "hidden."))
end

-- The Crafting settings page.
local function buildPage()
  page = CreateFrame("Frame", "ClothFlipCraftOptions")
  page.name = "Crafting"
  page.parent = "ClothFlip"
  local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("ClothFlip - crafting")
  page.toggle = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
  page.toggle:SetPoint("TOPLEFT", 12, -44)
  page.toggle:SetScript("OnClick", function(self) ns.SetCraftTimer(self:GetChecked()) end)
  local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  label:SetPoint("LEFT", page.toggle, "RIGHT", 4, 0)
  label:SetText("Show how long the crafting still takes")
  local about = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  about:SetPoint("TOPLEFT", 16, -78)
  about:SetWidth(560)
  about:SetJustifyH("LEFT")
  about:SetText("After Create All, or any count above 1, a small panel at the bottom right of the profession window "
    .. "shows the crafts left, the time left and when it should be done. The time per craft is measured as you "
    .. "craft and remembered for each recipe. /cf craft on or /cf craft off does the same as this box.")
  page:SetScript("OnShow", function() page.toggle:SetChecked(ClothFlipDB.craftTimer) end)
  if ns.settingsCategory and Settings and Settings.RegisterCanvasLayoutSubcategory then
    category = Settings.RegisterCanvasLayoutSubcategory(ns.settingsCategory, page, "Crafting")
  elseif InterfaceOptions_AddCategory then
    InterfaceOptions_AddCategory(page)
  end
end

function ns.BuildCraftSettings()
  if not page then buildPage() end
end

function ns.CraftCommand(rest)
  rest = (rest or ""):lower()
  if rest == "on" or rest == "off" then return ns.SetCraftTimer(rest == "on") end
  if not page then buildPage() end
  if category and Settings and Settings.OpenToCategory then
    Settings.OpenToCategory(category.GetID and category:GetID() or category.ID)
  elseif InterfaceOptionsFrame_OpenToCategory then
    InterfaceOptionsFrame_OpenToCategory(page)
    InterfaceOptionsFrame_OpenToCategory(page)
  end
end
