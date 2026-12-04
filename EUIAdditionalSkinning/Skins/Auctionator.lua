local ADDON, ns = ...
-- Auctionator. What is skinned, the frame map and the reasoning: docs/skins/Auctionator.md.
local RELEVANT_LOADS = {
    Blizzard_AuctionUI = true,
    Blizzard_AuctionHouseUI = true,
    Blizzard_CraftingOrders = true,
    Blizzard_ObjectiveTracker = true,
    Blizzard_Professions = true,
    Blizzard_TradeSkillUI = true,
}
local function DefineSkin()
ns.Skin("Auctionator", {
    available = function() return _G.Auctionator and _G.Auctionator.Tabs and _G.Auctionator.Tabs.State end,
    events = {"AUCTION_HOUSE_SHOW", "ADDON_LOADED"},
    -- Bordered controls inside the modern auction house, soft ones on AuctionFrame.
    style = function(S, module)
        local raw, soft = S, ns.CreateSoftSkin(S, module)
        -- Auctionator chooses the header primitive after inspecting the list's own layout.
        return setmetatable({SortHeaderBar = false, NativeSortHeaderBar = raw.SortHeaderBar,
            RefreshSoftBorders = soft.RefreshSoftBorders},
            {__index = function(_, key) if _G.AuctionHouseFrame then return raw[key] end return soft[key] end})
    end,
    build = function(C)
        local S, H, refresh = C.S, C.H, C.refresh
        local A = _G.Auctionator

        -- 1. State, keyed by frame (one-off work is marked with H.Once instead)
        local headers, panels, stripAt, itemBorders, radioMarks = {}, {}, {}, {}, {}
        local headerStyle, nativeColumns, fittedColumns = {}, {}, {}
        local rowWidths, refreshes, refreshHosts, coppers = {}, {}, {}, {}
        local discoveryDirty = true

        -- 2. Context
        local function Modern() return H.Allowed(_G.AuctionHouseFrame) end
        -- A tab panel inside the skinned auction house window gets no shell of its own.
        local function ContentMode() return Modern() and "controls" or "content" end
        -- Follow EUI's auction house style: stock under "off" or the Blizzard/Classic look.
        local function Stock()
            local EUI = _G.EllesmereUI
            if not (_G.AuctionHouseFrame and EUI and EUI.GetBlizzWindowStyle) then return false end
            local style = EUI.GetBlizzWindowStyle("auctionhouse")
            return style == "off" or style == "blizzard"
        end
        local function Remember(f, mode)
            if not f or not f.GetObjectType then return end
            C.AddRoot(f, mode == "content" and ContentMode() or mode)
            refresh()
        end

        -- 3. Panels and tables
        local function Panel(f)
            if H.Allowed(f) and not panels[f] then
                local artwork = H.Artwork(f)
                S.Panel(f)
                panels[f] = artwork
                if f.SetBackdrop then f:SetBackdrop(nil) end
            end
            if type(panels[f]) == "table" then
                for region, alpha in pairs(panels[f]) do region:SetAlpha(alpha) end
            end
        end
        local function Row(row)
            if H.Once(row, "row") then
                if row.NormalTexture then H.Fade(row.NormalTexture) end
                if H.Texture(row.HighlightTexture) then row.HighlightTexture:SetColorTexture(1, 1, 1, 0.1) end
                if H.Texture(row.SelectedHighlight) then row.SelectedHighlight:SetColorTexture(1, 1, 1, 0.15) end
            end
            for _, cell in pairs(row.cells) do
                local icon = type(cell) == "table" and H.Texture(cell.Icon)
                if icon and H.Once(cell, "square") then
                    S.SquareIcon(icon)
                    if cell.IconBorder then H.Fade(cell.IconBorder) end
                end
            end
        end
        local function RowIfCells(row) if row.cells then Row(row) end end
        local PlainNumber = ns.PlainNumber

        local function HorizontalAnchor(area, index, list)
            local point, parent, relative, x = area:GetPoint(index)
            if issecretvalue and (issecretvalue(point) or issecretvalue(parent) or issecretvalue(relative)
                or issecretvalue(x)) then return end
            if parent == list and point == relative and (x or 0) == 0 then return point end
        end

        local function FillsListWidth(area, list)
            if area == list then return true end
            if not (area.GetNumPoints and area.GetPoint) then return false end
            local points = area:GetNumPoints()
            if not PlainNumber(points) or points ~= 2 then return false end
            local first, second = HorizontalAnchor(area, 1, list), HorizontalAnchor(area, 2, list)
            return (first == "TOPLEFT" and second == "BOTTOMRIGHT")
                or (first == "BOTTOMRIGHT" and second == "TOPLEFT")
        end

        local function UseNativeHeader(list, container, area)
            if not (Modern() and S.NativeSortHeaderBar and list.GetLeft and list.GetRight
                and container.GetHeight and container.GetLeft and FillsListWidth(area, list)) then return false end
            -- The host strip is 24px high and starts 2px above the header.
            local NATIVE_DEPTH = 22
            local height = container:GetHeight()
            if not PlainNumber(height) or height < NATIVE_DEPTH then return false end
            return true
        end

        local function NativeHeaderArt(frame, key)
            local engine = ns.GetNativeWindowEngine and ns.GetNativeWindowEngine()
            local data = engine and engine.FFD[frame]
            return data and data[key]
        end

        local function NativeHeader(list, container, state)
            local blocked
            for _, column in ipairs(H.Children(container)) do
                if not H.Allowed(column) then
                    blocked = true
                elseif column:GetObjectType() == "Button" and nativeColumns[column] ~= container then
                    nativeColumns[column] = container
                    headers[column] = true
                    state.dirty = true
                end
            end
            if blocked then return end
            local left, right, headerLeft = list:GetLeft(), list:GetRight(), container:GetLeft()
            if not (PlainNumber(left) and PlainNumber(right) and PlainNumber(headerLeft) and right > left) then return end
            local top = container.GetTop and container:GetTop()
            local bottom = container.GetBottom and container:GetBottom()
            top, bottom = PlainNumber(top) and top or nil, PlainNumber(bottom) and bottom or nil
            if state.dirty or state.container ~= container or state.left ~= left or state.right ~= right
                or state.headerLeft ~= headerLeft or state.top ~= top or state.bottom ~= bottom then
                S.NativeSortHeaderBar(list)
                local fitted = headers[container]
                if fitted then fitted:SetAlpha(0) end
                for _, column in ipairs(H.Children(container)) do
                    local hover = NativeHeaderArt(column, "hover")
                    if hover then hover:SetAlpha(1) end
                    if fittedColumns[column] then fittedColumns[column]:SetAlpha(0) end
                end
                state.dirty, state.container = nil, container
                state.left, state.right, state.headerLeft, state.top, state.bottom = left, right, headerLeft, top, bottom
            end
        end

        -- Header strip spanning a narrower or wider scroll area, so the wash and headers align.
        local function CustomHeader(list, container, area, switched)
            if switched then
                local nativeStrip = NativeHeaderArt(list, "strip")
                if nativeStrip then nativeStrip:SetAlpha(0) end
            end
            if not headers[container] then
                local strip = container:CreateTexture(nil, "BACKGROUND", nil, 1)
                local pr, pg, pb = S.GetPanelColor and S.GetPanelColor()
                strip:SetColorTexture((pr or 0.06) * 0.4, (pg or 0.06) * 0.4, (pb or 0.07) * 0.4, 0.5)
                strip:SetAllPoints(container)
                headers[container] = strip
            end
            if switched then headers[container]:SetAlpha(1) end
            local left, right, rowLeft, rowRight
            if area.GetLeft and container.GetLeft then
                left, right, rowLeft, rowRight = area:GetLeft(), area:GetRight(), container:GetLeft(), container:GetRight()
            end
            local at = stripAt[container]
            if PlainNumber(left) and PlainNumber(right) and PlainNumber(rowLeft) and PlainNumber(rowRight)
                and not (at and at[1] == left - rowLeft and at[2] == right - rowRight) then
                if not at then at = {}; stripAt[container] = at end
                at[1], at[2] = left - rowLeft, right - rowRight
                local strip = headers[container]
                strip:ClearAllPoints()
                strip:SetPoint("TOPLEFT", container, "TOPLEFT", at[1], 0)
                strip:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", at[2], 0)
            end
            for _, column in ipairs(H.Children(container)) do
                if H.Allowed(column) and column:GetObjectType() == "Button" then
                    local new = not fittedColumns[column] and column.CreateTexture
                    local nativeHover = (new or switched) and NativeHeaderArt(column, "hover")
                    if new then
                        for _, key in ipairs({"Left", "Middle", "Right"}) do H.Fade(column[key]) end
                        for _, region in ipairs(H.Regions(column)) do
                            if region ~= nativeHover and H.Texture(region) then H.Fade(region) end
                        end
                        local hover = column:CreateTexture(nil, "HIGHLIGHT")
                        hover:SetColorTexture(1, 1, 1, 0.1); hover:SetAllPoints(column)
                        fittedColumns[column] = hover
                        headers[column] = true
                    end
                    if switched or new then
                        if nativeHover then nativeHover:SetAlpha(0) end
                        if fittedColumns[column] then fittedColumns[column]:SetAlpha(1) end
                    end
                    local label = column.GetFontString and column:GetFontString()
                    if label and S.White then S.White(label) end
                end
            end
        end

        local function StyleList(list, container)
            if not H.Allowed(container) or not container.CreateTexture then return end
            local area = H.Allowed(list.ScrollArea) and list.ScrollArea or list
            local state = headerStyle[list]
            if not state then
                state = {}
                headerStyle[list] = state
                H.Script(list, "OnSizeChanged", refresh)
            end
            local native = UseNativeHeader(list, container, area)
            local replaced = state.previousContainer ~= container
            if replaced then
                H.Script(container, "OnSizeChanged", refresh)
                local strip = headers[state.previousContainer]
                if strip then strip:SetAlpha(0) end
            end
            if state.area ~= area then
                if area ~= list then H.Script(area, "OnSizeChanged", refresh) end
                state.area = area
            end
            if native then
                if not state.native then state.dirty = true end
                NativeHeader(list, container, state)
            else
                CustomHeader(list, container, area, replaced or state.native ~= native)
            end
            state.native, state.previousContainer = native, container
            H.Pooled(list.ScrollArea and list.ScrollArea.ScrollBox or list.ScrollBox, RowIfCells)
        end

        -- 4. Controls
        -- Inside one of Auctionator's settings frames (AuctionatorConfig*Frame); answered once per frame.
        local configs = setmetatable({}, {__mode = "k"})
        local function IsConfig(f)
            local known = configs[f]
            if known ~= nil then return known end
            local node = f
            known = false
            for _ = 1, 16 do
                if not H.Allowed(node) then break end
                local name = node.GetName and node:GetName()
                if type(name) == "string" and name:match("^AuctionatorConfig.*Frame$") then known = true; break end
                node = node.GetParent and node:GetParent()
            end
            configs[f] = known
            return known
        end
        local function Radio(button)
            if not H.Allowed(button) then return end
            S.Checkbox(button)
            if not button.CreateTexture or not button.GetChecked then return end
            if not radioMarks[button] then
                local mark = button:CreateTexture(nil, "OVERLAY", nil, 7)
                mark:SetSize(6, 6); mark:SetPoint("CENTER"); radioMarks[button] = mark
                if button.GetCheckedTexture then H.Fade(button:GetCheckedTexture()) end
                if button.GetDisabledCheckedTexture then H.Fade(button:GetDisabledCheckedTexture()) end
                H.Hook(button, "SetChecked", function() Radio(button) end)
                H.Script(button, "OnClick", function() Radio(button) end)
            end
            local r, g, b = S.GetAccentColor()
            radioMarks[button]:SetColorTexture(r, g, b, 1)
            radioMarks[button]:SetShown(button:GetChecked() and true or false)
        end
        -- Item buttons: square icon plus a 1px ring in the item's quality colour.
        local function Item(f, icon)
            -- The public item primitive assumes a Blizzard item slot. Custom Auctionator
            -- buttons still need their own ring and direct colour-update hooks.
            if S.ItemButton and icon == (f.Icon or f.icon)
                and type(f.SetItemButtonTexture) == "function" and type(f.SetItemButtonQuality) == "function" then
                S.ItemButton(f)
                H.Fade(f.EmptySlot)
                return
            end
            local modern = Modern()
            local border = H.Texture(f.IconBorder)
            if border and not itemBorders[f] and f.CreateTexture then
                local lines = {}
                for _, side in ipairs({"Top", "Bottom", "Left", "Right"}) do
                    local line = f:CreateTexture(nil, "OVERLAY", nil, 6)
                    f["euiQuality" .. side] = line; lines[#lines + 1] = line
                    if modern then
                        if side == "Top" then line:SetPoint("BOTTOMLEFT", icon, "TOPLEFT", -1, 0); line:SetPoint("BOTTOMRIGHT", icon, "TOPRIGHT", 1, 0)
                        elseif side == "Bottom" then line:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", -1, 0); line:SetPoint("TOPRIGHT", icon, "BOTTOMRIGHT", 1, 0)
                        elseif side == "Left" then line:SetPoint("TOPRIGHT", icon, "TOPLEFT", 0, 1); line:SetPoint("BOTTOMRIGHT", icon, "BOTTOMLEFT", 0, -1)
                        else line:SetPoint("TOPLEFT", icon, "TOPRIGHT", 0, 1); line:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 0, -1) end
                        if side == "Top" or side == "Bottom" then line:SetHeight(1) else line:SetWidth(1) end
                    elseif side == "Top" or side == "Bottom" then
                        local edge = side:upper(); line:SetPoint(edge .. "LEFT"); line:SetPoint(edge .. "RIGHT"); line:SetHeight(1)
                    else
                        local edge = side:upper(); line:SetPoint("TOP" .. edge); line:SetPoint("BOTTOM" .. edge); line:SetWidth(1)
                    end
                end
                itemBorders[f] = lines
                H.Hook(border, "SetVertexColor", function() Item(f, icon) end)
            end
            -- Keep regions are registered after creation so EUI's restrip leaves them.
            H.Action(f, {"Icon", "icon", "IconSelectedHighlight", "Highlight",
                "euiQualityTop", "euiQualityBottom", "euiQualityLeft", "euiQualityRight"})
            icon:SetAlpha(1)
            if modern then H.Squared(f, icon) else S.SquareIcon(icon, f) end
            if H.Texture(f.EmptySlot) then H.Fade(f.EmptySlot) end
            H.Fade(border)
            if itemBorders[f] and border.GetVertexColor then
                local r, g, b, a = border:GetVertexColor()
                -- Grey and white (poor, common) rings fall back to the black edge.
                local plain = modern and math.max(r, g, b) - math.min(r, g, b) < 0.1
                for _, line in ipairs(itemBorders[f]) do line:SetColorTexture(r, g, b, a or 1); line:SetAlpha(plain and 0 or 1) end
            end
        end
        -- Option widgets wrap a dropdown whose arrow is a child button of its own.
        local function Dropdown(dropdown)
            if not H.Once(dropdown, "dropdown") then return end
            S.Dropdown(dropdown)
            for _, child in ipairs(H.Children(dropdown)) do
                if H.Allowed(child) and child:GetObjectType() == "Button" then
                    for _, region in ipairs(H.Regions(child)) do if H.Texture(region) then H.Fade(region) end end
                end
            end
        end
        -- Per-field reset buttons stay a bare icon (a block reads as a stray box when the icon hides).
        local function Reset(button)
            if not button.CreateTexture or not H.Once(button, "reset") then return end
            local icon = H.Texture(button.texture) or H.Texture(button.Icon)
            for _, region in ipairs(H.Regions(button)) do
                if H.Texture(region) and region ~= icon then H.Fade(region) end
            end
            if icon then icon:SetDrawLayer("OVERLAY") end
            local hover = button:CreateTexture(nil, "HIGHLIGHT")
            hover:SetColorTexture(1, 1, 1, 0.1); hover:SetAllPoints(button)
        end
        -- Number inputs draw their text with the EditBox's own font, which the walk (FontStrings only)
        -- never reaches: EUI's font, rewritten only when it differs.
        local function NumberFont(box)
            if not (S.Font and S.GetFont and box.GetFont) then return end
            local path, flags = S.GetFont()
            local current, _, currentFlags = box:GetFont()
            if current ~= path or (currentFlags or "") ~= (flags or "") then S.Font(box) end
        end
        local function Center(box)
            -- Auctionator 341+ wraps the quantity EditBox (Quantity.InputBox); older layouts expose
            -- the EditBox directly.
            if H.Allowed(box) and box:GetObjectType() ~= "EditBox" then box = box.InputBox end
            if not H.Allowed(box) or box:GetObjectType() ~= "EditBox" then return end
            NumberFont(box)
            if not H.Once(box, "center") then return end
            S.EditBox(box)
            box:SetJustifyH("CENTER")
            if box.SetJustifyV then box:SetJustifyV("MIDDLE") end
            box:SetTextInsets(0, 0, 0, 0)
            -- LargeInputBox templates can anchor the shown number on a FontString of their own:
            -- center that rectangle too. Field labels keep their place.
            for _, region in ipairs(H.Regions(box)) do
                if H.Allowed(region) and region:GetObjectType() == "FontString"
                    and region ~= box.Label and region ~= box.label then
                    region:ClearAllPoints()
                    region:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
                    region:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
                    region:SetJustifyH("CENTER")
                    if region.SetJustifyV then region:SetJustifyV("MIDDLE") end
                end
            end
        end
        -- Inner tabs: dark-active, or flat (no plate) where they sit above the main tab row.
        local function InnerTab(tab, selected, flat)
            if Modern() and S.Tab and H.Allowed(tab) and H.Once(tab, "inner") then
                if flat then
                    S.Tab(tab)
                    for _, region in ipairs(H.Regions(tab)) do
                        if H.Texture(region) and region:GetDrawLayer() == "BACKGROUND" then H.Fade(region) end
                    end
                else S.Tab(tab) end
            end
            H.Tab(tab, selected or false)
            if tab.ActiveMarker then H.Fade(tab.ActiveMarker) end
            H.Script(tab, "OnClick", refresh)
        end

        -- 5. Sell form
        local MONEY_KEYS = {"GoldBox", "SilverBox", "CopperBox"}
        -- Coin icons are small square textures on each box; edge art is tall and thin.
        local function Money(f)
            for _, key in ipairs(MONEY_KEYS) do
                local box = f[key]
                if H.Allowed(box) then NumberFont(box) end
                if H.Allowed(box) and H.Once(box, "money") then
                    local coins = {}
                    for _, region in ipairs(H.Regions(box)) do
                        local w, h = region.GetSize and region:GetSize()
                        if H.Texture(region) and w and h and w > 0 and w <= 18 and math.abs(w - h) < 2 then coins[#coins + 1] = region end
                    end
                    S.EditBox(box)
                    local name = box.GetName and box:GetName()
                    if name then for _, suffix in ipairs({"Left", "Middle", "Right"}) do H.Fade(_G[name .. suffix]) end end
                    for _, coin in ipairs(coins) do coin:SetAlpha(1) end
                    -- EUI's sell inputs run 5px shorter than Blizzard's.
                    local height = box.GetHeight and box:GetHeight()
                    if height and height > 5 then box:SetHeight(height - 5) end
                end
            end
            if H.Allowed(f.CopperBox) and H.Once(f, "coppers") then coppers[#coppers + 1] = f.CopperBox end
        end
        -- 4px between a box and the button right of it, measured once the layout exists.
        local function Clear(box, scope)
            if not H.Allowed(box) or not box.GetRight then return end
            local left, right, top, bottom = box:GetLeft(), box:GetRight(), box:GetTop(), box:GetBottom()
            if not (left and right and top and bottom) or not H.Once(box, "clear") then return end
            local gap
            local function find(f, depth)
                for _, child in ipairs(H.Children(f)) do
                    if H.Allowed(child) and child ~= box and child:GetObjectType() == "Button" and child.GetLeft then
                        local l, t, b = child:GetLeft(), child:GetTop(), child:GetBottom()
                        if l and t and b and l > left and l < right + 4 and t > bottom and b < top and (not gap or l - right < gap) then gap = l - right end
                    end
                    if depth < 3 then find(child, depth + 1) end
                end
            end
            find(scope, 0)
            if not gap or gap >= 4 then return end
            local shrink, points, moved = 4 - gap, {}, false
            for index = 1, box:GetNumPoints() do points[index] = {box:GetPoint(index)} end
            for _, p in ipairs(points) do
                if p[1]:find("RIGHT") then p[4] = (p[4] or 0) - shrink; moved = true end
            end
            if moved then
                box:ClearAllPoints()
                for _, p in ipairs(points) do box:SetPoint(p[1], p[2], p[3], p[4] or 0, p[5] or 0) end
            else box:SetWidth(box:GetWidth() - shrink) end
        end
        -- Labels gold as on Blizzard's Sell tab: letters and no digits (values keep their colour).
        local function Gold(f, depth)
            if not H.Allowed(f) or depth > 6 then return end
            local kind = f:GetObjectType()
            if kind == "Button" or kind == "EditBox" or kind == "CheckButton" then return end
            local r, g, b = NORMAL_FONT_COLOR:GetRGB()
            for _, region in ipairs(H.Regions(f)) do
                if region:GetObjectType() == "FontString" then
                    local text = region:GetText()
                    local cr, cg, cb = region:GetTextColor()
                    if type(text) == "string" and text:find("%a") and not text:find("%d") and cr > 0.95 and cg > 0.95 and cb > 0.95 then
                        region:SetTextColor(r, g, b)
                    end
                end
            end
            for _, child in ipairs(H.Children(f)) do Gold(child, depth + 1) end
        end

        -- 6. Layout, measured once the frames exist
        local function AlignTabs(row, first, zone)
            if not (H.Allowed(row) and H.Allowed(first) and H.Allowed(zone)) or not first.GetLeft then return end
            local from, to = first:GetLeft(), zone:GetLeft()
            if not (from and to) or not H.Once(row, "align") then return end
            if math.abs(to - from) > 0.5 then H.Shift(row, to - from, 0) end
        end
        local function SearchGap(f)
            local options, tabs = f.SearchOptions, f.ContainerTabs
            if not (H.Allowed(options) and H.Allowed(options.SearchString) and tabs and H.Allowed(tabs.ListsTab))
                or not options.SearchString.GetBottom then return end
            local bottom, top = options.SearchString:GetBottom(), tabs.ListsTab:GetTop()
            if not (bottom and top) or not H.Once(options, "gap") then return end
            if bottom - top < 6 then H.Shift(options, 0, 6 - (bottom - top)) end
        end
        -- New List / Import / Export: equal widths, 4px apart, inside the lists column.
        local function ListButtons(f)
            local lists, buttons = f.ListsContainer, {f.NewListButton, f.ImportButton, f.ExportButton}
            if not (H.Allowed(lists) and lists.GetWidth) then return end
            for index = 1, 3 do if not H.Allowed(buttons[index]) then return end end
            local width = lists:GetWidth()
            if not width or width <= 8 or rowWidths[lists] == width then return end
            rowWidths[lists] = width
            local previous
            for _, button in ipairs(buttons) do
                button:ClearAllPoints(); button:SetWidth((width - 8) / 3)
                if previous then button:SetPoint("LEFT", previous, "RIGHT", 4, 0)
                else button:SetPoint("TOPLEFT", lists, "BOTTOMLEFT", 0, -6) end
                previous = button
            end
        end
        -- Legacy AuctionFrame: one search row, lists below it.
        local function SearchLayout(f)
            local options = f.SearchOptions
            if not _G.AuctionFrame or not options or not options.SearchLabel or not options.SearchString
                or not options.SearchButton or not options.SearchLabel.ClearAllPoints or not H.Once(f, "layout") then return end
            options.SearchLabel:ClearAllPoints(); options.SearchLabel:SetPoint("TOPLEFT", options, "TOPLEFT", 12, -10)
            options.SearchString:ClearAllPoints(); options.SearchString:SetPoint("LEFT", options.SearchLabel, "RIGHT", 12, 0)
            local previous = options.SearchString
            for _, key in ipairs({"ResetSearchStringButton", "SearchButton", "MoreButton", "AddToListButton", "FullScanButton"}) do
                local button = options[key]
                if H.Allowed(button) and button.ClearAllPoints then
                    button:ClearAllPoints(); button:SetPoint("LEFT", previous, "RIGHT", 6, 0); previous = button
                end
            end
            for _, key in ipairs({"ListsContainer", "RecentsContainer"}) do
                local list = f[key]
                if H.Allowed(list) and list.ClearAllPoints then
                    list:ClearAllPoints(); list:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -84)
                    list:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, key == "ListsContainer" and 35 or 10)
                end
            end
            if H.Allowed(f.ContainerTabs) and f.ListsContainer then
                f.ContainerTabs:ClearAllPoints(); f.ContainerTabs:SetPoint("BOTTOMLEFT", f.ListsContainer, "TOPLEFT", 0, 4)
            end
        end

        -- 7. Refresh buttons: by icon name, or as icon-only buttons on a known panel
        local REFRESH_HOSTS = {"AuctionatorCancellingFrame", "AuctionatorBuyItemFrame", "AuctionatorBuyCommodityFrame"}
        local function RefreshHost(host)
            if not H.Allowed(host) or refreshHosts[host] then return end
            refreshHosts[host] = true
            for _, child in ipairs(H.Children(host)) do refreshes[child] = nil end -- re-ask once the panel is known
        end
        local function PanelRefresh(button)
            if not (H.Allowed(button) and button:GetObjectType() == "Button" and H.Texture(button.Icon)) then return false end
            return not button.IconBorder and not button.EmptySlot and not (button.GetFontString and button:GetFontString())
        end
        local function Named(texture)
            if not H.Texture(texture) then return false end
            local atlas = texture.GetAtlas and texture:GetAtlas()
            local path = texture.GetTexture and texture:GetTexture()
            return type(atlas) == "string" and atlas:find("[Rr]efresh") ~= nil
                or type(path) == "string" and path:find("[Rr]efresh") ~= nil
        end
        local function IsRefresh(button)
            local known = refreshes[button]
            if known == nil then
                local parent = button.GetParent and button:GetParent()
                known = Named(button.Icon) or (button.GetNormalTexture and Named(button:GetNormalTexture()))
                    or (parent and refreshHosts[parent] and PanelRefresh(button)) or false
                refreshes[button] = known
            end
            return known
        end

        -- 8. Share the native shell and tab row with the three built-in views.
        local NATIVE_TABS = {"AuctionHouseFrameBuyTab", "AuctionHouseFrameSellTab", "AuctionHouseFrameAuctionsTab"}
        local suppressedZone, zoneAlpha

        local function RestoreZone()
            local alpha = H.Allowed(suppressedZone) and suppressedZone:GetAlpha()
            if PlainNumber(alpha) and alpha == 0 then suppressedZone:SetAlpha(zoneAlpha) end
            suppressedZone, zoneAlpha = nil, nil
        end

        local function NativeChrome(host, active)
            if not active then
                if suppressedZone then RestoreZone() end
                return
            end
            local engine = ns.GetNativeWindowEngine and ns.GetNativeWindowEngine()
            local frames = engine and engine.FFD
            local data = frames and frames[host]
            -- The public facade has no handle for the native auction-house dividers.
            local zone = data and data.zoneHost
            if suppressedZone and suppressedZone ~= zone then RestoreZone() end
            if H.Allowed(zone) and zone:GetParent() == host then
                local alpha = zone:GetAlpha()
                if PlainNumber(alpha) and alpha ~= 0 then
                    suppressedZone, zoneAlpha = zone, alpha
                    zone:SetAlpha(0)
                end
            end
            if not (frames and S.SetTabSelection) then return end
            -- EUI leaves the previous tab lit when LibAHTab clears the native display mode.
            -- EUI resumes its normal selection as soon as a native display mode is set.
            for _, name in ipairs(NATIVE_TABS) do
                local tab = _G[name]
                local state = tab and frames[tab]
                if state and state.underline and state.selOverride ~= false and H.Allowed(tab) then
                    S.SetTabSelection(tab, false)
                end
            end
        end

        local function ModernTabs()
            local host, container = _G.AuctionHouseFrame, _G.AuctionatorAHTabsContainer
            if not (Modern() and container and type(container.Tabs) == "table") then return end
            H.Hook(host, "SetDisplayMode", refresh)
            H.Script(host, "OnHide", refresh)
            H.Script(host, "OnShow", refresh)
            local previous = host.Tabs and host.Tabs[#host.Tabs]
            local active = false
            for _, tab in ipairs(container.Tabs) do
                if H.Allowed(tab) then
                    local view = tab.frameRef
                    local shown = H.Allowed(view) and view.IsVisible and view:IsVisible()
                    local selected = not active and not (issecretvalue and issecretvalue(shown)) and shown == true
                    if selected then active = true end
                    H.Tab(tab, selected)
                    if previous and H.Once(tab, "chain") then
                        -- One physical pixel apart and 2px shorter, as EUI's own tab rows.
                        if tab.SetHitRectInsets then tab:SetHitRectInsets(0, 0, 0, 0) end
                        local height = tab:GetHeight(); if height and height > 2 then tab:SetHeight(height - 2) end
                        tab:ClearAllPoints(); tab:SetPoint("LEFT", previous, "RIGHT", H.Pixel(tab), 0)
                    end
                    previous = tab
                    H.Script(tab, "OnClick", refresh)
                    if view then H.Script(view, "OnShow", refresh); H.Script(view, "OnHide", refresh) end
                end
            end
            NativeChrome(host, active)
        end

        -- 9. Visit: every frame under a root, every pass (constant lists live outside it)
        local PRICE_TABS = {"CurrentPricesTab", "PriceHistoryTab", "YourHistoryTab"}
        local LEGACY_TABS = {"HistoryButton", "CurrentPricesButton", "YourHistoryButton"}
        local ICON_BUTTONS = {"RefreshButton", "ResetSearchStringButton"}
        local CLEAR_INSETS = {"ShoppingResultsInset", "HistoricalPriceInset", "BagInset", "ListsContainer", "RecentsContainer"}
        local LEGACY_PANELS = {"ShoppingResultsInset", "BagInset", "HistoricalPriceInset", "ListsContainer", "RecentsContainer", "ScrollArea"}
        local MODERN_FONTS = {"Title", "NoResultsText", "ResultsText"}
        local LEGACY_FONTS = {"Title", "SearchLabel", "Deposit", "Total", "NoResultsText", "ResultsText"}
        local function Visit(_, f, kind)
            local modern = Modern()
            if kind == "Slider" then H.ScrollBar(f); return true end
            -- Settings inputs: the walk's padded EditBox moves the input's hit rectangle away from
            -- where Auctionator's settings canvas put it, so they get the plain one.
            if kind == "EditBox" and IsConfig(f) then S.EditBox(f); return true end
            if headers[f] then return true end
            if f.HeaderContainer then StyleList(f, f.HeaderContainer) end
            if f.cells then Row(f); return true end
            if f.isAuctionatorRadio and H.Allowed(f.RadioButton) then Radio(f.RadioButton) end
            local dropdown = H.Allowed(f.DropDown) and f.DropDown:GetObjectType()
            if dropdown == "Button" or dropdown == "DropdownButton" then Dropdown(f.DropDown) end
            if H.Allowed(f.ResetButton) and f.ResetButton:GetObjectType() == "Button" then Reset(f.ResetButton) end
            if kind == "CheckButton" and f.GetParent then
                local parent = f:GetParent()
                if parent and parent.isAuctionatorRadio then Radio(f); return true end
            end
            if kind == "Button" then
                if modern and IsRefresh(f) then H.Glyph(f); return true end
                local icon = H.Icon(f)
                if icon and (f.IconBorder or f.EmptySlot or f.IconSelectedHighlight) then Item(f, icon); return true end
            end
            if modern then
                if f.GoldBox and f.SilverBox then Money(f) end
                Center(f.Quantity)
                ListButtons(f)
                SearchGap(f)
            end
            if f.ListsTab and f.RecentsTab then
                for _, tab in ipairs({f.ListsTab, f.RecentsTab}) do
                    InnerTab(tab, f.selectedTab and tab.GetID and f.selectedTab == tab:GetID())
                end
                H.Hook(f, "SetView", refresh)
            end
            if f.CurrentPricesTab and f.PriceHistoryTab then
                for _, key in ipairs(PRICE_TABS) do
                    local tab = f[key]
                    if H.Allowed(tab) then InnerTab(tab, f.selectedTab and tab.GetID and f.selectedTab == tab:GetID(), true) end
                end
                local panel = f.GetParent and f:GetParent()
                local listing = panel and panel.CurrentPricesListing
                if modern and listing then AlignTabs(f, f.CurrentPricesTab, listing.ScrollArea) end
            end
            for _, key in ipairs(LEGACY_TABS) do
                local button = f[key]
                if H.Allowed(button) then
                    local view = key == "HistoryButton" and f.HistoryPrices or key == "CurrentPricesButton" and f.CurrentPrices or f.YourHistory
                    H.Tab(button, view and view.IsShown and view:IsShown() or false)
                    if view then H.Script(view, "OnShow", refresh); H.Script(view, "OnHide", refresh) end
                end
            end
            for _, key in ipairs(ICON_BUTTONS) do
                local button = f[key]
                if H.Allowed(button) and button:GetObjectType() == "Button" then
                    if modern and key == "RefreshButton" then H.Glyph(button)
                    else
                        local icon = H.Texture(button.GetNormalTexture and button:GetNormalTexture())
                        if icon then
                            button.euiRefreshIcon = icon
                            H.Action(button, {"euiRefreshIcon"}); icon:SetAlpha(1); S.SquareIcon(icon)
                            local r, g, b = S.GetAccentColor(); if icon.SetVertexColor then icon:SetVertexColor(r, g, b) end
                        end
                    end
                end
            end
            SearchLayout(f)
            if modern then
                -- Let the native window backdrop show through every Auctionator pane.
                for _, key in ipairs(CLEAR_INSETS) do H.Strip(f[key]) end
                H.Strip(f.ScrollArea)
            else
                for _, key in ipairs(LEGACY_PANELS) do Panel(f[key]) end
            end
            for _, key in ipairs(modern and MODERN_FONTS or LEGACY_FONTS) do
                H.Font(f[key], 0.9, 0.9, 0.92)
            end
            if H.Allowed(f.NineSlice) then S.FadeNineSlice(f.NineSlice) end
            if f.Bg then H.Fade(f.Bg) end
            if H.Allowed(f.Border) then
                S.FadeNineSlice(f.Border)
                for _, region in ipairs({f.Border:GetRegions()}) do
                    if region.GetTexture then H.Fade(region) end
                end
            end
            if modern and H.Allowed(f.Inset) then H.Strip(f.Inset)
            elseif H.Allowed(f.Inset) and not panels[f.Inset] then
                panels[f.Inset] = true
                S.Panel(f.Inset)
                if f.Inset.SetBackdrop then f.Inset:SetBackdrop(nil) end
            end
            if H.Allowed(f.CloseButton) then S.CloseButton(f.CloseButton) end
            H.ScrollBar(f.ScrollBar)
        end

        -- 10. Passes and install
        local TAB_METHODS = {"Selected", "DeselectTab"}
        local DIALOGS = {"AuctionatorShoppingTabItemFrame", "AuctionatorExportListFrame", "AuctionatorImportListFrame", "AuctionatorItemHistoryFrame"}
        local CRAFTING = {"AuctionatorCraftingInfo", "AuctionatorCraftingInfoObjectiveTrackerFrame", "AuctionatorCraftingInfoProfessionsFrame",
            "AuctionatorCraftingInfoProfessionsOrderFrame", "AuctionatorEnchantInfoFrame", "AuctionatorTradeSkillSearch"}
        local SETTING_CONTAINERS = {"SettingsPanel", "InterfaceOptionsFramePanelContainer"}
        local function DiscoverConfigFrames()
            if discoveryDirty then
                discoveryDirty = false
                if A.Config and type(A.Config.OptionsCategoryFrames) == "table" then
                    for _, frame in ipairs(A.Config.OptionsCategoryFrames) do C.AddRoot(frame) end
                end
                for _, hostName in ipairs(SETTING_CONTAINERS) do
                    local host = _G[hostName]
                    if H.Allowed(host) then
                        for _, child in ipairs(H.Children(host)) do
                            local name = child.GetName and child:GetName()
                            if type(name) == "string" and name:match("^AuctionatorConfig.*Frame$") then
                                C.AddRoot(child)
                            end
                        end
                    end
                end
            end
        end
        local function Roots()
            if Stock() then return nil end
            local ahRoots = {}
            local modern = Modern()
            for _, details in ipairs(A.Tabs.State.knownTabs or {}) do
                local f = _G[details.tabFrameName]
                if f then ahRoots[#ahRoots + 1] = {frame = f, mode = ContentMode()} end
                local tab = not modern and _G["AuctionatorTabs_" .. details.name]
                if tab and tab.wrapperFrame then ahRoots[#ahRoots + 1] = {frame = tab.wrapperFrame, mode = ContentMode()} end
            end
            for _, name in ipairs(REFRESH_HOSTS) do
                if _G[name] then ahRoots[#ahRoots + 1] = {frame = _G[name], mode = "controls"} end
            end
            local selling = _G.AuctionatorSellingFrame
            if selling and selling.SaleItemFrame then
                ahRoots[#ahRoots + 1] = {frame = selling.SaleItemFrame, mode = "controls"}
            end
            return ahRoots
        end
        local function Before()
            local stock = Stock()
            if stock then
                if suppressedZone then RestoreZone() end
            else
                local modern = Modern()
                for _, details in ipairs(A.Tabs.State.knownTabs or {}) do
                    local f = _G[details.tabFrameName]
                    local tab = not modern and _G["AuctionatorTabs_" .. details.name]
                    if H.Allowed(tab) then
                        local visible = f and f.IsShown and f:IsShown()
                            and (not tab.wrapperFrame or not tab.wrapperFrame.IsShown or tab.wrapperFrame:IsShown()) or false
                        H.Tab(tab, visible)
                        for _, method in ipairs(TAB_METHODS) do H.Hook(tab, method, refresh) end
                        H.Script(tab, "OnClick", refresh)
                        if f then H.Script(f, "OnHide", refresh); H.Script(f, "OnShow", refresh) end
                    end
                end
                ModernTabs()
                local selling = _G.AuctionatorSellingFrame
                for _, name in ipairs(REFRESH_HOSTS) do RefreshHost(_G[name]) end
                RefreshHost(selling and selling.SaleItemFrame)
            end
            DiscoverConfigFrames()
            for _, name in ipairs(DIALOGS) do C.AddRoot(_G[name], "dialog") end
            for _, name in ipairs(CRAFTING) do C.AddRoot(_G[name]) end
            local index = 1
            while _G["AuctionatorDialog" .. index] do
                C.AddRoot(_G["AuctionatorDialog" .. index], "window")
                index = index + 1
            end
        end
        local function After()
            if Stock() then return end
            local selling = _G.AuctionatorSellingFrame
            local sale = selling and selling.SaleItemFrame
            if Modern() and H.Allowed(sale) and H.Once(sale, "gold") then Gold(sale, 0) end
            for _, box in ipairs(coppers) do Clear(box, H.Allowed(sale) and sale or box:GetParent()) end
        end
        local function Setup()
            for _, entry in ipairs({
                {"AuctionatorTabContainerMixin", "OnLoad", "controls"},
                {"AuctionatorConfigFrameMixin", "OnLoad", "controls"},
                {"AuctionatorShoppingTabFrameMixin", "OnLoad", "content"},
                {"AuctionatorListExportFrameMixin", "OnLoad", "dialog"},
                {"AuctionatorListImportFrameMixin", "OnLoad", "dialog"},
                {"AuctionatorExportTextFrameMixin", "OnLoad", "dialog"},
            }) do
                H.Hook(_G[entry[1]], entry[2], function(f) Remember(f, entry[3]) end)
            end
            if A.Dialogs then
                for _, method in ipairs({"ShowEditBox", "ShowConfirm", "ShowConfirmAlt", "ShowMoney"}) do
                    H.Hook(A.Dialogs, method, refresh)
                end
            end
            for _, method in ipairs({"Initialize", "InitializeProfessionsFrame", "InitializeCustomerOrdersFrame", "InitializeObjectiveTrackerFrame"}) do
                H.Hook(A.CraftingInfo, method, refresh)
            end
            H.Hook(A.EnchantInfo, "Initialize", refresh)
            H.Hook(LibStub and LibStub("LibAHTab-1-0", true), "CreateTab", refresh)
            H.Hook(A.Config, "InternalInitializeFrames", function() discoveryDirty = true; refresh() end)
            -- Frames whose OnLoad ran before this skin was enabled.
            local shopping = _G.AuctionatorShoppingFrame
            if shopping then
                for _, key in ipairs({"exportCSVDialog", "exportDialog", "importDialog", "itemDialog", "itemHistoryDialog"}) do
                    C.AddRoot(shopping[key], "dialog")
                end
                C.AddRoot(shopping.exportDialog and shopping.exportDialog.copyTextDialog, "dialog")
            end
        end

        return {
            visit = Visit,
            before = Before,
            roots = Roots,
            after = After,
            setup = Setup,
            event = function(_, event, name)
                if event ~= "ADDON_LOADED" then return end
                if type(name) == "string" and name:find("^Auctionator") then
                    discoveryDirty = true
                    return
                end
                return RELEVANT_LOADS[name] == true
            end,
        }
    end,
})
end
local register = ns.DefineSkin or ns.RegisterSkinDefinition
if register then register("Auctionator", DefineSkin) else DefineSkin() end
