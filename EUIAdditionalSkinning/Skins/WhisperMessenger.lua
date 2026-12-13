local ADDON, ns = ...
-- Whisper Messenger: a chat button that opens and closes its window and shows unread whispers.
-- What it does, the EllesmereUI reads and the reasoning: docs/skins/WhisperMessenger.md.

-- EllesmereUI Chat's sidebar buttons (its per-chat-frame data), in its default chain order.
local CHAIN = {
    {key = "showFriends", button = "friendsBtn", tail = "friendsCount"},
    {key = "showGuild", button = "guildBtn", tail = "guildCount"},
    {key = "showDurability", button = "durabilityBtn", tail = "durabilityPct"},
    {key = "showCopy", button = "copyBtn"},
    {key = "showPortals", button = "portalBtn"},
    {key = "showVoice", button = "voiceBtn"},
    {key = "showChatMenu", button = "chatMenuBtn"},
    {key = "showSettings", button = "settingsBtn"},
}
-- Whisper Messenger's own chat glyph (its icon set ships with it).
local ICON = "Interface\\AddOns\\WhisperMessenger\\Media\\chat_glyph_front.png"
-- Its art sits off-centre in the 256px file (x 92-226, y 99-225, lower right) and fills about half
-- of it. A square crop centred on the art, 176px wide, centres the glyph and sizes it like
-- EllesmereUI's sidebar icons (about 17 of 22px).
local ICON_CROP = {71.5 / 256, 247.5 / 256, 74.5 / 256, 250.5 / 256}
-- EllesmereUI's sidebar icon look (EUI_Chat_Skin.lua): 22px at scale 1, 10px apart, faded until hovered.
local SIDEBAR_SIZE, SIDEBAR_GAP = 22, 10
local ICON_ALPHA, ICON_HOVER_ALPHA = 0.4, 0.9
-- Without the sidebar: a small dark square in ChatFrame1's top right corner.
local CORNER_SIZE, CORNER_INSET, CORNER_FILL_ALPHA = 18, 3, 0.75
local BADGE_W, BADGE_H, BADGE_FONT = 14, 11, 9
local MAX_SHOWN = 99
local BADGE_LIMIT = 32 -- Whisper Messenger's unread badge is a child frame at most this wide
local refreshButton

ns.RegisterSkinSettings("WhisperMessenger", {
    {section = "CHAT BUTTON", settings = {
        {key = "hideOriginal", type = "toggle", label = "Hide Original Button", default = true,
            tooltip = "Hide Whisper Messenger's own floating chat button.",
            apply = function() if refreshButton then refreshButton() end end},
        {key = "buttonPosition", type = "dropdown", label = "Sidebar Position", default = "last",
            values = {first = "First", last = "Last"}, order = {"first", "last"},
            tooltip = "Place the Whisper Messenger button first or last in the chat sidebar.",
            apply = function() if refreshButton then refreshButton() end end},
    }},
})

-- Whisper Messenger's whisper pop-up (its preview card) is a child of its own toggle icon, anchored
-- to it each time it is placed. While that icon is hidden for our button, the card is moved onto
-- our button: re-parented, and every anchor Whisper Messenger gives it relative to its icon is
-- placed on ours instead (post-hooked SetPoint), so its own pop-up position setting still applies.
-- Its "Detached" position anchors elsewhere and is left alone. place(point, relPoint, x, y)
-- adjusts the anchor for our button. Returns Sync(button, take).
local function PreviewMover(C, place)
    local H = C.H
    local card, holder, adjusting
    local anchor = {} -- Whisper Messenger's last anchor relative to its icon: point, relPoint, x, y
    local hooked = setmetatable({}, {__mode = "k"})

    -- The card among the icon's children: the one with two or more text lines and a button
    -- (dismiss). The unread badge has one text line and no button.
    local function Find(own)
        for _, child in ipairs({own:GetChildren()}) do
            local texts = 0
            for _, region in ipairs({child:GetRegions()}) do
                if region.GetObjectType and region:GetObjectType() == "FontString" then texts = texts + 1 end
            end
            if texts >= 2 then
                for _, sub in ipairs({child:GetChildren()}) do
                    if sub.GetObjectType and sub:GetObjectType() == "Button" then return child end
                end
            end
        end
    end

    -- Keeps the card's anchor while it points at Whisper Messenger's icon.
    local function Remember(own)
        local point, relative, relPoint, x, y = card:GetPoint(1)
        if not point or relative ~= own then return end
        anchor[1], anchor[2], anchor[3], anchor[4] = point, relPoint or point, x or 0, y or 0
    end

    -- Anchors the card on a frame: Whisper Messenger's own anchor on its icon, adjusted on ours.
    local function Put(to, own)
        local point, relPoint, x, y = anchor[1], anchor[2], anchor[3], anchor[4]
        if not point then return end
        if to ~= own then point, relPoint, x, y = place(point, relPoint, x, y) end
        adjusting = true
        card:ClearAllPoints()
        card:SetPoint(point, to, relPoint, x, y)
        adjusting = false
    end

    local Sync
    Sync = function(button, take)
        local own = _G.WhisperMessengerToggleIcon
        if not (own and own.GetChildren) then return end
        if not card then
            if not take then return end
            card = Find(own)
            if not card then return end
        end
        if InCombatLockdown() and card.IsProtected and card:IsProtected() then
            C.Defer("preview", function() Sync(button, take) end)
            return
        end
        if take then
            holder = button
            if card:GetParent() ~= button then card:SetParent(button) end
            if not hooked[card] then
                hooked[card] = true
                H.Hook(card, "SetPoint", function(_, _, relative)
                    local icon = _G.WhisperMessengerToggleIcon
                    if adjusting or not holder or relative ~= icon then return end
                    Remember(icon)
                    Put(holder, icon)
                end)
            end
            Remember(own)
            Put(button, own)
        elseif holder then
            holder = nil
            if card:GetParent() ~= own then card:SetParent(own) end
            Put(own, own)
        end
    end
    return Sync
end

-- Installs the button's hooks and listeners once and returns the full pass (Place).
local function Install(C)
    local S, H, module = C.S, C.H, C.module
    local button, icon, fill, badge, badgeText, mode
    local unread, eventCount, badgeCount, hovering = 0, 0, 0, false
    local hidOwn, adjusting = false, false
    local shiftedFirst, firstPoint, sidebarTop
    local hiddenHooked = setmetatable({}, {__mode = "k"})
    local pointHooked = setmetatable({}, {__mode = "k"})
    local SyncPreview

    local function Live() return ns.IsEnabled(module) end

    -- EllesmereUI Chat internals, through the gateway: ChatFrame1's sidebar data and the profile.
    local function ChatData() return ns.EUI.ChatFrameData(_G.ChatFrame1) end
    local ChatSettings = ns.EUI.ChatSettings

    local function SidebarColor()
        local cfg = ChatSettings()
        if cfg and cfg.iconUseAccent then return S.GetAccentColor() end
        if cfg and type(cfg.iconR) == "number" then return cfg.iconR, cfg.iconG or 1, cfg.iconB or 1 end
        return 1, 1, 1
    end

    local function Paint()
        if not button then return end
        local r, g, b = S.GetAccentColor()
        if mode == "sidebar" then
            local ir, ig, ib = SidebarColor()
            icon:SetVertexColor(ir, ig, ib, (hovering or unread > 0) and ICON_HOVER_ALPHA or ICON_ALPHA)
        elseif hovering then
            icon:SetVertexColor(r, g, b, 1)
        else
            icon:SetVertexColor(1, 1, 1, ICON_HOVER_ALPHA)
        end
        badge.bg:SetColorTexture(r, g, b, 1)
        badgeText:SetTextColor(ns.Palette.TextOn(r, g, b))
        badgeText:SetText(unread > MAX_SHOWN and (MAX_SHOWN .. "+") or tostring(unread))
        if unread > 0 then badge:Show() else badge:Hide() end
    end

    local function WindowShown()
        local window = _G.WhisperMessengerWindow
        return window and window.IsShown and window:IsShown() or false
    end

    local function Recount()
        unread = math.max(eventCount, badgeCount)
        Paint()
    end

    local function MarkRead()
        if eventCount == 0 then return end
        eventCount = 0
        Recount()
    end

    local function Tooltip(self)
        GameTooltip:SetOwner(self, mode == "sidebar" and "ANCHOR_RIGHT" or "ANCHOR_TOP")
        GameTooltip:SetText("Whisper Messenger")
        if unread > 0 then GameTooltip:AddLine("Unread whispers: " .. unread, 1, 1, 1) end
        GameTooltip:AddLine("Click to open or close.", ns.Palette.Grey("tooltipHint"))
        GameTooltip:AddLine("Shift-click to mark all as read.", ns.Palette.Grey("tooltipHint"))
        GameTooltip:Show()
    end

    -- Whisper Messenger's pop-up beside our sidebar button: its gap is measured from the sidebar's
    -- edge (wider than the button), and its top lines up with the button's top instead of
    -- centring on it. Above and below, and in the chat corner, its own anchor is kept.
    local function PlacePreview(point, relPoint, x, y)
        local side = (relPoint == "RIGHT" and 1) or (relPoint == "LEFT" and -1)
        if mode ~= "sidebar" or not side then return point, relPoint, x, y end
        local bar = button:GetParent()
        local edge = side == 1 and bar:GetRight() or bar:GetLeft()
        local mine = side == 1 and button:GetRight() or button:GetLeft()
        local clear = 0
        if ns.PlainNumber(edge) and ns.PlainNumber(mine) then clear = math.max(0, (edge - mine) * side) end
        return "TOP" .. point, "TOP" .. relPoint, x + side * clear, y
    end
    SyncPreview = PreviewMover(C, PlacePreview)

    local function Build()
        button = CreateFrame("Button", nil, UIParent)
        button:RegisterForClicks("LeftButtonUp")
        fill = button:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints(button)
        icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ICON)
        icon:SetTexCoord(ICON_CROP[1], ICON_CROP[2], ICON_CROP[3], ICON_CROP[4])
        icon:SetDesaturated(true)
        badge = CreateFrame("Frame", nil, button)
        badge:SetSize(BADGE_W, BADGE_H)
        badge:SetPoint("TOPRIGHT", button, "TOPRIGHT", 5, 4)
        badge:SetFrameLevel(button:GetFrameLevel() + 3)
        badge.bg = badge:CreateTexture(nil, "BACKGROUND")
        badge.bg:SetAllPoints(badge)
        badgeText = badge:CreateFontString(nil, "OVERLAY")
        badgeText:SetFont(STANDARD_TEXT_FONT, BADGE_FONT, "")
        badgeText:SetPoint("CENTER", badge, "CENTER", 0, 0)
        badge:Hide()
        -- Our own button: its handlers are hooked onto empty scripts (nothing of Whisper Messenger is replaced).
        button:HookScript("OnClick", function(_, mouseButton)
            if IsShiftKeyDown() then
                -- Whisper Messenger marks every whisper read on a Shift+Left-click of its own icon
                -- (it has no public call for it): the click is passed to that icon's own handler.
                local own = _G.WhisperMessengerToggleIcon
                local handler = own and own.GetScript and own:GetScript("OnClick")
                if handler then
                    handler(own, mouseButton or "LeftButton")
                    eventCount = 0
                    Recount()
                end
                return
            end
            _G.WhisperMessenger_Toggle()
            if WindowShown() then MarkRead() end
        end)
        button:HookScript("OnEnter", function(self) hovering = true; Paint(); Tooltip(self) end)
        button:HookScript("OnLeave", function() hovering = false; Paint(); GameTooltip:Hide() end)
    end

    local Place
    local SyncOriginal

    -- EllesmereUI's buttons in its saved chain order (its own order list when it keeps one).
    local function Chain(data)
        local order = type(data._iconChainOrder) == "table" and data._iconChainOrder
        local byKey, list = {}, {}
        for _, entry in ipairs(CHAIN) do byKey[entry.key] = entry end
        local function Add(entry)
            local b = entry and data[entry.button]
            if type(b) == "table" and b.IsShown then list[#list + 1] = {button = b, tail = entry.tail and data[entry.tail]} end
        end
        if order then for _, key in ipairs(order) do Add(byKey[key]) end
        else for _, entry in ipairs(CHAIN) do Add(entry) end end
        return list
    end

    local function RestoreFirst()
        if not (shiftedFirst and firstPoint) then shiftedFirst, firstPoint = nil, nil; return end
        local target, slot = shiftedFirst, firstPoint
        shiftedFirst, firstPoint = nil, nil
        adjusting = true
        target:ClearAllPoints()
        target:SetPoint(slot[1], slot[2], slot[3], slot[4], slot[5])
        adjusting = false
    end

    local function WatchFirstPoint(frame, sidebar)
        if pointHooked[frame] then return end
        pointHooked[frame] = true
        H.Hook(frame, "SetPoint", function(self, p, rel, rp, x, y)
            if adjusting or not Live() then return end
            if rel == sidebar and p then
                local slot = {p, rel, rp or p, x or 0, y or 0}
                sidebarTop = slot
                if shiftedFirst == self then firstPoint = slot end
            end
            if rel ~= button and ns.SkinSetting("WhisperMessenger", "buttonPosition", "last") == "first" then
                C.refresh()
            end
        end)
    end

    -- First (shifting EllesmereUI's chain down one slot) or below its last shown sidebar icon.
    local function PlaceSidebar(data)
        local cfg = ChatSettings() or {}
        local scale = type(cfg.sidebarIconScale) == "number" and cfg.sidebarIconScale or 1
        local gap = type(cfg.sidebarIconSpacing) == "number" and cfg.sidebarIconSpacing or SIDEBAR_GAP
        local list = Chain(data)
        local first, last
        for _, entry in ipairs(list) do
            H.Script(entry.button, "OnShow", C.refresh); H.Script(entry.button, "OnHide", C.refresh)
            if entry.button:IsShown() then
                first = first or entry
                last = entry
            end
        end
        H.Script(data.sidebar, "OnShow", C.refresh)
        if button:GetParent() ~= data.sidebar then button:SetParent(data.sidebar) end
        button:SetSize(SIDEBAR_SIZE * scale, SIDEBAR_SIZE * scale)
        icon:ClearAllPoints(); icon:SetAllPoints(button)
        fill:SetColorTexture(0, 0, 0, 0)
        local pos = ns.SkinSetting("WhisperMessenger", "buttonPosition", "last")
        local canShift = pos == "first" and first and not cfg.freeMoveIcons
        if not canShift or shiftedFirst ~= first.button then RestoreFirst() end
        button:ClearAllPoints()
        if pos == "first" and first then
            if canShift then
                local p, rel, rp, x, y = first.button:GetPoint(1)
                if p and rel == data.sidebar then
                    sidebarTop = {p, rel, rp or p, x or 0, y or 0}
                end
                local slot = (rel ~= button and p) and {p, rel, rp or p, x or 0, y or 0}
                    or sidebarTop or {"TOP", data.sidebar, "TOP", 0, -gap}
                if shiftedFirst ~= first.button then
                    firstPoint = slot
                    shiftedFirst = first.button
                elseif rel == data.sidebar and p then
                    firstPoint = sidebarTop
                end
                WatchFirstPoint(first.button, data.sidebar)
                button:SetPoint(slot[1], slot[2], slot[3], slot[4], slot[5])
                adjusting = true
                first.button:ClearAllPoints()
                first.button:SetPoint("TOP", button, "BOTTOM", 0, -gap)
                adjusting = false
            else
                button:SetPoint("BOTTOM", first.button, "TOP", 0, gap)
            end
            button:Show()
        elseif last then
            local anchor = last.button
            if last.tail and last.tail.IsShown and last.tail:IsShown() and not last.button._sbTailInside then
                anchor = last.tail
            end
            button:SetPoint("TOP", anchor, "BOTTOM", 0, -gap)
            button:Show()
        elseif #list == 0 then
            button:SetPoint("TOP", data.sidebar, "TOP", 0, -gap)
            button:Show()
        else
            button:Hide() -- EllesmereUI hid or faded its icons
        end
    end

    local function PlaceCorner(cf)
        RestoreFirst()
        if button:GetParent() ~= cf then button:SetParent(cf) end
        button:SetSize(CORNER_SIZE, CORNER_SIZE)
        local pr, pg, pb = ns.Palette.Panel(S)
        fill:SetColorTexture(pr, pg, pb, CORNER_FILL_ALPHA)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
        button:ClearAllPoints()
        button:SetPoint("TOPRIGHT", cf, "TOPRIGHT", -CORNER_INSET, -CORNER_INSET)
        button:SetFrameStrata("HIGH")
        button:Show()
    end

    -- The badge of Whisper Messenger's own icon: a small child frame whose only text is a number.
    local function Count(text)
        if type(text) ~= "string" or ns.IsSecret(text) then return nil end
        if text == "" then return 0 end
        return tonumber(text:match("^(%d+)"))
    end
    local function WatchBadge()
        local owner = _G.WhisperMessengerToggleIcon
        if not (owner and owner.GetChildren) then return end
        for _, child in ipairs({owner:GetChildren()}) do
            local width = child.GetWidth and child:GetWidth()
            if ns.PlainNumber(width) and width > 0 and width <= BADGE_LIMIT then
                for _, region in ipairs({child:GetRegions()}) do
                    if region.GetObjectType and region:GetObjectType() == "FontString" and Count(region:GetText()) then
                        H.Hook(region, "SetText", function(_, text)
                            local n = Count(text)
                            if n then badgeCount = n; Recount() end
                        end)
                        badgeCount = Count(region:GetText()) or 0
                        return
                    end
                end
            end
        end
    end

    SyncOriginal = function()
        local own = _G.WhisperMessengerToggleIcon
        if not own then return end
        local hide = Live() and ns.SkinSetting("WhisperMessenger", "hideOriginal", true)
        if not hiddenHooked[own] then
            hiddenHooked[own] = true
            H.Script(own, "OnShow", function(frame)
                if not (Live() and ns.SkinSetting("WhisperMessenger", "hideOriginal", true)) then return end
                if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
                    if frame.SetAlpha then frame:SetAlpha(0) end
                    C.Defer("original", SyncOriginal)
                elseif frame.Hide then
                    hidOwn = true
                    frame:Hide()
                end
            end)
        end
        local locked = InCombatLockdown() and own.IsProtected and own:IsProtected()
        if hide then
            if locked then
                if (not own.IsShown or own:IsShown()) and own.SetAlpha then
                    hidOwn = true
                    own:SetAlpha(0)
                end
                C.Defer("original", SyncOriginal)
            elseif own.Hide then
                if not own.IsShown or own:IsShown() then hidOwn = true end
                own:Hide()
            end
        elseif hidOwn then
            if locked then
                C.Defer("original", SyncOriginal)
            else
                hidOwn = false
                if own.SetAlpha then own:SetAlpha(1) end
                if own.Show and (not own.IsShown or not own:IsShown()) then own:Show() end
            end
        end
    end

    Place = function()
        if not Live() then
            RestoreFirst(); SyncOriginal()
            if button then SyncPreview(button, false) end
            return
        end
        local data = ChatData()
        local cf = _G.ChatFrame1
        if not (data or cf) then return end
        if not button then Build() end
        mode = data and "sidebar" or "corner"
        if data then PlaceSidebar(data) else PlaceCorner(cf) end
        local window = _G.WhisperMessengerWindow
        if window then H.Script(window, "OnShow", MarkRead) end
        SyncOriginal()
        SyncPreview(button, ns.SkinSetting("WhisperMessenger", "hideOriginal", true))
        WatchBadge()
        Recount()
    end

    -- A whisper arrived while the window was closed (its text is never read: it can be secret).
    local function OnWhisper()
        if not Live() or WindowShown() then return end
        eventCount = eventCount + 1
        Recount()
    end
    ns.OnEvent("CHAT_MSG_WHISPER", OnWhisper)
    ns.OnEvent("CHAT_MSG_BN_WHISPER", OnWhisper)
    refreshButton = C.refresh
    return Place
end

-- Our own button is not protected, so passes run in combat; hiding the original button waits
-- for combat to end (C.Defer). EllesmereUI builds its chat sidebar after login, so the button
-- is placed again once the world is up.
local function DefineSkin()
    local place
    ns.SkinModule("WhisperMessenger", {
        label = "Whisper Messenger",
        available = function() return type(_G.WhisperMessenger_Toggle) == "function" end,
        runInCombat = true,
        events = {"PLAYER_ENTERING_WORLD"},
        install = function(C) place = Install(C) end,
        refresh = function() if place then place() end end,
    })
end
-- Runs once WhisperMessenger is enabled and loaded (Catalog.lua lists it).
ns.DefineSkin("WhisperMessenger", DefineSkin)
