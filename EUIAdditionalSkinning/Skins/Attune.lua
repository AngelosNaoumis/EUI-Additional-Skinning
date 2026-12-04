local ADDON, ns = ...
-- Attune, ported 1:1 from BeautifulSkins_Attune (MIT, Copyright (c) 2026 HeartOfD2; the full
-- notice is in Attune/Core.lua). Notes: docs/skins/Attune.md.
local P = ns.AttunePort

ns.RegisterSkinSettings("Attune", {
    {section = "STATUS", settings = {
        {key = "statusScheme", type = "dropdown", label = "Status Colors", default = "modern",
            values = {modern = "Modern", classic = "Attune Classic"}, order = {"modern", "classic"},
            tooltip = "Colors of done, ready and locked steps. Attune Classic keeps Attune's own tones.",
            apply = function(value)
                if P and P.Theme and P.ready then P.Theme.SetStatusScheme(value) end
            end},
    }},
    {section = "WINDOW", settings = {
        {key = "windowScale", type = "slider", label = "Window Scale", default = 100, min = 70, max = 130, step = 5,
            tooltip = "Scale of Attune's whole window, 70 to 130 %.",
            apply = function() if P and P.Skin and P.Skin.ApplyWindowScale then P.Skin.ApplyWindowScale() end end},
        {key = "hideIconView", type = "toggle", label = "Hide Icon View", default = true,
            tooltip = "Always show Attune's list and hide its list/icon switch.",
            apply = function() if P and P.Skin and P.Skin.ApplyIconView then P.Skin.ApplyIconView() end end},
    }},
    {section = "CHAIN", settings = {
        {key = "lineWeight", type = "dropdown", label = "Line Weight", default = "normal",
            values = {fine = "Fine", normal = "Normal", strong = "Strong"}, order = {"fine", "normal", "strong"},
            tooltip = "Thickness of the lines between the steps.",
            apply = function() if P and P.Skin and P.Skin.GraphApplySettings then P.Skin.GraphApplySettings() end end},
        {key = "dungeonArt", type = "dropdown", label = "Dungeon Picture", default = "banner",
            values = {banner = "Banner", background = "Background", off = "Off"}, order = {"banner", "background", "off"},
            tooltip = "A banner over the chain, Attune's faint background, or no picture.",
            apply = function() if P and P.Skin and P.Skin.GraphApplySettings then P.Skin.GraphApplySettings() end end},
        {key = "zoomAbove100", type = "toggle", label = "Zoom Above 100 %", default = true,
            tooltip = "Let the zoom bar go up to 150 %. Attune itself stops at 100 %.",
            apply = function() if P and P.Skin and P.Skin.ZoomApplySettings then P.Skin.ZoomApplySettings() end end},
    }},
    {section = "SEARCH", settings = {
        {key = "searchMark", type = "toggle", label = "Mark Matches in the Chain", default = true,
            tooltip = "While you search, frame matching steps of the open chain and dim the others.",
            apply = function() if P and P.Skin and P.Skin.SearchApplySettings then P.Skin.SearchApplySettings() end end},
        {key = "searchOnlyOpen", type = "toggle", label = "Only Open Steps", default = false,
            tooltip = "Leave finished steps out of the search results.",
            apply = function() if P and P.Skin and P.Skin.SearchApplySettings then P.Skin.SearchApplySettings() end end},
    }},
})

-- Attune's frames are not protected, and its modules keep painting in combat.
local function DefineSkin()
    ns.SkinModule("Attune", {
        label = "Attune",
        available = function() return _G.Attune ~= nil end,
        runInCombat = true,
        install = function(C) if P and P.Install then P.Install(C.S, C.module) end end,
        refresh = function() if P and P.Refresh then P.Refresh() end end,
    })
end

ns.DefineSkin("Attune", DefineSkin)
