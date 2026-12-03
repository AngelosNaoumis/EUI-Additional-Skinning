local ADDON, ns = ...

local function DefineSkin()
    local roots = {"WhatsTrainingFrame", "WhatsTrainingSkillsButton"}
    ns.RegisterScopedSkin("WhatsTraining", "What's Training?", {
        softBorders = true,
        available = function()
            return _G.WhatsTrainingFrame ~= nil or ns.AddOnLoaded("WhatsTraining")
        end,
        roots = function()
            local visible = {}
            for _, name in ipairs(roots) do
                local frame = _G[name]
                if frame then visible[#visible + 1] = {frame = frame, mode = "controls"} end
            end
            return visible
        end,
        hooks = function(C) C.H.Hook(_G.WhatsTrainingFrame, "Refresh", C.refresh) end,
        visit = function(C, frame)
            local H, S = C.H, C.S
            if frame.groupingPopup then C.Panel(frame.groupingPopup) end
            if frame.scrollBar and frame.scrollBar.ScrollBar then S.ScrollBar(frame.scrollBar.ScrollBar) end
            local spell = frame.spell and H.Texture(frame.spell.icon)
            local icon = H.Icon(frame)
            if spell then S.SquareIcon(spell) end
            if icon and icon ~= spell then S.SquareIcon(icon) end
        end,
    })
end

local register = ns.DefineSkin or ns.RegisterSkinDefinition
if register then register("WhatsTraining", DefineSkin) else DefineSkin() end
