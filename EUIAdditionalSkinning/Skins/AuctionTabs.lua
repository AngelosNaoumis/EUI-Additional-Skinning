local ADDON, ns = ...

local function DefineSkin()
    local function InRow(row, tab)
        for _, button in ipairs(row) do
            if button == tab then return true end
        end
        return false
    end

    local function Button(C, button)
        if C.H.Allowed(button) and button:GetObjectType() == "Button" then C.S.Button(button) end
    end

    local function Panel(C, frame)
        if frame.SetBackdrop then frame:SetBackdrop(nil) end
        C.S.Panel(frame)
    end

    local function Money(C, field)
        local coin
        for _, region in ipairs(C.H.Regions(field)) do
            if C.H.Allowed(region) and region:GetObjectType() == "Texture" then
                local _, relative, side = region:GetPoint(1)
                if relative == field and side == "RIGHT" then coin = region end
            end
        end
        C.S.EditBox(field)
        -- The currency icon is an external label owned by the edit box.
        if coin then coin:SetAlpha(1) end
    end

    local function Controls(C, view, rxp)
        local H = C.H
        if not H.Allowed(view) or not H.Once(view, "auctionControls") then return end
        if rxp then
            Button(C, view.searchButton)
            Button(C, view.buyButton)
            -- The anonymous Close button anchors Buyout on its left.
            if H.Allowed(view.buyButton) then
                local _, close = view.buyButton:GetPoint(1)
                if H.Allowed(close) and close:GetParent() == view then Button(C, close) end
            end
            if H.Allowed(view.ResultsInset) then Panel(C, view.ResultsInset) end
            return
        end
        if not (view.scan and view.material) then return end
        Panel(C, view)
        Button(C, view.scan)
        Button(C, view.cancelBuy)
        Button(C, view.material)
        for _, child in ipairs(H.Children(view)) do
            if H.Allowed(child) and child:GetObjectType() == "CheckButton" then C.S.Checkbox(child) end
        end
        local menu = view.materialMenu
        if H.Allowed(menu) then
            Panel(C, menu)
            for _, choice in ipairs(H.Children(menu)) do Button(C, choice) end
        end
        if view.rows then
            for _, row in ipairs(view.rows) do Button(C, row.purchase) end
        end
        if view.moneyFields then
            for _, field in ipairs(view.moneyFields) do
                if H.Allowed(field) then Money(C, field) end
            end
        end
    end

    local function Style(C, tab, previous)
        local H, refresh = C.H, C.refresh
        if not H.Allowed(tab) then return previous end
        local view = tab.frameRef
        local selected = H.Allowed(view) and view:IsShown() or false
        if not view and tab.IsEnabled then selected = not tab:IsEnabled() end
        H.Tab(tab, selected)
        H.Script(tab, "OnClick", refresh)
        H.Script(view, "OnShow", refresh)
        H.Script(view, "OnHide", refresh)
        if H.Once(tab, "trim") then
            if tab.SetHitRectInsets then tab:SetHitRectInsets(0, 0, 0, 0) end
            local height = tab:GetHeight()
            if height and height > 2 then tab:SetHeight(height - 2) end
        end
        if H.Allowed(previous) then
            local point, relative, side, x, y = tab:GetPoint(1)
            local gap = H.Pixel(tab)
            if point ~= "LEFT" or relative ~= previous or side ~= "RIGHT" or x ~= gap or y ~= 0 then
                tab:ClearAllPoints()
                tab:SetPoint("LEFT", previous, "RIGHT", gap, 0)
            end
        end
        return tab
    end

    -- Trim template padding only when the two extension tabs overflow the window.
    local function FitPair(H, host, first, last)
        if not (H.Allowed(first) and H.Allowed(last)) then return end
        local _, anchor = last:GetPoint(1)
        if anchor ~= first then return end
        local left, right = first:GetLeft(), host:GetRight()
        local a, b = first:GetFontString(), last:GetFontString()
        if not (left and right and a and b) then return end
        local available = right - left - H.Pixel(last)
        if available <= 0 or available >= first:GetWidth() + last:GetWidth() then return end
        local w1, w2 = a:GetUnboundedStringWidth(), b:GetUnboundedStringWidth()
        if w1 <= 0 or w2 <= 0 then return end
        local padding = math.max(8, (available - w1 - w2) / 2)
        local firstWidth = math.min(first:GetWidth(), w1 + padding)
        local lastWidth = math.min(last:GetWidth(), w2 + padding)
        if firstWidth < first:GetWidth() then first:SetWidth(firstWidth) end
        if lastWidth < last:GetWidth() then last:SetWidth(lastWidth) end
    end

    -- Classic keeps the library's anchors, order, hit areas and native artwork.
    local classic
    local function Spare(H, tab, row, rxp, disenchant)
        if tab ~= rxp and tab ~= disenchant and not (row and InRow(row, tab)) then return 0 end
        if not H.Allowed(tab) or not tab:IsShown() then return 0 end
        local label = tab:GetFontString()
        local width = label and label:GetUnboundedStringWidth()
        if not width or width <= 0 then return 0 end
        return math.max(0, tab:GetWidth() - math.ceil(width) - 16)
    end

    local function FitClassic(H, host, tabs, row, rxp, disenchant)
        if not _G.PanelTemplates_TabResize or not tabs or not (rxp or disenchant) or not H.Allowed(tabs[#tabs]) then return end
        local edge, right = host:GetRight(), tabs[#tabs]:GetRight()
        if not edge or not right or right <= edge then return end
        local spare = 0
        for _, tab in ipairs(tabs) do
            spare = spare + Spare(H, tab, row, rxp, disenchant)
        end
        if spare <= 0 then return end
        local fraction = math.min(1, (right - edge + 2) / spare)
        for _, tab in ipairs(tabs) do
            local trim = math.ceil(Spare(H, tab, row, rxp, disenchant) * fraction)
            if trim > 0 then
                _G.PanelTemplates_TabResize(tab, 0, tab:GetWidth() - trim)
            end
        end
    end

    ns.SkinModule("AuctionTabs", {
        available = function()
            local style = ns.EUI.Call("GetBlizzWindowStyle", "auctionhouse")
            if style ~= "off" and style ~= "blizzard" and style ~= "classic" then
                classic = false
                return true
            end
            local profile = ns.EUI.Call("GetActiveProfileData")
            local look = ns.EUI.Call("ProfileWindowSkinLook", profile, ns.EUI.Setting("fonts"))
            local slots = ns.EUI.Setting("windowSkinStyleSlots")
            classic = style == "classic" or (look or (type(slots) == "table" and slots.active)) == "classic"
            return classic
        end,
        events = {"AUCTION_HOUSE_SHOW"},
        event = function(C)
            -- Disenchantry waits a frame for Auctionator to finish building its row.
            C.H.Queue("auctionTabs", C.refresh)
            return false
        end,
        refresh = function(C)
            local host = _G.AuctionHouseFrame
            if not (C.H.Allowed(host) and host.Tabs) then return end
            C.H.Hook(host, "SetDisplayMode", C.refresh)
            local container = _G.AuctionatorAHTabsContainer
            local row = container and container.Tabs
            local previous = host.Tabs[#host.Tabs]
            -- Only move ahead of library order once Auctionator is anchored independently.
            local detached = false
            if not classic and row and C.H.Allowed(row[1]) then
                C.H.Hook(row[1], "SetPoint", C.refresh)
                local _, relative = row[1]:GetPoint(1)
                detached = relative == previous
                if detached then previous = row[#row] end
            end
            local rxp = ns.SkinFeature("AuctionTabs", "rxp") and _G["LibAHFrame-1.0-RXPGuides"]
            local disenchant = ns.SkinFeature("AuctionTabs", "disenchant") and _G["LibAHFrame-1.0-Disenchantry"]
            local lib = _G.LibStub and _G.LibStub("LibAHTab-1-0", true)
            local tabs = lib and lib.internalState and lib.internalState.Tabs
            if classic then
                FitClassic(C.H, host, tabs, row, rxp, disenchant)
                return
            end
            if tabs then
                -- Respect creation order, including unrelated tabs in the same chain.
                for _, tab in ipairs(tabs) do
                    if tab == rxp or tab == disenchant then
                        Style(C, tab, previous)
                        Controls(C, tab.frameRef, tab == rxp)
                    end
                    if not detached or not InRow(row, tab) then previous = tab end
                end
                if previous == disenchant then
                    FitPair(C.H, host, rxp, disenchant)
                elseif previous == rxp then
                    FitPair(C.H, host, disenchant, rxp)
                end
                return
            end
            -- Without LibAHTab, RestedXP creates an anonymous direct child.
            for _, child in ipairs(C.H.Children(host)) do
                if C.H.Allowed(child) then
                    if ns.SkinFeature("AuctionTabs", "rxp") then
                        if child.GetText and child:GetText() == "RXPGuides" then
                            previous = Style(C, child, previous)
                        elseif child.searchButton and child.buyButton and child.ResultsInset then
                            Controls(C, child, true)
                        end
                    end
                    if ns.SkinFeature("AuctionTabs", "disenchant") and child.scan and child.materialMenu then
                        Controls(C, child, false)
                    end
                end
            end
            if ns.SkinFeature("AuctionTabs", "disenchant") then
                Style(C, _G.DisenchantryAuctionTab, previous)
            end
        end,
    })
end
ns.DefineSkin("AuctionTabs", DefineSkin)
