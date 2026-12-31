-- WoW runs Lua 5.1. The addon may set only its own globals; the game's are read-only.
std = "lua51"
max_line_length = 120
codes = true

files["ClothFlip"] = {
  globals = {
    "ClothFlipDB", "ClothFlipDeals", "ClothFlip_Scan", "ClothFlip_BuyNext",
    "SLASH_CLOTHFLIP1", "SLASH_CLOTHFLIP2", "SlashCmdList", "StaticPopupDialogs",
    "BINDING_HEADER_CLOTHFLIP", "BINDING_NAME_CLOTHFLIP_BUYNEXT", "BINDING_NAME_CLOTHFLIP_SCAN",
  },
  read_globals = {
    "C_AuctionHouse", "C_Item", "C_Timer", "CreateFrame", "UIParent", "DEFAULT_CHAT_FRAME", "GetTime", "GetMoney",
    "time", "PlaySound", "SOUNDKIT", "GetMoneyString", "GetCoinTextureString", "GetItemInfo", "GetItemInfoInstant",
    "hooksecurefunc", "BackdropTemplateMixin", "AuctionHouseFrame", "AuctionFrame", "RaidNotice_AddMessage",
    "RaidWarningFrame", "ChatTypeInfo", "UIErrorsFrame", "ChatFrameUtil", "GameTooltip", "StaticPopup_Show",
    "Settings", "InterfaceOptions_AddCategory", "InterfaceOptionsFrame_OpenToCategory", "YES", "NO",
    "ERR_AUCTION_WON_S", "issecretvalue", "date", "C_Spell", "GetSpellInfo", "C_TradeSkillUI", "UnitCastingInfo",
    "C_AddOns", "GetAddOnMetadata", "UISpecialFrames", "CreateFont", "CreateColor", "ITEM_QUALITY_COLORS",
    "GetRealmName", "UnitName", "C_MerchantFrame", "GetBuybackItemInfo",
    "Minimap", "GetMinimapShape", "GetCursorPosition", "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE",
    "GetInboxNumItems", "GetInboxHeaderInfo", "GetInboxItem", "GetInboxItemLink",
    "MerchantFrame", "MerchantSellAllJunkButton", "C_Container", "GetItemIcon", "MerchantFrame_Update", "PanelTemplates_GetSelectedTab", "NUM_BAG_SLOTS", "GetContainerItemInfo", "GetContainerNumSlots",
  },
}

files["spec"] = { std = "+busted" }
files["tools"] = { std = "lua51" }
