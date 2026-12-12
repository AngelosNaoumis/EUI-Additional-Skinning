local ADDON, ns = ...
-- Notes: docs/skins/ForeverDungeonJournal.md.

-- The dungeon run tracker (Systems/RunLogUI.lua, ForeverDungeonJournalRunTracker). FDJ redraws it
-- every second through FDJ.UpdateRunTracker, so a pass compares before every write and creates
-- nothing after the first one.
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local STAT_LABELS = {"timeLabel", "xpLabel", "goldLabel"}
local STAT_VALUES = {"time", "xp", "gold"}
local BAND_TOP, BAND_HEIGHT, SEPARATOR_TOP, SEPARATOR_HEIGHT = -25, 41, -30, 31
local RING_IDLE = 0.24
local SELECTED_ROW_ALPHA = 0.95
local Grey = ns.Palette.Grey
-- Constant key and method lists, made once here instead of on every pass.
local ART_NPD = {"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture"}
local TRACKER_TITLES = {"title", "raresLabel"}
local TRACKER_ROWS = {"groupRow", "lootRow"}
local CHECK_METHODS = {"SetCheckedTexture", "SetDisabledCheckedTexture", "Enable", "Disable"}
local CHECK_ART = {"GetCheckedTexture", "GetDisabledCheckedTexture"}
local BUTTON_ART = {"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}
local FILTER_BUTTONS = {"show", "ok", "clear"}
local ART_NPH = {"GetNormalTexture", "GetPushedTexture", "GetHighlightTexture"}
local TEXT_METHODS = {"SetTextColor", "SetFontObject", "SetFont"}
local QUEST_BODY = {"questDetailText", "questTurninText", "questRewardSummary", "questStartsText",
    "questNotesText", "questDescText", "questAltSpawnText", "questObjectiveNoteText", "questStartRequiresText",
    "questTurninNoteText"}
local QUEST_MUTED = {"selectedQuestMeta", "noQuestMessage"}
local QUEST_HEADINGS = {"questObjectiveHeader", "questRequiredItemsHeader", "questStartsHeader",
    "questTurninHeader", "questNotesHeader", "questRewardHeader", "questAlsoReceiveHeader", "questListTitle",
    "questDescHeader"}
local MODE_TABS_QUEST = {"bossesTab", "questsTab", "mapTab", "dungeonRouteButton"}
local BUTTON_METHODS = {"SetNormalTexture", "SetPushedTexture", "SetDisabledTexture",
    "SetHighlightTexture", "Enable", "Disable"}
local QUEST_ACTIONS = {"questMapButton", "questChainButton", "questStartLinkButton", "questLeadsToButton",
    "questShareButton"}
local LOOT_META = {"slot", "meta"}
local QUEST_CANVASES = {"questLeftPanel", "questTextInset"}
local SUB_WINDOWS = {"lootFilterWindow", "favouritesWindow", "bugReportWindow"}
local CLOSE_KEYS = {"fdjCloseButton", "CloseButton", "closeButton"}
local MODE_TABS = {"mapTab", "bossesTab", "questsTab", "dungeonRouteButton"}
local PANEL_KEYS = {"contentPanel", "headerPanel", "homePanel", "leftPanel", "rightPanel",
    "questLeftPanel", "questRightPanel", "questTextInset", "routePanel"}
local PARCHMENT_KEYS = {"homeParchment", "contentParchment", "headerParchment", "leftParchment",
    "rightParchment", "questLeftParchment", "questRightParchment", "questParchment", "atmosphere"}
local SOFT_TEXT_KEYS = {"questDetailText", "questTurninText", "questRewardSummary", "selectedQuestMeta",
    "questStartsText", "questNotesText", "noQuestMessage", "selectedBossQuestion",
    "selectedBossDescription", "lootTitle"}
local HEADER_CONTROLS = {"searchEditBox", "languageSelectorButton", "bugReportButton"}
local SUB_WINDOWS_WATCH = {"bugReportWindow", "lootFilterWindow", "favouritesWindow"}
local EXTRA_WINDOWS = {"ForeverDungeonJournalSettings", "ForeverDungeonJournalNotice",
    "ForeverDungeonJournalOptionsPanel", "ForeverDungeonJournalLootFilter",
    "ForeverDungeonJournalLootFilterResults", "ForeverDungeonJournalFavourites",
    "ForeverDungeonJournalFavouriteContextMenu"}
-- Windows, dialogs and menus FDJ 3.0.7 builds on first use (its own popup list is
-- Systems/GamePad.lua POPUP_NAMES), all ForeverDungeonJournal<Name>. Discover() finds them.
local NEW_WINDOWS = {"ForeverDungeonJournalRunLog", "ForeverDungeonJournalRunLogMenu",
    "ForeverDungeonJournalOnyxiaMenu", "ForeverDungeonJournalSleepingBagMenu", "ForeverDungeonJournalLFGMenu",
    "ForeverDungeonJournalModeChooser", "ForeverDungeonJournalRPGConfirm", "ForeverDungeonJournalRPGDone",
    "ForeverDungeonJournalTierMenu", "ForeverDungeonJournalPvPMenu", "ForeverDungeonJournalViewMenu",
    "ForeverDungeonJournalOrderMenu", "ForeverDungeonJournalResetUIAsk", "ForeverDungeonJournalResetAsk",
    "ForeverDungeonJournalCrateContents", "ForeverDungeonJournalLivePosPopup",
    "ForeverDungeonJournalTrackerClosedNotice", "ForeverDungeonJournalQuestRowMenu",
    "ForeverDungeonJournalTrackerMenu"}
-- FDJ's exported functions that build or show one of them.
local OPENERS = {"ToggleRunLog", "ShowRPGDoneBox", "ShowLFGMenu", "ShowModeChooser", "ShowRPGConfirm",
    "AskResetTracker"}
local LATE_EXPORTS = {"OpenBossPage", "OpenQuestPage", "RefreshLootNow", "OpenSearchResult"}
local EXPORTS = {"ToggleJournal", "ShowUpdateNotice", "ToggleSettingsPanel", "ToggleLootFilterWindow",
    "ToggleFavouritesWindow", "ToggleBugReportWindow", "RefreshHomeCards", "GoBackPage",
    "RefreshLootFilterResults", "RebuildLootFilterPage", "RefreshFavouritesWindow",
    "ShowItemFavouriteMenu", "ShowLootFilterResults", "RelocalizeLootFilter"}

-- The run tracker shares the skin's session helpers (its hooks don't overlap the window's).
-- onFirstPaint(tracker) runs once, when the tracker is first decorated.
local function RunTracker(Ctx, journal, onFirstPaint)
    if type(journal.UpdateRunTracker) ~= "function" then return end
    local S, H, module = Ctx.S, Ctx.H, Ctx.module
    local styled, rings, kills, labels = {}, setmetatable({}, {__mode = "k"}), setmetatable({}, {__mode = "k"}), {}
    local deco, layout

    local function Upper(text)
        local value = text and text:GetText()
        if type(value) == "string" and ns.IsPlain(value) then
            local upper = value:upper()
            if upper ~= value then text:SetText(upper) end
        end
    end

    local function Ring(f, hover)
        local ring = rings[f]
        if not ring then return end
        local r, g, b = S.GetAccentColor()
        if hover then ring:SetVertexColor(r, g, b, 1)
        elseif f.kill then ring:SetVertexColor(r, g, b, 0.75)
        else ring:SetVertexColor(RING_IDLE, RING_IDLE, RING_IDLE, 1) end
    end

    -- A 2px ring behind each round portrait; a killed boss shows a check badge instead of the red X.
    local function Portrait(f)
        if rings[f] or not H.Allowed(f) then return end
        local size = f:GetWidth() or 38
        local ring = f:CreateTexture(nil, "BACKGROUND", nil, -1)
        ring:SetTexture(CIRCLE)
        ring:SetPoint("CENTER")
        ring:SetSize(size + 4, size + 4)
        rings[f] = ring
        if H.Texture(f.x) then
            f.x:SetTexture(CHECK)
            f.x:ClearAllPoints()
            f.x:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
            f.x:SetSize(16, 16)
        end
        if H.Texture(f.dim) then f.dim:SetVertexColor(0, 0, 0, 0.45) end
        H.Script(f, "OnEnter", function(self) Ring(self, true) end)
        H.Script(f, "OnLeave", function(self) Ring(self) end)
        Ring(f)
    end

    local function ApplyHudPanel(frame)
        local off = ns.ResolvedBorderMode and ns.ResolvedBorderMode("ForeverDungeonJournal", "hud") == "off"
        if off then
            S.Panel(frame, {noBorder = true})
            local host = styled[frame]
            if type(host) == "table" and host.Hide then host:Hide() end
            return type(host) == "table" and host or true
        elseif ns.HasConfiguredBorder and ns.HasConfiguredBorder("ForeverDungeonJournal", "hud") then
            S.Panel(frame, {noBorder = true})
            local host = styled[frame]
            if type(host) ~= "table" then
                host = ns.CreateLayerHost and ns.CreateLayerHost(frame, 6) or CreateFrame("Frame", nil, frame)
                if host.SetAllPoints then host:SetAllPoints(frame) end
                ns.OwnFrames[host] = true
            end
            if host.Show then host:Show() end
            ns.ApplyConfiguredBorder(host, "ForeverDungeonJournal", "hud")
            return host
        else
            S.Panel(frame)
            return true
        end
    end

    local function Decorate(t)
        deco = {}
        local host = ApplyHudPanel(t)
        if type(host) == "table" then deco.borderHost = host end
        if t.SetBackdropColor then
            t:SetBackdropColor(0, 0, 0, 0)
            t:SetBackdropBorderColor(0, 0, 0, 0)
        end
        deco.band = t:CreateTexture(nil, "BACKGROUND", nil, 6)
        deco.band:SetPoint("TOPLEFT", t, "TOPLEFT", 4, BAND_TOP)
        deco.band:SetPoint("TOPRIGHT", t, "TOPRIGHT", -4, BAND_TOP)
        deco.band:SetHeight(BAND_HEIGHT)
        deco.band:SetColorTexture(1, 1, 1, 0.03)
        deco.separators = {t:CreateTexture(nil, "ARTWORK"), t:CreateTexture(nil, "ARTWORK")}
        for _, separator in ipairs(deco.separators) do
            separator:SetColorTexture(1, 1, 1, 0.07)
            separator:SetSize(ns.PixelLine(separator), SEPARATOR_HEIGHT)
        end
        deco.fill = t:CreateTexture(nil, "ARTWORK", nil, 2)
        deco.fill:SetHeight(2)
        if H.Allowed(t.close) then S.CloseButton(t.close) end
        -- The reset button: its square template art faded under EUI's flat button, the glyph kept.
        if H.Allowed(t.reset) then
            for _, getter in ipairs(ART_NPD) do
                local art = t.reset[getter] and H.Texture(t.reset[getter](t.reset))
                if art then H.Fade(art) end
            end
            t.reset:SetSize(18, 18)
            S.Button(t.reset, {"Icon"})
            if H.Texture(t.reset.Icon) then t.reset.Icon:SetSize(11, 11) end
        end
        if H.Texture(t.line) then
            t.line:SetColorTexture(1, 1, 1, 0.08)
            t.line:SetHeight(2)
        end
        for _, key in ipairs(TRACKER_TITLES) do if t[key] then S.Font(t[key]) end end
        for _, key in ipairs(STAT_LABELS) do if t[key] then S.Font(t[key]) end end
        for _, key in ipairs(STAT_VALUES) do if t[key] then S.Font(t[key]) end end
        if t.title then t.title:SetTextColor(1, 1, 1) end
    end

    -- Separators between the shown stat columns; laid out again only when that set changes.
    local function Columns(t)
        local key = 0
        for index, name in ipairs(STAT_LABELS) do
            local label = t[name]
            local shown = label and label:IsShown()
            if ns.IsSecret(shown) then return end
            if shown then key = key + 2 ^ index end
        end
        if key == layout then return end
        layout = key
        local count = 0
        for _, name in ipairs(STAT_LABELS) do
            local label = t[name]
            if label and label:IsShown() then
                local _, _, _, x = label:GetPoint(1)
                if ns.PlainNumber(x) then
                    count = count + 1
                    labels[count] = x
                end
            end
        end
        for index, separator in ipairs(deco.separators) do
            local x = labels[index + 1]
            local shown = index + 1 <= count and x ~= nil
            separator:SetShown(shown)
            if shown then
                separator:ClearAllPoints()
                separator:SetPoint("TOPLEFT", t, "TOPLEFT", x - 7, SEPARATOR_TOP)
            end
        end
        deco.band:SetShown(count > 0)
    end

    -- The divider under the stats doubles as a progress bar of the bosses killed.
    local function Progress(t)
        local line = t.line
        if not H.Texture(line) then return end
        local total, killed = 0, 0
        for _, f in ipairs(t.portraits or {}) do
            local shown = f.IsShown and f:IsShown()
            if shown and f.boss and not f.isRare and not f.group and not f.fightGroup then
                total = total + 1
                if f.kill then killed = killed + 1 end
            end
        end
        local share = total > 0 and killed / total or 0
        local shown = share > 0 and line:IsShown()
        if deco.share ~= share then
            deco.share = share
            local width = (t:GetWidth() or 236) - 16
            deco.fill:ClearAllPoints()
            deco.fill:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
            deco.fill:SetWidth(math.max(1, width * share))
        end
        if deco.fill:IsShown() ~= shown then deco.fill:SetShown(shown) end
    end

    local function Accent()
        if not deco then return end
        local r, g, b = S.GetAccentColor()
        deco.fill:SetColorTexture(r, g, b, 1)
        local t = _G.ForeverDungeonJournalRunTracker
        if t and t.raresLabel then t.raresLabel:SetTextColor(r, g, b) end
        for f in pairs(rings) do Ring(f) end
    end

    local function Paint()
        if not ns.IsEnabled(module) then return end
        local t = _G.ForeverDungeonJournalRunTracker
        if not (H.Allowed(t) and ns.IsShown(t)) then return end
        if not deco then
            Decorate(t); Accent()
            if onFirstPaint then onFirstPaint(t) end
        end
        for _, name in ipairs(STAT_LABELS) do Upper(t[name]) end
        Upper(t.raresLabel)
        Columns(t)
        for _, f in ipairs(t.portraits or {}) do
            if not rings[f] then Portrait(f) end
            local ring, kill = rings[f], f.kill and true or false
            if ring then
                local visible = f:IsShown()
                if ring:IsShown() ~= visible then ring:SetShown(visible) end
                if kills[f] ~= kill then kills[f] = kill; Ring(f) end
            end
        end
        Progress(t)
        for _, key in ipairs(TRACKER_ROWS) do
            local row = t[key]
            if not styled[row] and H.Allowed(row) then
                styled[row] = ApplyHudPanel(row)
                if row.SetBackdropColor then
                    row:SetBackdropColor(0, 0, 0, 0)
                    row:SetBackdropBorderColor(0, 0, 0, 0)
                end
            end
        end
    end
    if ns.OnBorderStyleChanged then
        ns.OnBorderStyleChanged(function(targetId, _, kind)
            if not ns.IsEnabled(module) then return end
            if (targetId and targetId ~= "ForeverDungeonJournal") or (kind and kind ~= "hud") then return end
            local t = _G.ForeverDungeonJournalRunTracker
            if not H.Allowed(t) then return end
            if deco then ApplyHudPanel(t) end
            for _, key in ipairs(TRACKER_ROWS) do
                if styled[t[key]] and H.Allowed(t[key]) then ApplyHudPanel(t[key]) end
            end
        end)
    end
    H.Hook(journal, "UpdateRunTracker", Paint)
    H.Hook(journal, "TrackerLootToggle", Paint)
    if S.OnLooksChanged then S.OnLooksChanged(function() if ns.IsEnabled(module) then Accent() end end) end
    Paint()
end

-- The dungeon header's icon buttons (entrance, group finder, route) keep their art without
-- the square-icon edge: it drew a 1px black box around the round atlas icons.
local HEADER_ICONS = {"dungeonLocationButton", "lfgButton", "dungeonRouteButton"}
local function HeaderIcon(f)
    local root = _G.ForeverDungeonJournalFrame
    if not root then return false end
    for _, key in ipairs(HEADER_ICONS) do
        if root[key] == f then return true end
    end
    return false
end
local nativeEditBox -- EllesmereUI's own EditBox, kept from before the soft wrapper (style below)

-- Installs the hooks once; the session runs Apply as the full pass. Ctx.S is the soft facade.
local function Install(Ctx)
    local S, H, module = Ctx.S, Ctx.H, Ctx.module
    local journal = _G.ForeverDungeonJournal_NS
    local refresh
    local fullQueued, fullSerial = false, 0
    local fontGeneration, fontCache = 0, setmetatable({}, {__mode = "k"})
    local applyFont = S.Font
    S.Font = function(text, r, g, b)
        if not H.Allowed(text) or not text.GetFont then return applyFont(text, r, g, b) end
        local path, size, flags = text:GetFont()
        if ns.IsSecret(path) or ns.IsSecret(size) or ns.IsSecret(flags) then return applyFont(text, r, g, b) end
        local old = fontCache[text]
        if not old or old.generation ~= fontGeneration or old.path ~= path or old.size ~= size or old.flags ~= flags then
            applyFont(text, r, g, b)
            path, size, flags = text:GetFont()
            if ns.IsSecret(path) or ns.IsSecret(size) or ns.IsSecret(flags) then return end
            fontCache[text] = {path = path, size = size, flags = flags, generation = fontGeneration}
        elseif r then text:SetTextColor(r, g, b or r) end
    end
    local function Weak() return setmetatable({}, {__mode = "k"}) end
    local panels, watched, watchPass = Weak(), Weak(), Weak()
    local passSerial = 0
    -- Colours we set on FDJ's flat lines: written again only when they change.
    local fills = Weak()
    local function Fill(t, r, g, b, a)
        local c = fills[t]
        if c and c[1] == r and c[2] == g and c[3] == b and c[4] == a then return end
        if c then c[1], c[2], c[3], c[4] = r, g, b, a else fills[t] = {r, g, b, a} end
        t:SetColorTexture(r, g, b, a)
    end
    local borderLocks = Weak()
    local canvases, checks, arrows, grips = Weak(), Weak(), Weak(), Weak()
    -- FDJ frames we moved once (favourites inset and title, search box): never moved again.
    local placed = Weak()
    local visuals = setmetatable({}, {__mode = "k"})
    local scan = H.Scan
    -- Our own visual layers are never walked. One shared view when no extra exclusions are
    -- given (most scans), and one cached live view per exclusion table, instead of a new
    -- table and a copy on every scan (H.Scan only reads its exclude table).
    local onlyVisuals = setmetatable({}, {__index = visuals})
    local views = setmetatable({}, {__mode = "k"})
    H.Scan = function(root, callback, visit, excluded)
        local exclude = onlyVisuals
        if excluded then
            exclude = views[excluded]
            if not exclude then
                exclude = setmetatable({}, {__index = function(_, f) return excluded[f] or visuals[f] end})
                views[excluded] = exclude
            end
        end
        return scan(root, callback, visit, exclude)
    end
    local function Busy()
        return InCombatLockdown and InCombatLockdown()
    end
    local panelR, panelG, panelB = ns.Palette.Panel(nil)
    local panelA = 0.96
    local borderR, borderG, borderB = 0.04, 0.04, 0.04
    local function Shade(name) return ns.Palette.ShadeOf(name, panelR, panelG, panelB) end
    local function Gradient(t, first, last)
        local r, g, b = Shade("track")
        t:SetColorTexture(1, 1, 1, 1)
        if t.SetGradient and CreateColor then
            t:SetGradient("HORIZONTAL", CreateColor(r, g, b, first), CreateColor(r, g, b, last))
        elseif t.SetGradientAlpha then t:SetGradientAlpha("HORIZONTAL", r, g, b, first, r, g, b, last)
        else t:SetColorTexture(r, g, b, 0.3) end
    end

    local function PaintCanvas(canvas)
        local base, left, right = canvas[1], canvas[2], canvas[3]
        base:SetColorTexture(panelR, panelG, panelB, panelA)
        Gradient(left, 0, 0.48)
        Gradient(right, 0.48, 0)
    end

    local function Canvas(f)
        if not H.Allowed(f) or not f.CreateTexture or canvases[f] then return end
        local layer = CreateFrame("Frame", nil, f); visuals[layer] = true
        layer:SetAllPoints(f); layer:EnableMouse(false)
        if layer.SetFrameLevel and f.GetFrameLevel then layer:SetFrameLevel(f:GetFrameLevel()) end
        local base = layer:CreateTexture(nil, "BACKGROUND", nil, 1); base:SetAllPoints(layer)
        local left = layer:CreateTexture(nil, "BACKGROUND", nil, 2)
        left:SetPoint("TOPLEFT", f, "TOPLEFT"); left:SetPoint("BOTTOMRIGHT", f, "BOTTOM")
        local right = layer:CreateTexture(nil, "BACKGROUND", nil, 2)
        right:SetPoint("TOPLEFT", f, "TOP"); right:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
        canvases[f] = {base, left, right}
        PaintCanvas(canvases[f])
    end
    local function Arrow(button, direction)
        if not H.Allowed(button) or not button.CreateTexture then return end
        local icon = arrows[button]
        if not icon then
            icon = button:CreateTexture(nil, "OVERLAY")
            icon:SetTexture(ns.EUI.Icon("eui-arrow-down3"))
            icon:SetSize(10, 7); icon:SetPoint("CENTER")
            if icon.SetRotation then icon:SetRotation(direction == "up" and math.pi or 0) end
            arrows[button] = icon
        end
        button.euiArrow = icon
        H.Action(button, {"euiArrow"})
        for _, text in ipairs(H.Regions(button)) do
            if text.GetObjectType and text:GetObjectType() == "FontString" then H.Fade(text) end
        end
        icon:SetAlpha(1); icon:SetVertexColor(Grey("icon"))
    end
    local function Check(f)
        if not H.Allowed(f) then return end
        if not checks[f] then
            checks[f] = true
            S.Checkbox(f, {borderInset = 4, hover = 0.08})
            local function Paint() if Busy() then Ctx.Defer("full", refresh) else Check(f) end end
            for _, name in ipairs(CHECK_METHODS) do H.Hook(f, name, Paint) end
            H.Script(f, "OnEnable", Paint); H.Script(f, "OnDisable", Paint)
        end
        for _, getter in ipairs(CHECK_ART) do
            local mark = f[getter] and H.Texture(f[getter](f))
            if mark then
                mark:SetVertexColor(1, 1, 1, 1)
                if f.IsEnabled and not f:IsEnabled() then local fr, fg, fb = Grey("faded"); mark:SetColorTexture(fr, fg, fb, 0.8)
                else mark:SetColorTexture(S.GetAccentColor()) end
                mark:ClearAllPoints(); mark:SetPoint("TOPLEFT", f, "TOPLEFT", 7, -7)
                mark:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -7, 7)
            end
        end
        H.Font(f.fdjLabel)
    end
    local function Language(button)
        if not H.Allowed(button) then return end
        if not button.euiCaret and button.CreateTexture then
            local caret = button:CreateTexture(nil, "OVERLAY")
            caret:SetTexture(ns.EUI.Icon("eui-arrow-down3"))
            caret:SetSize(10, 7); caret:SetPoint("RIGHT", button, "RIGHT", -8, 0)
            button.euiCaret = caret
        end
        H.Action(button, {"euiCaret"})
        if button.euiCaret then button.euiCaret:SetAlpha(1); button.euiCaret:SetVertexColor(Grey("icon")) end
    end
    local favouriteIcons = {}
    local function FilterOwner(f)
        local root = _G.ForeverDungeonJournalFrame
        local filter = root and root.lootFilterWindow or _G.ForeverDungeonJournalLootFilter
        for _ = 1, 20 do
            if not H.Allowed(f) then return false end
            if f == filter then return true end
            f = f.GetParent and f:GetParent()
        end
        return false
    end
    local function FilterButton(f)
        local nativeArrow = H.Texture(f.arrow) or H.Texture(f.Arrow) or H.Texture(f.arrowTexture)
        if nativeArrow then
            H.Fade(nativeArrow)
            if not f.euiArrow and f.CreateTexture then
                local t = f:CreateTexture(nil, "OVERLAY")
                t:SetTexture(ns.EUI.Icon("eui-arrow-down3"))
                t:SetPoint("RIGHT", f, "RIGHT", -7, 0); t:SetSize(10, 7)
                f.euiArrow = t
            end
        end
        H.Action(f, {"icon", "Icon", "euiArrow"})
        for _, getter in ipairs(BUTTON_ART) do
            if f[getter] then H.Fade(f[getter](f)) end
        end
        if f.euiArrow then f.euiArrow:SetAlpha(1); f.euiArrow:SetVertexColor(Grey("icon")) end
        H.Font((f.GetFontString and f:GetFontString()) or f.text or f.Text, Grey("body"))
    end
    local function Popup(f)
        local root = _G.ForeverDungeonJournalFrame
        local filter = root and root.lootFilterWindow or _G.ForeverDungeonJournalLootFilter
        local favourites = root and root.favouritesWindow or _G.ForeverDungeonJournalFavourites
        local r, g, b = S.GetAccentColor()
        if f == filter then
            if ns.BindPopupOwner then ns.BindPopupOwner(S, module, f) end
            H.Font(f.title, r, g, b); H.Font(f.statsHeader, r, g, b)
            H.Font(f.statsHint, Grey("hint"))
            if H.Allowed(f.minBox) then nativeEditBox(f.minBox, {padInput = false}) end
            for _, key in ipairs(FILTER_BUTTONS) do
                local button = f[key]
                if H.Allowed(button) then FilterButton(button); if button.SetHeight then button:SetHeight(24) end end
            end
            local button = f.show
            local icon = button and H.Texture(button.icon)
            local label = button and button.GetFontString and button:GetFontString()
            if icon and label and label.ClearAllPoints then
                icon:SetSize(16, 16)
                label:ClearAllPoints(); label:SetPoint("CENTER", button, "CENTER", 9, 0)
                icon:ClearAllPoints(); icon:SetPoint("RIGHT", label, "LEFT", -2, 0)
            end
        elseif f == favourites then
            local inset = f.Inset
            if H.Allowed(inset) then
                if S.Inset then S.Inset(inset) end
                H.Fade(inset.Bg); H.Fade(inset.Background)
                if inset.SetBackdrop then inset:SetBackdrop(nil) end
                if not placed[inset] and inset.ClearAllPoints then
                    inset:ClearAllPoints(); inset:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -38)
                    inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 12); placed[inset] = true
                end
                if inset.NineSlice then S.FadeNineSlice(inset.NineSlice) end
            end
            H.Fade(f.Bg); H.Fade(f.Background); H.Fade(f.fdjStarBackground)
            if H.Allowed(f.PortraitContainer) then
                for _, t in ipairs(H.Regions(f.PortraitContainer)) do if H.Texture(t) then H.Fade(t) end end
            end
            Canvas(f)
            H.Font(f.fdjTitle, r, g, b); H.Font(f.fdjEmpty, Grey("dim"))
            if f.fdjTitle and f.fdjTitle.ClearAllPoints and not placed[f.fdjTitle] then
                f.fdjTitle:ClearAllPoints(); f.fdjTitle:SetPoint("TOP", f, "TOP", 0, -12); placed[f.fdjTitle] = true
            end
            for _, divider in pairs(f.fdjDividers or {}) do H.Font(divider.title, r, g, b) end
            local portrait = H.Texture(f.portrait) or f.PortraitContainer and H.Texture(f.PortraitContainer.portrait)
            -- The non-portrait template keeps its star beside a local holder.
            if not portrait and f.fdjStarBackground and f.fdjStarBackground.GetParent then
                local holder = f.fdjStarBackground:GetParent()
                if holder ~= f and H.Allowed(holder) then
                    for _, t in ipairs(H.Regions(holder)) do
                        local path = t.GetTexture and t:GetTexture()
                        if type(path) == "string" and path:find("FavouriteStar", 1, true) then portrait = t; break end
                    end
                end
            end
            if portrait then
                if not favouriteIcons[f] then
                    local layer = CreateFrame("Frame", nil, f); visuals[layer] = true
                    layer:SetSize(22, 22); layer:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -9); layer:EnableMouse(false)
                    local t = layer:CreateTexture(nil, "OVERLAY"); t:SetAllPoints(layer)
                    t:SetTexture(portrait:GetTexture()); t:SetTexCoord(0, 1, 0, 1)
                    favouriteIcons[f] = t
                end
                H.Fade(portrait)
            end
        end
    end
    local function Grip(f)
        if not H.Allowed(f) or not f.CreateTexture then return end
        for _, getter in ipairs(ART_NPH) do
            if f[getter] then H.Fade(f[getter](f)) end
        end
        if grips[f] then return end
        local lines = {}
        for i = 1, 2 do
            local t = f:CreateTexture(nil, "OVERLAY"); local mr, mg, mb = Grey("muted"); t:SetColorTexture(mr, mg, mb, 0.65)
            t:SetSize(7 - (i-1)*3, 1); t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3 + (i-1)*3)
            if t.SetRotation then t:SetRotation(math.pi / 4) end
            lines[i] = t
        end
        grips[f] = lines
    end
    local unpack = unpack or table.unpack

    local function Palette()
        fontGeneration = fontGeneration + 1
        local r, g, b = ns.Palette.Accent(S)
        local pa
        panelR, panelG, panelB, pa = ns.Palette.Panel(S)
        panelA = pa or 0.96
        borderR, borderG, borderB = Shade("line")
        for _, canvas in pairs(canvases) do PaintCanvas(canvas) end
        for _, theme in pairs(journal.THEMES or {}) do
            local ir, ig, ib = Shade("inset")
            local rr, rg, rb = Shade("raised")
            theme.frame = {ir, ig, ib, panelA}
            theme.content = {panelR, panelG, panelB, panelA}
            theme.header = {panelR, panelG, panelB, panelA}
            theme.left = {ir, ig, ib, panelA}
            theme.right = {panelR, panelG, panelB, panelA}
            theme.row = {rr, rg, rb, 0.92}
            theme.lootRow = {rr, rg, rb, 0.92}
            local sr, sg, sb = ns.Palette.ShadeOf("selected", r, g, b)
            theme.rowSelected = {sr, sg, sb, SELECTED_ROW_ALPHA}
            theme.border = {borderR, borderG, borderB, 1}
            theme.title = {r, g, b}
            theme.text = {Grey("body")}
            theme.muted = {Grey("muted")}
        end
    end

    local function Panel(f)
        if not H.Allowed(f) or panels[f] then return end
        panels[f] = true
        -- Preserve foreground portrait/artwork regions while replacing the background.
        local artwork = {}
        for _, region in ipairs({f:GetRegions()}) do
            if region.GetTexture and region.GetDrawLayer then
                local layer = region:GetDrawLayer()
                if layer == "ARTWORK" or layer == "OVERLAY" then artwork[region] = region:GetAlpha() end
            end
        end
        S.Panel(f)
        for region, alpha in pairs(artwork) do region:SetAlpha(alpha) end
        if f.SetBackdrop then f:SetBackdrop(nil) end
    end

    local readable = setmetatable({}, {__mode = "k"})
    local queueQuest, ModeTab
    local function Readable(text, role, owner)
        if not H.Allowed(text) or text:GetObjectType() ~= "FontString" then return end
        local d = readable[text]
        if not d then
            d = {}; readable[text] = d
            d.paint = function()
                if d.painting or not ns.IsEnabled(module) or not H.Allowed(text) then return end
                if Busy() then Ctx.Defer("full", refresh); return end
                d.painting = true
                local r, g, b = Grey("text")
                if d.role == "accent" then r, g, b = S.GetAccentColor()
                elseif d.role == "muted" then r, g, b = Grey("hint")
                elseif d.role == "heading" then r, g, b = Grey("heading")
                elseif d.role == "action" and d.owner and d.owner.IsEnabled and not d.owner:IsEnabled() then r, g, b = Grey("disabledText") end
                H.Font(text)
                local cr, cg, cb, ca = text:GetTextColor()
                if cr ~= r or cg ~= g or cb ~= b or ca ~= 1 then text:SetTextColor(r, g, b, 1) end
                d.painting = false
            end
            -- Local/private renderers bypass exported namespace hooks. Guard
            -- only known prose/headings, never item or quest-status colours.
            for _, method in ipairs(TEXT_METHODS) do H.Hook(text, method, d.paint) end
        end
        d.role, d.owner = role, owner
        d.paint()
    end
    local function QuestReadability(f)
        if not H.Allowed(f) or Busy() then return end
        for _, key in ipairs(QUEST_BODY) do Readable(f[key], "body") end
        for _, key in ipairs(QUEST_MUTED) do Readable(f[key], "muted") end
        for _, key in ipairs(QUEST_HEADINGS) do Readable(f[key], "heading") end
        Readable(f.selectedQuestName, "accent")
        Canvas(f.questLeftPanel); Canvas(f.questTextInset)
    end
    local function QuestDone()
        if Busy() then Ctx.Defer("full", refresh); return end
        local f = _G.ForeverDungeonJournalFrame
        QuestReadability(f)
        if H.Allowed(f) then
            for _, key in ipairs(MODE_TABS_QUEST) do ModeTab(f[key]) end
        end
        if queueQuest then queueQuest() end
    end
    local nativeChrome = {"Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled", "LeftSeparator", "RightSeparator"}
    local function StripButton(f)
        if f.SetBackdrop then f:SetBackdrop(nil) end
        for _, key in ipairs(nativeChrome) do H.Fade(f[key]) end
        if f.NineSlice and S.FadeNineSlice then S.FadeNineSlice(f.NineSlice) end
        for _, getter in ipairs(BUTTON_ART) do
            if f[getter] then H.Fade(f[getter](f)) end
        end
    end
    local function QuestAction(button)
        if not H.Allowed(button) then return end
        H.Action(button, {"icon", "Icon"}); StripButton(button)
        Readable((button.GetFontString and button:GetFontString()) or button.text or button.Text, "action", button)
        local function Paint()
            if Busy() then Ctx.Defer("full", refresh); return end
            StripButton(button)
            Readable((button.GetFontString and button:GetFontString()) or button.text or button.Text, "action", button)
        end
        for _, name in ipairs(BUTTON_METHODS) do H.Hook(button, name, Paint) end
        H.Script(button, "OnClick", QuestDone)
    end
    local function QuestShareAction(button)
        -- The journal paints shareability and hover into this backdrop.
        H.ThinBackdrop(button)
        local function PaintLabel()
            Readable((button.GetFontString and button:GetFontString()) or button.text or button.Text, "action", button)
        end
        PaintLabel()
        H.Hook(button, "Enable", PaintLabel); H.Hook(button, "Disable", PaintLabel)
        H.Script(button, "OnClick", QuestDone)
    end
    ModeTab = function(tab)
        if not H.Allowed(tab) then return end
        -- Keep the journal's foreground icon; the API only preserves .Icon.
        if H.Texture(tab.fdjIcon) then tab.Icon = tab.fdjIcon end
        H.Tab(tab, tab.IsEnabled and not tab:IsEnabled() or false)
        StripButton(tab)
        H.Hook(tab, "SetBackdrop", function(_, value) if value and not Busy() then tab:SetBackdrop(nil) end end)
        H.Script(tab, "OnClick", QuestDone)
        -- UIPanelButtonTemplate can restore its state textures after Enable().
        -- Suppress only native chrome, never the EUI tab's own regions.
        for _, getter in ipairs(BUTTON_ART) do
            if tab[getter] then H.Fade(tab[getter](tab)) end
        end
        local native = tab.text or (tab.GetFontString and tab:GetFontString())
        local replacement
        for _, text in ipairs(H.Regions(tab)) do
            if text ~= native and text.GetObjectType and text:GetObjectType() == "FontString" then replacement = true; break end
        end
        if replacement then H.Fade(native) else Readable(native, "heading") end
        for _, method in ipairs(BUTTON_METHODS) do
            H.Hook(tab, method, function() ModeTab(tab) end)
        end
    end

    local function Visit(f, kind)
        local root = _G.ForeverDungeonJournalFrame
        if root and (f == root.optionsCogButton or f == root.foreverFilterButton) then return true end
        if root and f == root.languageSelectorButton then Language(f); return true end
        if root and (f == root.bossesTab or f == root.questsTab or f == root.mapTab or f == root.dungeonRouteButton) then
            -- FDJ disables the active mode button. Mirror that visual state,
            -- including programmatic switches, without enabling/disabling it.
            ModeTab(f); return true
        end
        if root then
            if f == root.questShareButton and f.GetBackdrop and f:GetBackdrop() then
                QuestShareAction(f)
                return true
            end
            for _, key in ipairs(QUEST_ACTIONS) do
                if f == root[key] then QuestAction(f); return true end
            end
        end
        if kind == "Button" and f.questIndex and f.name and f.meta then
            H.Script(f, "OnClick", QuestDone)
            H.Script(f, "OnShow", function() if queueQuest then queueQuest() end end)
            H.Font(f.name); H.Font(f.meta)
            return true
        end
        -- UIPanelCloseButton textures can be numeric file IDs on this client.
        -- Identify the unnamed journal close control by its exact owned anchor.
        if kind == "Button" and f.GetParent and f.GetPoint then
            local parent = f:GetParent()
            if parent == _G.ForeverDungeonJournalFrame or parent == _G.ForeverDungeonJournalSettings
                or parent == _G.ForeverDungeonJournalLootFilter then
                local point, relative, relativePoint, x, y = f:GetPoint(1)
                if point == "TOPRIGHT" and relative == parent and relativePoint == "TOPRIGHT"
                    and ((x == -3 and y == -3) or (x == -2 and y == -2)) then S.CloseButton(f) end
            end
        end
        if kind == "CheckButton" then Check(f); return true end
        if FilterOwner(f) then
            if kind == "Frame" and H.Allowed(f.Button) and H.Allowed(f.Text) then
                local icon = H.Texture(f.icon) or H.Texture(f.Icon)
                local alpha = icon and icon:GetAlpha()
                S.Dropdown(f); Arrow(f.Button, "down"); H.Font(f.Text, Grey("body"))
                if icon then icon:SetAlpha(alpha) end
                return true
            end
            if kind == "EditBox" then nativeEditBox(f, {padInput = false}); return true end
            if kind == "Button" and not f.itemID and not f.itemId then
                local label = (f.GetFontString and f:GetFontString()) or f.text or f.Text
                if label then FilterButton(f); return true end
            end
        end
        if kind == "Slider" then
            H.LegacySlider(f)
            local thumb = f.GetThumbTexture and H.Texture(f:GetThumbTexture())
            if thumb and f.GetOrientation and f:GetOrientation() == "VERTICAL" then
                thumb:SetWidth(8)
                local name = f.GetName and f:GetName()
                Arrow(f.ScrollUpButton or name and _G[name .. "ScrollUpButton"], "up")
                Arrow(f.ScrollDownButton or name and _G[name .. "ScrollDownButton"], "down")
            end
            return true
        end
        if root and f == root.resizeGrip then Grip(f); return true end
        H.Resize(f)
        if kind == "Button" and f.art and f.dungeonName then
            -- Keep every artwork/status region and its native opacity, not just the image.
            H.ThinBackdrop(f)
            local function Border(_, r, g, b)
                if borderLocks[f] then return end
                if InCombatLockdown and InCombatLockdown() then refresh(); return end
                if r == nil and f.GetBackdropBorderColor then r, g, b = f:GetBackdropBorderColor() end
                local hover = r and g and b and r > 0.8 and g > 0.45 and b < 0.4
                if not hover and r and g and b and (math.abs(r - g) > 0.04 or math.abs(r - b) > 0.04) then return end
                if f.SetBackdropBorderColor then
                    borderLocks[f] = true
                    if hover then local cr, cg, cb = S.GetAccentColor(); f:SetBackdropBorderColor(cr, cg, cb, 1)
                    else f:SetBackdropBorderColor(borderR, borderG, borderB, 1) end
                    borderLocks[f] = false
                end
            end
            Border(); H.Hook(f, "SetBackdropBorderColor", Border)
            H.Font(f.title, Grey("title"))
            if f.topShade then f.topShade:SetColorTexture(0, 0, 0, 0.26) end
            if f.innerGlow then
                local gr, gg, gb = Shade("track")
                f.innerGlow:SetColorTexture(gr, gg, gb, 0.35)
            end
            for _, text in ipairs(H.Regions(f)) do H.Font(text) end
            return true
        end
        if kind == "Button" and f.SetBackdrop and not f.icon and not f.Icon and not f.itemID and not f.itemId then
            local label = (f.GetFontString and f:GetFontString()) or f.text or f.Text
            local parent = f.GetParent and f:GetParent()
            if label or (root and (f == root.languageSelectorButton or f == root.hideDungeonsButton
                or f == root.bugReportButton or f == root.favouritesButton or f == root.lootFilterButton
                or parent == root.homePanel or parent == root.languageMenu)) then
                local keep = {}
                for i, region in ipairs(H.Regions(f)) do
                    if region.GetTexture and region.GetDrawLayer and region:GetDrawLayer() == "ARTWORK" then
                        local key = "euiHeaderArtwork" .. i; f[key] = region; keep[#keep + 1] = key
                    end
                end
                H.Action(f, keep)
                for _, r in ipairs(H.Regions(f)) do H.Font(r, 1, 1, 1) end
                return true
            end
        end
        -- Brown text from the original parchment becomes unreadable on a dark panel.
        -- Keep item names/rarity, quest status indicators and portrait artwork intact.
        for _, key in ipairs(LOOT_META) do H.Font(f[key], Grey("muted")) end
    end

    local questQueue = {}
    queueQuest = function()
        if fullQueued or not ns.IsEnabled(module) then return end
        local serial = fullSerial
        H.Queue(questQueue, function()
            if serial ~= fullSerial then return end
            if Busy() then Ctx.Defer("full", refresh); return end
            local f = _G.ForeverDungeonJournalFrame
            if not H.Allowed(f) then return end
            QuestReadability(f)
            for _, key in ipairs(QUEST_CANVASES) do
                if H.Allowed(f[key]) and (not f[key].IsVisible or f[key]:IsVisible()) then H.Scan(f[key], queueQuest, Visit) end
            end
        end)
    end
    local function Exclude(f)
        local out = {}
        if f.dungeonMapArtHolder then out[f.dungeonMapArtHolder] = true end
        if f == _G.ForeverDungeonJournalFrame then
            for _, key in ipairs(SUB_WINDOWS) do
                if H.Allowed(f[key]) then out[f[key]] = true end
            end
        end
        return out
    end
    local Discover
    local function Watch(f)
        if not H.Allowed(f) or watchPass[f] == passSerial then return end
        watchPass[f] = passSerial
        local main = f == _G.ForeverDungeonJournalFrame
        H.Shell(f, refresh, {noTopBar = true})
        Popup(f)
        for _, key in ipairs(CLOSE_KEYS) do
            if H.Allowed(f[key]) then S.CloseButton(f[key]) end
        end
        local first = not watched[f]
        if first then
            watched[f] = true
            -- Private page renderers change panel colors; schedule after the whole render.
            H.Hook(f, "SetBackdropColor", refresh)
            H.Hook(f, "SetBackdropBorderColor", refresh)
        end
        local function Controls(source)
            if fullQueued then return end
            Discover()
            if main and H.Allowed(source) then
                local parent = source
                for _ = 1, 20 do
                    if parent == f or not H.Allowed(parent) then break end
                    if parent == f.questLeftPanel or parent == f.questRightPanel or parent == f.questTextInset then queueQuest(); return end
                    parent = parent.GetParent and parent:GetParent()
                end
            end
            local serial = fullSerial
            H.Queue(f, function()
                if serial ~= fullSerial then return end
                if Busy() then Ctx.Defer("full", refresh); return end
                H.Scan(f, Controls, Visit, Exclude(f))
            end)
        end
        if first or not f.IsVisible or f:IsVisible() then
            H.Scan(f, Controls, Visit, Exclude(f))
        end
    end

    -- The new windows: a name lookup each, so it can run after every click in a watched window.
    -- A found window is watched once; its own OnShow (from the walk) rescans it afterwards.
    local discovered = Weak()
    Discover = function()
        if not ns.IsEnabled(module) then return end
        for _, name in ipairs(NEW_WINDOWS) do
            local window = _G[name]
            if window and not discovered[window] and H.Allowed(window) then
                if Busy() then Ctx.Defer("full", refresh); return end
                discovered[window] = true
                Watch(window)
            end
        end
    end

    local function Apply()
        if not ns.IsEnabled(module) then fullQueued = false; return end
        passSerial = passSerial + 1
        local f = _G.ForeverDungeonJournalFrame
        if f then
            Watch(f)
            for _, key in ipairs(MODE_TABS) do ModeTab(f[key]) end
            for _, key in ipairs(PANEL_KEYS) do Panel(f[key]) end
            Canvas(f.homePanel)
            Canvas(f.leftPanel); Canvas(f.rightPanel)
            QuestReadability(f)
            for _, key in ipairs(PARCHMENT_KEYS) do H.Fade(f[key]) end
            if f.questInsetEdges then
                for _, edge in ipairs(f.questInsetEdges) do Fill(edge, panelR, panelG, panelB, 1) end
            end
            for _, key in ipairs(SOFT_TEXT_KEYS) do
                H.Font(f[key], Grey("soft"))
            end
            local r, g, b = S.GetAccentColor()
            H.Font(f.mainTitle, 1, 1, 1)
            H.Font(f.selectedQuestName, r, g, b)
            H.Font(f.homeTitle, r, g, b)
            H.Font(f.homeSubtitle, Grey("muted"))
            H.Font(f.dungeonTitle, r, g, b)
            if f.homePanel then
                for _, t in ipairs(H.Regions(f.homePanel)) do
                    if t.GetHeight and t:GetHeight() == 1 and t.SetColorTexture then local hr, hg, hb = Shade("track"); Fill(t, hr, hg, hb, 0.35) end
                end
            end
            if f.languageMenu then Panel(f.languageMenu); H.Scan(f.languageMenu, refresh, Visit) end
            if f.languageSelectorButton then Language(f.languageSelectorButton); H.Font(f.languageSelectorText, 1, 1, 1) end
            for _, key in ipairs(HEADER_CONTROLS) do
                local control = f[key]
                if H.Allowed(control) and control.SetHeight and (not control.GetHeight or control:GetHeight() ~= 24) then control:SetHeight(24) end
            end
            if H.Allowed(f.searchEditBox) and f.searchEditBox.ClearAllPoints and not placed[f.searchEditBox] then
                f.searchEditBox:ClearAllPoints(); f.searchEditBox:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -15)
                placed[f.searchEditBox] = true
            end
            H.Font(f.searchPlaceholder, Grey("muted"))
            local reportIcon = f.bugReportButton and H.Texture(f.bugReportButton.icon)
            if reportIcon and (reportIcon:GetWidth() ~= 18 or reportIcon:GetHeight() ~= 18) then reportIcon:SetSize(18, 18) end
            H.Font(f.selectedBossName, r, g, b)
            if H.Allowed(f.backButton) then S.Button(f.backButton) end
            if H.Allowed(f.questPrevStepButton) and S.SoftPageButton then S.SoftPageButton(f.questPrevStepButton, "<") end
            if H.Allowed(f.questNextStepButton) and S.SoftPageButton then S.SoftPageButton(f.questNextStepButton, ">") end
            for _, key in ipairs(SUB_WINDOWS_WATCH) do
                if f[key] then Watch(f[key]) end
            end
        end
        for _, name in ipairs(EXTRA_WINDOWS) do
            local window = _G[name]
            -- The Blizzard Settings category is embedded, so only style its controls.
            if window then
                if name == "ForeverDungeonJournalOptionsPanel" then H.Scan(window, refresh)
                else Watch(window) end
            end
        end
        Discover()
        for _, name in ipairs(LATE_EXPORTS) do
            H.Hook(journal, name, refresh) -- Some exports appear only after first opening.
        end
        fullQueued = false
    end
    -- A full pass invalidates queued quest and window repaints (their serial no longer matches).
    refresh = function() fullQueued = true; fullSerial = fullSerial + 1; Ctx.refresh() end
    for _, name in ipairs(EXPORTS) do H.Hook(journal, name, refresh) end
    -- The quest list and detail render privately (not on the journal's table) through a one-shot
    -- worker that renders once and hides: one refresh on hide is enough (no per-frame OnUpdate hook).
    if journal.questRefreshWorker then H.Script(journal.questRefreshWorker, "OnHide", refresh) end
    for _, name in ipairs(OPENERS) do H.Hook(journal, name, function() Discover() end) end

    Palette()
    -- The run tracker's right-click menu is built by a local function: follow the click.
    RunTracker(Ctx, journal, function(tracker) H.Script(tracker, "OnMouseUp", function() Discover() end) end)
    -- New panel colours first; the session's own looks listener then queues the full pass.
    if S.OnLooksChanged then S.OnLooksChanged(function()
        if ns.IsEnabled(module) then Palette() end
    end) end
    return Apply
end

-- The full pass waits for combat to end (the session holds it); the soft facade keeps
-- EllesmereUI's fills and hovers without the decorative button borders.
local function DefineSkin()
    local apply
    ns.SkinModule("ForeverDungeonJournal", {
        label = "Forever Dungeon Journal",
        available = function()
            local journal = _G.ForeverDungeonJournal_NS
            return journal and type(journal.ToggleJournal) == "function"
        end,
        style = function(S, module)
            nativeEditBox = S.EditBox
            return ns.CreateSoftSkin(S, module, HeaderIcon)
        end,
        install = function(Ctx) apply = Install(Ctx) end,
        refresh = function() if apply then apply() end end,
    })
end
ns.DefineSkin("ForeverDungeonJournal", DefineSkin)
