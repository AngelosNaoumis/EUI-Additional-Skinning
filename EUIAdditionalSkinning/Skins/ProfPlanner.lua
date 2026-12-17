local ADDON, ns = ...

local function DefineSkin()
    ns.Skin("ProfPlanner", {
        available = function()
            local style = ns.EUI.Call("GetBlizzWindowStyle", "professions")
            return _G.ProfPlannerFrame ~= nil and style ~= "off" and style ~= "blizzard" and style ~= "classic"
        end,
        autoControls = true,
        events = {"TRADE_SKILL_SHOW"},
        event = function(C)
            -- The toggle is created one frame after the profession opens.
            C.H.Queue("plannerToggle", C.refresh)
            return false
        end,
        setup = function(C)
            C.AddRoot(_G.ProfPlannerFrame, "window")
        end,
        before = function(C)
            local button = _G.ProfPlannerToggleButton
            if C.H.Allowed(button) and C.H.Once(button, "toggle") then C.S.Button(button) end
        end,
        visit = function(C, f, kind)
            if kind ~= "Button" then return end
            local frame = _G.ProfPlannerFrame
            local id = f.GetID and f:GetID()
            if id and frame.Tabs and frame.Tabs[id] == f then
                C.H.Script(f, "OnClick", C.refresh)
                return C.H.Tab(f, id == (frame.selectedTab or 1))
            end
        end,
    })
end
ns.DefineSkin("ProfPlanner", DefineSkin)
