-- The button on the minimap (2.8): a click opens a short menu of ClothFlip's pages. Drag it along the edge of the
-- minimap to move it. /cf minimap, or the last line of the menu, hides it; /cf minimap shows it again.
local _, ns = ...
local UI = ns.UI

local ICON = "Interface\\Icons\\INV_Fabric_Silk_02"
local button, menu

local function toggleMenu(anchor)
  if not menu then
    menu = UI.Menu("ClothFlipMenu", "ClothFlip", {
      { "Statistics", ns.OpenStatistics },
      { "Reagents and prices", ns.OpenSettings },
      { "Selling to vendors", ns.OpenSellSettings },
      { "Crafting time", function() ns.CraftCommand() end },
      { "Mailbox", function() ns.MailCommand() end },
      { "What's new", function() ns.ShowChanges() end },
      { "Hide this button", function() ns.SetMinimapButton(false) end, "dim" },
    })
  end
  menu:Toggle(anchor)
end

-- quiet: at login, when nothing was asked.
function ns.SetMinimapButton(on, quiet)
  ClothFlipDB.minimap = not not on
  if on and not button then
    button = UI.MinimapButton("ClothFlipMinimapButton", ICON, {
      angle = ClothFlipDB.minimapAngle,
      tip = { "ClothFlip", "Click: statistics and settings.", "Drag: move it along the minimap." },
      click = toggleMenu,
      moved = function(angle) ClothFlipDB.minimapAngle = math.floor(angle + 0.5) end,
    })
  end
  if button then button:SetShown(ClothFlipDB.minimap) end
  if menu and not on then menu:Hide() end
  if not quiet then
    ns.Print("minimap button " .. (on and "shown." or "hidden. /cf minimap shows it again."))
  end
end

-- /cf minimap switches it; /cf minimap on, /cf minimap off.
function ns.MinimapCommand(rest)
  rest = (rest or ""):lower()
  ns.SetMinimapButton(rest == "on" or rest ~= "off" and not ClothFlipDB.minimap)
end

function ns.BuildMinimapButton()
  ns.SetMinimapButton(ClothFlipDB.minimap, true)
end
