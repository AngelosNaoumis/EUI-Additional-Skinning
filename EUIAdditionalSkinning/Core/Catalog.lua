local ADDON, ns = ...

ns.TITLE = "Additional Skinning"
ns.LABEL = "Additional Skinning"

-- Target addons this addon can skin. Keeping it declarative makes the list, the
-- EUI options page and the status output agree on names, targets and defaults.
ns.skinCatalog = {
    {id = "AnglersFieldGuide", label = "Angler's Field Guide", targets = {"AnglersFieldGuide"}, buttons = true},
    {id = "Attune", label = "Attune", targets = {"Attune"}, buttons = true},
    {id = "Auctionator", label = "Auctionator", targets = {"Auctionator"}, buttons = true},
    {id = "BugSack", label = "BugSack", targets = {"BugSack"}, buttons = true},
    {id = "ForeverDungeonJournal", label = "Forever Dungeon Journal", targets = {"ForeverDungeonJournal"}, buttons = true},
    {id = "NaowhForever", label = "Naowh Forever", targets = {"NaowhForever"}, integration = true},
    {id = "OneForAll", label = "OneForAll", targets = {"OneForAll"}, buttons = true},
    {id = "WhatsTraining", label = "What's Training?", targets = {"WhatsTraining"}, buttons = true},
    {id = "GearQuestForever", label = "GearQuest Forever", targets = {"GearQuestForever"}, buttons = true},
    {id = "HuntersFieldGuide", label = "Hunter's Field Guide", targets = {"HuntersFieldGuide"}, buttons = true},
    {id = "BattlegroundEnemiesFixed", label = "BattlegroundEnemiesFixed", targets = {"BattlegroundEnemiesFixed"}, features = {
        {key = "frames", label = "Unit-frame borders", tooltip = "Outer borders on BattlegroundEnemies enemy unit frames."},
        {key = "dividers", label = "Health/Power dividers", tooltip = "Divider line between health and power bars."},
        {key = "auras", label = "Buff/debuff borders", tooltip = "Borders on crowd-control, class/spec and DR icons."},
        {key = "icons", label = "Additional icon borders", tooltip = "Borders on trinkets, combat state and objective icons."},
    }},
    {id = "DeadlyBossMods", label = "Deadly Boss Mods", targets = {"DBM-StatusBarTimers", "DBM-Core"}, features = {
        {key = "bars", label = "Unified timer border", tooltip = "Draw the configured border around each DBM timer bar and its visible icons."},
        {key = "icons", label = "Icon/bar dividers", tooltip = "Draw matching dividers between visible DBM timer icons and the status bar."},
    }},
    {id = "WhisperMessenger", label = "Whisper Messenger", targets = {"WhisperMessenger"}},
}

ns.skinCatalogByID = {}
for _, entry in ipairs(ns.skinCatalog) do ns.skinCatalogByID[entry.id] = entry end
