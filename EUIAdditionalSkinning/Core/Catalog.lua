local ADDON, ns = ...

ns.TITLE = "Additional Skinning"

-- Target addons this addon can skin. Keeping it declarative makes the list, the
-- EUI options page and the status output agree on names, targets and defaults.
-- buttons: has a Button Style choice (buttonStyle: its own default style instead of the main
-- page's); noBorders: draws no border, so no Border Source choice;
-- integration: settings come from its own page; features: on/off components.
-- `windowBorder` and `hudBorder` declare which independent global/per-skin border domains a
-- skin exposes (`WhisperMessenger` uses `noBorders` because it only skins the chat icon).
ns.skinCatalog = {
    {id = "AnglersFieldGuide", label = "Angler's Field Guide", targets = {"AnglersFieldGuide"}, buttons = true, windowBorder = true, hudBorder = true},
    {id = "Attune", label = "Attune", targets = {"Attune"}, buttons = true, windowBorder = true, hudBorder = true},
    {id = "Auctionator", label = "Auctionator", targets = {"Auctionator"}, buttons = true, windowBorder = true},
    {id = "AuctionTabs", label = "RestedXP and Disenchantry", targets = {"RXPGuides", "Disenchantry"}, buttons = true, noBorders = true, features = {
        {key = "rxp", label = "RestedXP tab and controls"},
        {key = "disenchant", label = "Disenchantry tab and controls"},
    }},
    {id = "RXPGuides", label = "RestedXP Guides", targets = {"RXPGuides"}, noBorders = true, features = {
        {key = "guide", label = "Guide window"},
        {key = "steps", label = "Current steps"},
    }},
    {id = "ProfPlanner", label = "Profession Planner", targets = {"ProfPlanner"}, buttons = true, windowBorder = true},
    {id = "BugSack", label = "BugSack", targets = {"BugSack"}, buttons = true, windowBorder = true},
    {id = "ForeverDungeonJournal", label = "Forever Dungeon Journal", targets = {"ForeverDungeonJournal"}, buttons = true, windowBorder = true, hudBorder = true},
    {id = "NaowhForever", label = "Naowh Forever", targets = {"NaowhForever"}, integration = true, buttons = true, buttonStyle = "window", windowBorder = true, hudBorder = true},
    {id = "OneForAll", label = "OneForAll", targets = {"OneForAll"}, buttons = true, buttonStyle = "window", windowBorder = true, hudBorder = true},
    {id = "WhatsTraining", label = "What's Training?", targets = {"WhatsTraining"}, buttons = true, windowBorder = true},
    {id = "GearQuestForever", label = "GearQuest Forever", targets = {"GearQuestForever"}, buttons = true, windowBorder = true, hudBorder = true},
    {id = "HuntersFieldGuide", label = "Hunter's Field Guide", targets = {"HuntersFieldGuide"}, buttons = true, windowBorder = true, hudBorder = true},
    {id = "BattlegroundEnemiesFixed", label = "BattlegroundEnemiesFixed", targets = {"BattlegroundEnemiesFixed"}, hudBorder = true, features = {
        {key = "frames", label = "Unit-frame borders", tooltip = "Outer borders on BattlegroundEnemies enemy unit frames."},
        {key = "dividers", label = "Health/Power dividers", tooltip = "Divider line between health and power bars."},
        {key = "auras", label = "Buff/debuff borders", tooltip = "Borders on crowd-control, class/spec and DR icons."},
        {key = "icons", label = "Additional icon borders", tooltip = "Borders on trinkets, combat state and objective icons."},
    }},
    {id = "DeadlyBossMods", label = "Deadly Boss Mods", targets = {"DBM-StatusBarTimers", "DBM-Core"}, buttons = true, windowBorder = true, hudBorder = true, features = {
        {key = "bars", label = "Unified timer border", tooltip = "Draw the configured border around each DBM timer bar and its visible icons."},
        {key = "icons", label = "Icon/bar dividers", tooltip = "Draw matching dividers between visible DBM timer icons and the status bar."},
        {key = "windows", label = "Windows", tooltip = "Skin DBM's options, raid check, update reminder and notes windows."},
        {key = "frames", label = "Info and range frames", tooltip = "Give DBM's info frame, range list and range radar a panel and the HUD border."},
    }},
    {id = "WhisperMessenger", label = "Whisper Messenger", targets = {"WhisperMessenger"}, noBorders = true},
    {id = "ZygorGuidesViewerForever", label = "Zygor Guides Viewer", targets = {"ZygorGuidesViewerForever"}, windowBorder = true, hudBorder = true, features = {
        {key = "windows", label = "Other windows", tooltip = "Skin Zygor's guide menu, settings, Gear Finder, gold and report windows, popups and menus."},
    }},
}

ns.skinCatalogByID = {}
for _, entry in ipairs(ns.skinCatalog) do ns.skinCatalogByID[entry.id] = entry end
