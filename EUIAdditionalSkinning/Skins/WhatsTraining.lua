local ADDON, ns = ...

-- Spellbook page and skill-frame button: controls only (they live inside Blizzard windows). Since
-- 12.0.0 also its recipe pages in Blizzard's Professions and Skills windows and the Train All button
-- beside the trainer; each is built when that Blizzard addon loads, and ADDON_LOADED runs a pass.
local CONTROLS = {"WhatsTrainingFrame", "WhatsTrainingSkillsButton", "WhatsTrainingCraftingPage",
    "WhatsTrainingCraftingSkillsPage", "WhatsTrainingTrainAllButton"}
-- Its own windows, created on first use: the floating window (/wt, broker, minimap), the
-- settings window and the trainer's Train All confirmation.
local WINDOWS = {"WhatsTrainingFloatingFrame", "WhatsTrainingSettings", "WhatsTrainingTrainAllConfirmation"}
-- Launchers that create or open those windows; each queues one pass.
local LAUNCHERS = {"WhatsTraining", "WhatsTrainingMinimap"}
-- Square icon buttons (SquareIconButtonTemplate) and tiny X buttons: only the icon, no box; a soft accent wash on hover.
local ICON_ART = {"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}
local ICON_HOVER_ALPHA = 0.15
local CLOSE_TEXTURE = ns.EUI.Icon("eui-close")

local function FadeButtonArt(H, button)
    for _, region in ipairs(H.Regions(button)) do
        if H.Texture(region) then H.Fade(region) end
    end
    for _, getter in ipairs(ICON_ART) do
        local art = button[getter] and button[getter](button)
        if art then H.Fade(art) end
    end
end

local function IsFloatingProfessions(owner, frame)
    local prof = _G.WhatsTrainingFloatingFrameProfessions
    return (frame.GetName and frame:GetName() == "WhatsTrainingFloatingFrameProfessionsFilter")
        or (prof and (owner == prof or (owner and owner.GetParent and owner:GetParent() == prof)))
end

-- Our textures on What's Training's buttons, keyed by the button.
local glyphs = setmetatable({}, {__mode = "k"})
local hovers = setmetatable({}, {__mode = "k"})

local function ApplyCloseGlyph(H, button, size, alpha)
    if glyphs[button] then return glyphs[button] end
    local glyph = button:CreateTexture(nil, "OVERLAY", nil, 7)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("uitools-icon-close") then
        glyph:SetAtlas("uitools-icon-close", false)
    else
        glyph:SetTexture(CLOSE_TEXTURE)
    end
    glyph:SetSize(size, size)
    glyph:SetPoint("CENTER")
    glyph:SetVertexColor(1, 1, 1, alpha)
    glyphs[button] = glyph
    H.Script(button, "OnEnter", function() glyph:SetVertexColor(1, 1, 1, 1) end)
    H.Script(button, "OnLeave", function() glyph:SetVertexColor(1, 1, 1, alpha) end)
    return glyph
end

local function DefineSkin()
    ns.Skin("WhatsTraining", {
        label = "What's Training?",
        autoControls = true, softBorders = true,
        available = function()
            return _G.WhatsTrainingFrame ~= nil or ns.AddOnLoaded("WhatsTraining")
        end,
        roots = function()
            local found = {}
            for _, name in ipairs(CONTROLS) do
                local frame = _G[name]
                if frame then found[#found + 1] = {frame = frame, mode = "controls"} end
            end
            for _, name in ipairs(WINDOWS) do
                local frame = _G[name]
                if frame then found[#found + 1] = {frame = frame, mode = "window"} end
            end
            return found
        end,
        hooks = function(C)
            local H, refresh = C.H, C.refresh
            H.Hook(_G.WhatsTrainingFrame, "Refresh", refresh)
            local floating = _G.WhatsTrainingFloatingFrameSpells
            if floating then H.Hook(floating, "Refresh", refresh) end
            if _G.SlashCmdList then H.Hook(_G.SlashCmdList, "WHATSTRAINING", refresh) end
            local broker = _G.LibStub and _G.LibStub("LibDataBroker-1.1", true)
            for _, name in ipairs(LAUNCHERS) do
                local launcher = broker and broker:GetDataObjectByName(name)
                if launcher and launcher.OnClick then H.Hook(launcher, "OnClick", refresh) end
            end
        end,
        visit = function(C, frame, kind)
            local H, S = C.H, C.S
            -- Weapons, grouping and professions toggles: the icon alone (EUI's box sat far
            -- outside it).
            if kind == "Button" and frame.SetIcon and frame.Icon then
                for _, getter in ipairs(ICON_ART) do
                    local art = frame[getter] and frame[getter](frame)
                    if art and art ~= frame.Icon then H.Fade(art) end
                end
                S.SquareIcon(frame.Icon)
                local hover = hovers[frame]
                if not hover then
                    hover = frame:CreateTexture(nil, "HIGHLIGHT")
                    hover:SetAllPoints(frame.Icon)
                    hovers[frame] = {texture = hover}
                    hover = hovers[frame]
                end
                -- Repainted only when the accent changes (every pass visits these toggles).
                local r, g, b = S.GetAccentColor()
                if hover.r ~= r or hover.g ~= g or hover.b ~= b then
                    hover.r, hover.g, hover.b = r, g, b
                    hover.texture:SetColorTexture(r, g, b, ICON_HOVER_ALPHA)
                end
                return true
            end
            local owner = frame.GetParent and frame:GetParent()
            -- SearchBoxTemplate clear X: keep it compact inside the EditBox with no S.Button border box.
            if kind == "Button" and owner and owner.GetObjectType and owner:GetObjectType() == "EditBox"
                and (owner.clearButton == frame or owner.ClearButton == frame) then
                if H.Once(frame, "clearButton") then
                    FadeButtonArt(H, frame)
                    frame:ClearAllPoints()
                    frame:SetSize(14, 14)
                    frame:SetPoint("RIGHT", owner, "RIGHT", -4, 0)
                    ApplyCloseGlyph(H, frame, 10, 0.75)
                    if owner.GetTextInsets and owner.SetTextInsets then
                        local l, r, t, b = owner:GetTextInsets()
                        if (r or 0) < 18 then owner:SetTextInsets(l or 0, 18, t or 0, b or 0) end
                    end
                end
                return true
            end
            -- The Filter button (Forever/Menu.lua createDropdown): fade its oversized atlas background,
            -- give it a compact size on the Professions tab so its border outset stays clear of Search
            -- and the view toggle, and give its reset X a compact EUI close glyph.
            if kind == "Button" and frame.GetMenu and frame.Background and frame.Text then
                H.Fade(frame.Background)
                if IsFloatingProfessions(owner, frame) and H.Once(frame, "profFilterLayout") then
                    local width = frame.Text.GetStringWidth and frame.Text:GetStringWidth() or 32
                    if type(width) ~= "number" or ns.IsSecret(width) then width = 32 end
                    frame:SetSize(math.max(62, math.ceil(width + 22)), 16)
                    frame:ClearAllPoints()
                    frame:SetPoint("TOPRIGHT", owner, "TOPRIGHT", -40, -10)
                    local search = owner and owner.searchBox
                    if search and search.SetPoint then
                        local points = {}
                        for i = 1, (search.GetNumPoints and search:GetNumPoints() or 0) do
                            local p = {search:GetPoint(i)}
                            if p[1] and p[1] ~= "TOPRIGHT" then points[#points + 1] = p end
                        end
                        search:ClearAllPoints()
                        for _, p in ipairs(points) do search:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
                        search:SetPoint("TOPRIGHT", frame, "TOPLEFT", -8, 2)
                    end
                end
                S.Button(frame, {"Text"})
                S.Font(frame.Text, 1, 1, 1)
                return true
            end
            if kind == "Button" and owner and owner.GetMenu and owner.ResetButton == frame then
                if H.Once(frame, "resetButton") then
                    FadeButtonArt(H, frame)
                    frame:ClearAllPoints()
                    frame:SetSize(14, 14)
                    frame:SetPoint("CENTER", owner, "TOPRIGHT", -2, 0)
                    if owner.GetFrameLevel and frame.SetFrameLevel then
                        frame:SetFrameLevel(owner:GetFrameLevel() + 5)
                    end
                    ApplyCloseGlyph(H, frame, 10, 0.9)
                end
                return true
            end
            -- Menu rows: plain text on the menu panel, not boxed buttons; titles in the accent.
            if frame.menu and frame.menu.rootMenu then
                if frame.text then S.Font(frame.text, 1, 1, 1) end
                return true
            end
            if frame.fontString and owner and owner.rootMenu then
                S.Font(frame.fontString, S.GetAccentColor())
                return true
            end
            if frame.groupingPopup then C.Panel(frame.groupingPopup) end
            if frame.scrollBar and frame.scrollBar.ScrollBar then S.ScrollBar(frame.scrollBar.ScrollBar) end
            -- Its own dropdown menus (Forever/Menu.lua): atlas backing and gold edge become a panel.
            if frame.rootMenu and frame.backing and frame.borderFrame then
                H.Fade(frame.backing)
                if frame.border then H.Fade(frame.border) end
                C.Panel(frame, "menu")
            end
            -- Profession recipe list rows (Crafting/SkillsRecipeList.lua): keep 16x16 icon layout and +/- toggles.
            if kind == "Button" and frame.rankBackground and frame.icon and frame.label then
                for _, region in ipairs(H.Regions(frame)) do
                    if region.GetObjectType and region:GetObjectType() == "FontString" then H.Font(region) end
                end
                local tex = frame.icon.GetTexture and frame.icon:GetTexture()
                if type(tex) ~= "string" or not (tex:find("UI%-PlusButton") or tex:find("UI%-MinusButton")) then
                    S.SquareIcon(frame.icon)
                end
                return true
            end
            -- Compact spellbook/floating spell list rows: keep icon dimensions intact without stretching.
            if kind == "Button" and frame.spell and frame.header then
                for _, region in ipairs(H.Regions(frame)) do
                    if region.GetObjectType and region:GetObjectType() == "FontString" then H.Font(region) end
                end
                local spellIcon = H.Texture(frame.spell.icon)
                if spellIcon then S.SquareIcon(spellIcon) end
                for _, field in ipairs({"label", "subLabel", "level"}) do
                    local fs = frame.spell[field]
                    if fs and fs.GetObjectType and fs:GetObjectType() == "FontString" then H.Font(fs) end
                end
                return true
            end
            local spell = frame.spell and H.Texture(frame.spell.icon)
            local icon = H.Icon(frame)
            if spell then S.SquareIcon(spell) end
            if icon and icon ~= spell then S.SquareIcon(icon) end
        end,
    })
end

ns.DefineSkin("WhatsTraining", DefineSkin)
