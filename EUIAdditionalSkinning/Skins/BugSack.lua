local ADDON, ns = ...
-- Notes: docs/skins/BugSack.md.
local function DefineSkin()
local selected = {}
local tabNames = {"BugSackTabAll", "BugSackTabSession", "BugSackTabLast", "BugSackTabOptions"}
local function Owned(tab)
    local name = tab and tab.GetName and tab:GetName()
    for _, value in ipairs(tabNames) do if name == value then return true end end
end
local function StyleText(C, text, shade)
    if not (text and text.GetObjectType and text:GetObjectType() == "FontString") then return end
    C.H.Font(text, shade, shade, shade)
    if text.SetWordWrap then text:SetWordWrap(false) end
    if text.SetMaxLines then text:SetMaxLines(1) end
    if text.SetDrawLayer then text:SetDrawLayer("OVERLAY", 7) end
    if text.SetAlpha then text:SetAlpha(1) end
end
local function Label(C, button)
    local enabled = not button.IsEnabled or button:IsEnabled()
    if issecretvalue and issecretvalue(enabled) then enabled = true end
    local shade = enabled and 1 or 0.65
    local fs = button.GetFontString and button:GetFontString()
    StyleText(C, fs, shade)
    if button.Text and button.Text ~= fs then StyleText(C, button.Text, shade) end
    if button.text and button.text ~= fs and button.text ~= button.Text then StyleText(C, button.text, shade) end
end
local function LabelWidth(button, minimum, pad)
    local text = button.GetFontString and button:GetFontString() or button.Text or button.text
    local width = text and text.GetStringWidth and text:GetStringWidth()
    if type(width) ~= "number" or (issecretvalue and issecretvalue(width)) then return minimum end
    return math.max(minimum, math.ceil(width + pad))
end
ns.Skin("BugSack", {
    label = "BugSack",
    autoControls = true, softBorders = true, immediateShow = true,
    available = function() return _G.BugSack ~= nil end,
    roots = function() return ns.SkinRoots({"BugSackFrame"}, {bottomBar = 76}) end,
    hooks = function(C, refresh)
        C.H.Hook(_G, "PanelTemplates_SelectTab", function(tab)
            if not Owned(tab) then return end
            for _, name in ipairs(tabNames) do selected[name] = _G[name] == tab end
            refresh()
        end)
        C.H.Hook(_G, "PanelTemplates_DeselectTab", function(tab)
            if Owned(tab) then selected[tab:GetName()] = false; refresh() end
        end)
        C.H.Hook(_G.BugSack, "OpenSack", C.RefreshNow)
        C.H.Hook(_G.BugSack, "OpenConfig", C.RefreshNow)
        C.H.Hook(_G.BugSack, "CreateOptionsTab", refresh)
    end,
    visit = function(C, f, kind)
        local H, S = C.H, C.S
        local name = f.GetName and f:GetName() or ""
        if name == "BugSackFrame" then
            H.Portrait(f, false)
            local previous
            for _, tabName in ipairs(tabNames) do
                local tab = _G[tabName]
                if H.Allowed(tab) then
                    if tab.ClearAllPoints and tab.SetPoint and H.Once(tab, "layout") then
                        tab:ClearAllPoints()
                        if previous then tab:SetPoint("LEFT", previous, "RIGHT", 4, 0)
                        else tab:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 8) end
                    end
                    previous = tab
                end
            end
        end
        if f == _G.BugSackScrollText then
            local scroll = f:GetParent()
            local nextButton = _G.BugSackNextButton
            if H.Allowed(scroll) and H.Allowed(nextButton) and scroll.GetPoint then
                local point, relative, anchor, x, y = scroll:GetPoint(2)
                local secret = issecretvalue and (issecretvalue(point) or issecretvalue(relative)
                    or issecretvalue(anchor) or issecretvalue(x) or issecretvalue(y))
                if not secret and point == "BOTTOMRIGHT" and relative == nextButton and anchor == "TOPRIGHT"
                    and type(y) == "number" and y < 10 then
                    scroll:SetPoint(point, relative, anchor, x, 10)
                end
            end
            if S.White then S.White(f) elseif f.SetTextColor then f:SetTextColor(1, 1, 1, 1) end
            return
        end
        if kind == "Button" then
            if Owned(f) then return H.Tab(f, selected[name]) end
            if name == "BugSackNextButton" or name == "BugSackPrevButton"
                or name == "BugSackSendButton" or name == "BugSackWipeButton" then
                -- Keep translated labels and native click/shift-click actions.
                H.Action(f, {"Text", "text"})
                if f.NineSlice then S.FadeNineSlice(f.NineSlice) end
                for _, getter in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
                    local texture = f[getter] and f[getter](f)
                    if texture then H.Fade(texture) end
                end
                Label(C, f)
                if H.Once(f, "labelState") then
                    local function Repaint() Label(C, f) end
                    for _, ev in ipairs({"OnShow", "OnEnter", "OnLeave", "OnMouseUp", "OnEnable", "OnDisable"}) do
                        H.Script(f, ev, Repaint)
                    end
                    for _, fn in ipairs({"Enable", "Disable", "SetEnabled", "SetText"}) do
                        H.Hook(f, fn, Repaint)
                    end
                end
                if f.ClearAllPoints and f.SetPoint and f.SetSize and H.Once(f, "layout") then
                    f:ClearAllPoints()
                    if name == "BugSackPrevButton" then
                        f:SetPoint("BOTTOMLEFT", BugSackFrame, "BOTTOMLEFT", 12, 46)
                        f:SetSize(LabelWidth(f, 104, 24), 20)
                    elseif name == "BugSackNextButton" then
                        f:SetPoint("BOTTOMRIGHT", BugSackFrame, "BOTTOMRIGHT", -12, 46)
                        f:SetSize(LabelWidth(f, 104, 24), 20)
                    else
                        f:SetPoint("BOTTOM", BugSackFrame, "BOTTOM", 0, 46)
                        f:SetSize(LabelWidth(f, 136, 28), 20)
                    end
                end
                return true
            end
            local parent = f.GetParent and f:GetParent()
            local window = _G.BugSackFrame
            -- Keep the caption's native drag, tooltip and search actions.
            if window and ((window.TitleContainer and parent == window.TitleContainer)
                or parent == window and f.GetScript and f:GetScript("OnDoubleClick")) then
                Label(C, f); return true
            end
        end
    end,
})

end
local register = ns.DefineSkin or ns.RegisterSkinDefinition
if register then register("BugSack", DefineSkin) else DefineSkin() end
