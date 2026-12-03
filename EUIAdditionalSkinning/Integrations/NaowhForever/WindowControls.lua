local ADDON, A = ...
local NS = A.Naowh
local PANE_WASH_ALPHA = 0.10
local CARD_LINE_ALPHA = 0.18
local BLACK = {r = 0, g = 0, b = 0}
local CARD_WINDOWS = {scrapListWindow = true, shoppingListWindow = true, trainingWindow = true}
local RECIPE_HEADER_ALPHA = 0.65
local RECIPE_SELECTED_ALPHA = 0.16

function NS.CreateWindowControls(GetSkin)
    local windows = setmetatable({}, {__mode = "k"})
    local fields = setmetatable({}, {__mode = "k"})
    local labels = setmetatable({}, {__mode = "k"})
    local fills = setmetatable({}, {__mode = "k"})
    local recipeRows = setmetatable({}, {__mode = "k"})
    local tabState = setmetatable({}, {__mode = "k"})
    local marketPanes = setmetatable({}, {__mode = "k"})
    local pending = {}
    local dropdownEdges = setmetatable({}, {__mode = "k"})
    local dropdownDepth = 0
    local marketTabs
    local controls = {}
    local trainingActions = {}
    local reloadButtons = setmetatable({}, {__mode = "k"})
    local reloadText

    local function Surface(frame)
        while frame and frame ~= UIParent do
            if frame == _G.NaowhForeverProfessions then return "professions" end
            if windows[frame] then return windows[frame], frame end
            frame = frame.GetParent and frame:GetParent()
        end
    end

    local function InProfessionDetail(frame)
        local root = _G.NaowhForeverProfessions
        if not (root and root.detail) then return false end
        while frame and frame ~= root and frame ~= UIParent do
            if frame == root.detail then return true end
            frame = frame.GetParent and frame:GetParent()
        end
        return false
    end

    local function CanStyle(frame)
        return NS.Utils.IsAccessibleFrame(frame) and not (frame.IsProtected and frame:IsProtected())
    end

    local function Apply(frame, paint)
        local skin = GetSkin()
        if not skin or not CanStyle(frame) then return end
        if InCombatLockdown() then
            pending[frame] = paint
            return
        end
        local ok, err = pcall(paint, frame, skin)
        if not ok then NS:Print(tostring(err)) end
    end

    A.OnEvent("PLAYER_REGEN_ENABLED", function()
        for frame, paint in pairs(pending) do
            pending[frame] = nil
            Apply(frame, paint)
        end
    end)

    function controls.Register(frame, body)
        if not frame or frame:GetParent() ~= UIParent then return end
        local key = frame.positionKey
        if type(key) ~= "string" then
            -- The main options window and module settings pass their solid fill to WindowEdge.
            -- Standard windows pass the shared backdrop's gradient instead.
            if not body or (frame.backdrop and frame.backdrop.gradient == body) then return end
            key = "settings"
        end
        windows[frame] = key
        return key
    end

    function controls.IsWindow(frame)
        return windows[frame] ~= nil
    end

    function controls.HookBackdrop(class)
        local card = class.Card
        if type(card) ~= "function" then return end
        class.Card = function(backdrop, ...)
            local parts = card(backdrop, ...)
            if not (parts and CARD_WINDOWS[windows[backdrop.frame]] and GetSkin()) then return parts end
            -- Naowh's own Paint uses these source colors and reapplies window opacity.
            -- Leave the anchors and pooled card state under its control.
            for index, texture in ipairs(parts) do
                texture.color = BLACK
                texture.alpha = index == 1 and PANE_WASH_ALPHA or CARD_LINE_ALPHA
            end
            return parts
        end
    end

    local function EditBox(box, skin)
        if fields[box] or not (box.border and box.border._frame and skin.EditBox) then return end
        -- EditBox fades existing textures. Keep the search glyph and Naowh's focus edge.
        local icons = {}
        for _, region in ipairs({box:GetRegions()}) do
            if region:GetObjectType() == "Texture" and region:GetDrawLayer() == "ARTWORK" then
                icons[region] = region:GetAlpha()
            end
        end
        skin.EditBox(box)
        for region, alpha in pairs(icons) do region:SetAlpha(alpha) end
        local edge = box.border._frame
        edge:SetAlpha(0)
        box:HookScript("OnEditFocusGained", function() edge:SetAlpha(1) end)
        box:HookScript("OnEditFocusLost", function() edge:SetAlpha(0) end)
        fields[box] = true
    end

    local function Button(button, skin)
        if not (skin.Button and button._border and button._border._frame) then return end
        skin.Button(button)
        button._border._frame:SetAlpha(0)
    end

    local function Close(button, skin)
        if not (skin.CloseButton and button._border and button._border._frame) then return end
        skin.CloseButton(button)
        button._border._frame:SetAlpha(0)
        if button.label then button.label:SetAlpha(0) end
    end

    local function ReloadAccent(button, skin)
        local engine = A.GetNativeWindowEngine and A.GetNativeWindowEngine()
        if engine and type(engine.ButtonBorderColor) == "function" and skin.GetAccentColor then
            local r, g, b = skin.GetAccentColor()
            engine.ButtonBorderColor(button, r, g, b, 1)
        elseif button._border and button._border._frame then
            button._border._frame:SetAlpha(1)
        end
    end

    local function Reload(button, skin)
        Button(button, skin)
        if reloadButtons[button] then ReloadAccent(button, skin) end
    end

    function controls.Button(parent, text, button)
        if not button or not parent then return end
        local kind = windows[parent]
        local profession = parent == _G.NaowhForeverProfessions
        -- Shared TitleBar uses "x". The Professions and settings headers use "X".
        if (kind and text == "x") or (text == "X" and (profession or Surface(parent) == "settings")) then
            Apply(button, Close)
        elseif profession or kind == "scrapListWindow" or kind == "shoppingListWindow"
                or InProfessionDetail(parent)
                or (trainingActions[text] and Surface(parent) == "trainingWindow") then
            Apply(button, Button)
        elseif text == "Open" or text == reloadText then
            local surface, root = Surface(parent)
            if surface ~= "settings" or root ~= _G.NaowhForeverOptions then return end
            if text == reloadText then
                reloadButtons[button] = false
                Apply(button, Reload)
            else
                Apply(button, Button)
            end
        end
    end

    local function PaintTab(tab, skin)
        if not CanStyle(tab) then return end
        if not tabState[tab] then
            tabState[tab] = {}
            -- Native tabs mirror the label in Text. Naowh keeps it in text.
            local label = tab.Text
            tab.Text = tab.text
            skin.Tab(tab)
            tab.Text = label
            tab.text:SetAlpha(0)
            tab.mark:SetAlpha(0)
            tab.border._frame:SetAlpha(0)
        end
        -- PaintTabs restores the old fill on every selection and hover exit.
        tab.fill:SetAlpha(0)
        local state = tabState[tab]
        local selected = tab.key == tab:GetParent().shown
        if state.selected ~= selected then
            skin.SetTabSelection(tab, selected)
            state.selected = selected
        end
    end

    local function PaintTabs(bar, skin)
        if not (skin.Tab and skin.SetTabSelection) then return end
        for _, tab in ipairs(bar.buttons) do
            if tab.border and tab.border._frame and tab.mark and tab.text and tab.fill and tab.key then
                PaintTab(tab, skin)
            end
        end
    end

    function controls.Profession(frame)
        local skin = GetSkin()
        if not skin or not CanStyle(frame) then return end
        if frame.search then Apply(frame.search, EditBox) end
        if skin.ApplyBarFill and CanStyle(frame.rank) and frame.rank:GetObjectType() == "StatusBar" then
            skin.ApplyBarFill(frame.rank)
        end
        local cards = frame.book and frame.book.cards
        if not cards then return end
        for _, card in ipairs(cards) do
            if CanStyle(card) and skin.Panel and card.border and card.border._frame then
                skin.Panel(card, {noBg = true})
                if card.fill then
                    card.fill:SetColorTexture(0, 0, 0, PANE_WASH_ALPHA)
                    card.fill:SetAlpha(1)
                end
                card.border._frame:SetAlpha(0)
            end
            if skin.ApplyBarFill and CanStyle(card.bar) and card.bar:GetObjectType() == "StatusBar" then
                skin.ApplyBarFill(card.bar)
            end
        end
    end

    function controls.Border(frame, edge, panel)
        if dropdownDepth > 0 and frame then dropdownEdges[frame] = edge end
        if not panel or not marketPanes[frame] or not (edge and edge._frame) or not GetSkin() or not CanStyle(frame) then return end
        edge._frame:SetAlpha(0)
        return true
    end

    local function Dropdown(button, skin)
        local edge = dropdownEdges[button]
        dropdownEdges[button] = nil
        if not (skin.Dropdown and edge and edge._frame) then return end
        skin.Dropdown(button)
        edge._frame:SetAlpha(0)
    end

    function controls.HookMarket(market)
        local tabs = market and market.Tabs
        if not tabs or tabs == marketTabs or type(tabs.Build) ~= "function" then return end
        marketTabs = tabs
        local build = tabs.Build
        tabs.Build = function(parent, ...)
            if parent then
                -- This factory is used only by the Market window and its auction-house dock.
                windows[parent] = "marketWindow"
                if parent.close then Apply(parent.close, Close) end
            end
            return build(parent, ...)
        end
    end

    -- Bind only colors passed by reference from Naowh's palette. A label the
    -- addon recolors later (for example for item quality) returns to its ownership.
    function controls.HookPalette(naowh)
        local font = naowh.Font
        if type(font) ~= "function" then return end
        local theme = naowh.THEME
        local roles = {}
        for _, name in ipairs({"fg", "muted", "accent", "accentSoft"}) do
            local color = theme[name]
            if type(color) == "table" then roles[color] = name end
        end
        naowh.Font = function(parent, size, flags, color, ...)
            local label = font(parent, size, flags, color, ...)
            local role = roles[color or theme.fg]
            local professions = naowh.Professions
            local style = professions and professions.Style
            if label and color and style and color == style.GOLD_RGB and InProfessionDetail(parent)
                    and CanStyle(parent) and GetSkin() and theme.muted then
                local muted = theme.muted
                label:SetTextColor(muted.r, muted.g, muted.b, 1)
                role = "muted"
            end
            if role and label and label.GetTextColor and CanStyle(parent) and Surface(parent) then
                local r, g, b = label:GetTextColor()
                labels[label] = {role = role, r = r, g = g, b = b}
            end
            return label
        end
    end

    local function PlainChannel(value)
        return type(value) == "number" and not (issecretvalue and issecretvalue(value))
    end

    local function TrackFill(region, theme, role, alpha)
        local state = {role = role, r = theme[role].r, g = theme[role].g, b = theme[role].b, a = alpha or 1}
        fills[region] = state
        hooksecurefunc(region, "SetColorTexture", function(_, r, g, b, a)
            if state.painting or fills[region] ~= state then return end
            if not (PlainChannel(r) and PlainChannel(g) and PlainChannel(b)
                    and (PlainChannel(a) or (not (issecretvalue and issecretvalue(a)) and a == nil))) then return end
            local color = theme[role]
            if r ~= color.r or g ~= color.g or b ~= color.b then
                fills[region] = nil
            else
                state.r, state.g, state.b, state.a = r, g, b, a or 1
            end
        end)
    end

    local function PaintRecipeRow(region, state, skin)
        local getter = state.selected and skin.GetAccentColor or skin.GetPanelColor
        if not getter or not NS.Utils.IsAccessibleFrame(region) then return end
        local r, g, b = getter()
        if not (PlainChannel(r) and PlainChannel(g) and PlainChannel(b))
                or (r == state.r and g == state.g and b == state.b) then return end
        region:SetColorTexture(r, g, b, state.selected and RECIPE_SELECTED_ALPHA or RECIPE_HEADER_ALPHA)
        state.r, state.g, state.b = r, g, b
    end

    local function StyleRecipeRow(frame, region, selected)
        local root = _G.NaowhForeverProfessions
        if not (root and root.list and frame and frame:GetParent() == root.list
                and frame:GetObjectType() == "Button" and CanStyle(frame)) then return end
        local skin = GetSkin()
        if not skin then return end
        local state = {selected = selected}
        recipeRows[region] = state
        PaintRecipeRow(region, state, skin)
        return true
    end

    function controls.RefreshPalette(theme)
        local skin = GetSkin()
        if skin then
            for region, state in pairs(recipeRows) do PaintRecipeRow(region, state, skin) end
            for button, accented in pairs(reloadButtons) do
                if accented then Apply(button, Reload) end
            end
        end
        for region, saved in pairs(fills) do
            local color = theme[saved.role]
            if NS.Utils.IsAccessibleFrame(region) and (saved.r ~= color.r or saved.g ~= color.g or saved.b ~= color.b) then
                saved.painting = true
                region:SetColorTexture(color.r, color.g, color.b, saved.a)
                saved.r, saved.g, saved.b = color.r, color.g, color.b
                saved.painting = nil
            end
        end
        for label, saved in pairs(labels) do
            if NS.Utils.IsAccessibleFrame(label) then
                local r, g, b, a = label:GetTextColor()
                if PlainChannel(r) and PlainChannel(g) and PlainChannel(b) and PlainChannel(a) then
                    if r ~= saved.r or g ~= saved.g or b ~= saved.b then
                        labels[label] = nil
                    else
                        local color = theme[saved.role]
                        if r ~= color.r or g ~= color.g or b ~= color.b then
                            label:SetTextColor(color.r, color.g, color.b, a)
                            saved.r, saved.g, saved.b = label:GetTextColor()
                        end
                    end
                end
            end
        end
    end

    function controls.Hook(naowh, parts, useColors)
        local translate = type(naowh.L) == "function" and naowh.L
        reloadText = translate and translate("Reload UI") or "Reload UI"
        if type(naowh.AccentBorder) == "function" then
            hooksecurefunc(naowh, "AccentBorder", function(button)
                if reloadButtons[button] ~= nil then
                    reloadButtons[button] = true
                    Apply(button, Reload)
                end
            end)
        end
        trainingActions[translate and translate("Skip") or "Skip"] = true
        trainingActions[translate and translate("Restore") or "Restore"] = true
        if type(parts.SearchBox) == "function" then
            local searchBox = parts.SearchBox
            parts.SearchBox = function(parent, ...)
                local box = searchBox(parent, ...)
                if box and Surface(parent) then Apply(box, EditBox) end
                return box
            end
        end
        if type(naowh.NewEditBox) == "function" then
            local newEditBox = naowh.NewEditBox
            naowh.NewEditBox = function(parent, ...)
                local box = newEditBox(parent, ...)
                -- Shared SearchBox adds its glyph later. Standalone quantity fields in
                -- Professions and Shopping List are ready to style at this factory.
                if box and (windows[parent] == "shoppingListWindow" or InProfessionDetail(parent)) then
                    Apply(box, EditBox)
                end
                return box
            end
        end
        if type(parts.PaintTabs) == "function" then
            hooksecurefunc(parts, "PaintTabs", function(bar)
                local surface = not (bar.asButtons or bar.plain) and Surface(bar)
                if surface and surface ~= "settings" then Apply(bar, PaintTabs) end
            end)
        end
        local ui = naowh.UI
        if ui and type(ui.BuildDropdownControl) == "function" then
            local buildDropdown = ui.BuildDropdownControl
            ui.BuildDropdownControl = function(parent, ...)
                if not GetSkin() or Surface(parent) ~= "marketWindow" then return buildDropdown(parent, ...) end
                dropdownDepth = dropdownDepth + 1
                local ok, button, label = pcall(buildDropdown, parent, ...)
                dropdownDepth = dropdownDepth - 1
                if not ok then error(button, 0) end
                if button then Apply(button, Dropdown) end
                return button, label
            end
        end
        if type(naowh.Solid) == "function" then
            local solid = naowh.Solid
            naowh.Solid = function(frame, layer, color, alpha)
                local region = solid(frame, layer, color, alpha)
                local style = naowh.Market and naowh.Market.Style
                -- Finder, Browse, Sell and Ledger use this exact panel-fill recipe.
                if style and layer == "BACKGROUND" and color == naowh.THEME.fg
                        and alpha == style.PANEL_FILL and GetSkin() and Surface(frame) == "marketWindow"
                        and not InCombatLockdown() and CanStyle(frame) then
                    region:SetColorTexture(0, 0, 0, PANE_WASH_ALPHA)
                    marketPanes[frame] = true
                elseif useColors and layer == "BACKGROUND" then
                    local theme = naowh.THEME
                    -- RecipeList.NewRow uses the line for its category header
                    -- and the accent for its selected layer. Its pool owns visibility.
                    if (color == theme.line or color == theme.accent) and color
                            and StyleRecipeRow(frame, region, color == theme.accent) then return region end
                    local role = (not color or color == theme.panel) and "panel" or color == theme.bg and "bg"
                    if role and CanStyle(frame) and Surface(frame) then TrackFill(region, theme, role, alpha) end
                end
                return region
            end
        end
    end

    return controls
end
