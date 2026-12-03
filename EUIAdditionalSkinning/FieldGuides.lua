local ADDON, ns = ...
local SPELLBOOK_PLATE = "spellbook-list-backplate"

local function NativeArt(frame, parent)
    return frame.backplate or frame.band or frame.active or (parent and parent.home == frame)
end

local function ReadableRegions(H, frame)
    for _, region in ipairs(H.Regions(frame)) do
        if region.GetObjectType and region:GetObjectType() == "FontString" then H.Readable(region) end
    end
end

function ns.DefineFieldGuide(id, target)
    ns.DefineSkin(id, function()
        ns.Skin(id, {
            available = function() return _G[id] ~= nil end,
            build = function(C)
                local H, S = C.H, C.S
                local popups = setmetatable({}, {__mode = "k"})

                local function Discover()
                    local main = _G[target.journal]
                    if H.Allowed(main) then H.InsetPortraitContainer(main) end
                    C.AddRoot(main, "window")
                    C.AddRoot(_G[target.export], "window")
                    for _, name in ipairs(target.popups) do
                        local frame = _G[name]
                        if H.Allowed(frame) then
                            popups[frame] = true
                            H.FloatingPanel(frame)
                            C.AddRoot(frame)
                        end
                    end
                end

                local function Visit(_, frame, kind)
                    ReadableRegions(H, frame)
                    if popups[frame] then return true end
                    local parent = frame.GetParent and frame:GetParent()
                    if kind == "Button" or (target.checkbox and kind == "CheckButton") then
                        if parent and (parent.CloseButton == frame or (target.checkbox and parent.closeButton == frame)) then
                            S.CloseButton(frame)
                            return true
                        end
                        if NativeArt(frame, parent) or (target.keep and target.keep(frame, parent, kind)) then
                            return true
                        end
                    end
                    if frame.text and parent and parent.header == frame and H.Once(frame, "plate") then
                        for _, region in ipairs(H.Regions(frame)) do
                            local atlas = region.GetAtlas and region:GetAtlas()
                            if not (issecretvalue and issecretvalue(atlas)) and atlas == SPELLBOOK_PLATE then
                                H.Fade(region)
                            end
                        end
                    end
                    if kind == "Frame" and frame.GetBackdrop and H.Once(frame, "backdrop") then
                        local backdrop = frame:GetBackdrop()
                        if backdrop and backdrop.bgFile then H.ThinBackdrop(frame) end
                    end
                end

                return {
                    setup = function()
                        local guide = _G[id]
                        for _, method in ipairs(target.methods) do H.Hook(guide, method, C.refresh) end
                    end,
                    before = Discover,
                    after = target.after,
                    visit = Visit,
                }
            end,
        })
    end)
end
