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

local function DefineSkin()
ns.RegisterModule("WhisperMessenger", "Whisper Messenger", function()
    return type(_G.WhisperMessenger_Toggle) == "function"
end, function(S, module)
    local H = ns.CreateSkinHelper(S, module)
    local button, icon, fill, badge, badgeText, mode
    local unread, eventCount, badgeCount, hovering = 0, 0, 0, false
    local queued, hidOwn, adjusting = false, false, false
    local shiftedFirst, firstPoint, sidebarTop
    local hiddenHooked = setmetatable({}, {__mode = "k"})
    local pointHooked = setmetatable({}, {__mode = "k"})

    local function Live() return ns.IsEnabled(module) end

    -- EllesmereUI Chat internals, read only and guarded: ChatFrame1's sidebar data and the profile.
    local function ChatData()
        local eui = _G.EllesmereUI
        local get = eui and eui._chatCFD
        local cf = _G.ChatFrame1
        if type(get) ~= "function" or not cf then return nil end
        local ok, data = pcall(get, cf)
        return ok and type(data) == "table" and type(data.sidebar) == "table" and data or nil
    end
    local function ChatSettings()
        local db = _G._ECHAT_DB
        local profile = type(db) == "table" and type(db.profile) == "table" and db.profile
        return profile and type(profile.chat) == "table" and profile.chat or nil
    end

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
        GameTooltip:AddLine("Click to open or close.", 0.75, 0.75, 0.75)
        GameTooltip:Show()
    end

    local function Build()
        button = CreateFrame("Button", nil, UIParent)
        button:RegisterForClicks("LeftButtonUp")
        fill = button:CreateTexture(nil, "BACKGROUND")
        fill:SetAllPoints(button)
        icon = button:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ICON)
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
        badgeText:SetTextColor(0.05, 0.05, 0.05)
        badge:Hide()
        -- Our own button: its handlers are hooked onto empty scripts (nothing of Whisper Messenger is replaced).
        button:HookScript("OnClick", function()
            _G.WhisperMessenger_Toggle()
            if WindowShown() then MarkRead() end
        end)
        button:HookScript("OnEnter", function(self) hovering = true; Paint(); Tooltip(self) end)
        button:HookScript("OnLeave", function() hovering = false; Paint(); GameTooltip:Hide() end)
    end

    local Place
    local function QueuePlace()
        if queued or not Live() then return end
        queued = true
        C_Timer.After(0, function() queued = false; Place() end)
    end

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
                QueuePlace()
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
            H.Script(entry.button, "OnShow", QueuePlace); H.Script(entry.button, "OnHide", QueuePlace)
            if entry.button:IsShown() then
                first = first or entry
                last = entry
            end
        end
        H.Script(data.sidebar, "OnShow", QueuePlace)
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
        local pr, pg, pb = 0.05, 0.05, 0.05
        if S.GetPanelColor then pr, pg, pb = S.GetPanelColor() end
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
        if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return nil end
        if text == "" then return 0 end
        return tonumber(text:match("^(%d+)"))
    end
    local function WatchBadge()
        local owner = _G.WhisperMessengerToggleIcon
        if not (owner and owner.GetChildren) then return end
        for _, child in ipairs({owner:GetChildren()}) do
            local width = child.GetWidth and child:GetWidth()
            if type(width) == "number" and not (issecretvalue and issecretvalue(width)) and width > 0 and width <= BADGE_LIMIT then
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

    local function SyncOriginal()
        local own = _G.WhisperMessengerToggleIcon
        if not own then return end
        local hide = Live() and ns.SkinSetting("WhisperMessenger", "hideOriginal", true)
        if not hiddenHooked[own] then
            hiddenHooked[own] = true
            H.Script(own, "OnShow", function(frame)
                if not (Live() and ns.SkinSetting("WhisperMessenger", "hideOriginal", true)) then return end
                if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
                    if frame.SetAlpha then frame:SetAlpha(0) end
                    module.combatDeferred = true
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
                module.combatDeferred = true
            elseif own.Hide then
                if not own.IsShown or own:IsShown() then hidOwn = true end
                own:Hide()
            end
        elseif hidOwn then
            if locked then
                module.combatDeferred = true
            else
                hidOwn = false
                if own.SetAlpha then own:SetAlpha(1) end
                if own.Show and (not own.IsShown or not own:IsShown()) then own:Show() end
            end
        end
    end

    Place = function()
        if not Live() then RestoreFirst(); SyncOriginal(); return end
        local data = ChatData()
        local cf = _G.ChatFrame1
        if not (data or cf) then return end
        if not button then Build() end
        mode = data and "sidebar" or "corner"
        if data then PlaceSidebar(data) else PlaceCorner(cf) end
        local window = _G.WhisperMessengerWindow
        if window then H.Script(window, "OnShow", MarkRead) end
        SyncOriginal()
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
    -- EllesmereUI builds its chat sidebar after login: place again once the world is up.
    ns.OnEvent("PLAYER_ENTERING_WORLD", QueuePlace)
    if S.OnLooksChanged then S.OnLooksChanged(function() if button and Live() then Paint() end end) end
    refreshButton = Place
    module.refresh = Place
    Place()
end)
end
-- Runs once WhisperMessenger is enabled and loaded (Catalog.lua lists it).
ns.DefineSkin("WhisperMessenger", DefineSkin)
