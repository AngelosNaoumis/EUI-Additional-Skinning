local ADDON, ns = ...

ns.DefineFieldGuide("AnglersFieldGuide", {
    journal = "AnglerGuideFrame",
    export = "AnglerGuideExport",
    popups = {"AnglerGuideToast"},
    methods = {"CreateUI", "ToggleUI", "RefreshUI", "OpenCatch", "OpenZone",
        "OpenJournalSettings", "CreateToast", "ShowExport", "UpdateFilterButton"},
    checkbox = true,
    keep = function(frame, parent, kind)
        if frame.icon or frame.tex or frame.selected then return true end
        if kind == "CheckButton" and parent == _G.AnglerGuideFrame then return true end
        local normal = frame.GetNormalTexture and frame:GetNormalTexture()
        local path = normal and normal.GetTexture and normal:GetTexture()
        return type(path) == "string" and not (issecretvalue and issecretvalue(path))
            and (path:find("UI%-SpellbookIcon%-") or path:find("Gear_64Grey"))
    end,
})
