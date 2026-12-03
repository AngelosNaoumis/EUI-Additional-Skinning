local _, root = ...
local ns = root.AttunePort
-- Results skin: the table of characters in Attune's results view.
-- Ported 1:1 from BeautifulSkins_Attune (Skin/Results.lua, MIT, HeartOfD2).
local A, Theme, Skin = ns.Attune, ns.Theme, ns.Skin
local Paint, Bind = Theme.Paint, Theme.Bind

local OWN = {}
local stripes = setmetatable({}, { __mode = "k" })
local bars = {}
local GAP, MAX_STRIPES = 4, 400

---------------------------------------------------------------------------
-- Stripes behind the rows
---------------------------------------------------------------------------

local function ZebraColor(T)
    return T.mode == "light" and { 0, 0, 0, 0.045 } or { 1, 1, 1, 0.035 }
end

local function Zebra(content)
    if type(content) ~= "table" then return end
    local list = stripes[content]
    if not list then
        list = {}
        stripes[content] = list
    end
    local rowHeight = A.ResultRowHeight()
    local rows = rowHeight > 0 and math.floor(((content:GetHeight() or 0) - GAP) / rowHeight) or 0
    rows = math.max(0, math.min(rows, MAX_STRIPES))
    local used = 0
    for k = 1, rows - 1, 2 do
        used = used + 1
        local tex = list[used]
        if not tex then
            tex = Skin.Mine(content:CreateTexture(nil, "BACKGROUND"))
            Bind(tex, function(self, T) Paint(self, ZebraColor(T)) end)
            list[used] = tex
        end
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(GAP + k * rowHeight))
        tex:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(GAP + k * rowHeight))
        tex:SetHeight(rowHeight)
        tex:Show()
    end
    for i = used + 1, #list do list[i]:Hide() end
end

---------------------------------------------------------------------------
-- The holder
---------------------------------------------------------------------------

local function LineTexture(frame)
    if type(frame) ~= "table" or type(frame.GetRegions) ~= "function" then return nil end
    return (frame:GetRegions())
end

local function StyleHolder(p)
    local holder = p.holder
    if Skin.Once(holder, "results-box") then
        Skin.ClearBackdrop(OWN, holder)
        Skin.Boxed(holder, "canvasBg", "border")
        if p.headerBg then Bind(p.headerBg, function(self, T) Paint(self, T.bgAlt) end) end
        if p.nameShade then Bind(p.nameShade, function(self, T) Paint(self, Skin.With(T.bgAlt, 0.55)) end) end
        for _, frame in ipairs({ p.divider, p.headerLine }) do
            local tex = LineTexture(frame)
            if tex then Bind(tex, function(self, T) Paint(self, T.border) end) end
        end
        if p.vbar then bars.v = Skin.ThinBar(OWN, p.vbar, false, "results") end
        if p.hbar then bars.h = Skin.ThinBar(OWN, p.hbar, true, "results") end
        for _, content in ipairs({ p.bodyContent, p.nameContent }) do
            if content then A.HookScript(content, "OnSizeChanged", function() Zebra(content) end, "results") end
        end
    end
    Zebra(p.bodyContent)
    Zebra(p.nameContent)
end

---------------------------------------------------------------------------
-- The pooled controls above the table
---------------------------------------------------------------------------

local function Release(widget)
    Skin.Undo(widget)
end

local function Hold(widget)
    Skin.Begin(widget)
    local current = type(widget.events) == "table" and widget.events.OnRelease or nil
    if current == nil or current == Release then
        if type(widget.SetCallback) == "function" then widget:SetCallback("OnRelease", Release) end
    elseif Skin.Once(widget, "results-release") then
        A.HookMethod(widget, "OnRelease", Release, "results")
    end
end

local function StyleRadio(widget, T)
    Hold(widget)
    Skin.VertexColor(widget, widget.checkbg, T.textDim)
    Skin.VertexColor(widget, widget.check, T.accent)
    Skin.VertexColor(widget, widget.highlight, Skin.With(T.accent, 0.35))
    Skin.FlatText(widget, widget.text, T.text)
end

local function StyleSlider(widget, T)
    Hold(widget)
    Skin.FlatText(widget, widget.label, T.text)
    Skin.FlatText(widget, widget.lowtext, T.textDim)
    Skin.FlatText(widget, widget.hightext, T.textDim)
    Skin.FlatText(widget, widget.editbox, T.text)
    Skin.Backdrop(widget, widget.editbox, T.inputBg, T.border)
    local slider = widget.slider
    local thumb = type(slider) == "table" and type(slider.GetThumbTexture) == "function"
        and slider:GetThumbTexture() or nil
    Skin.VertexColor(widget, thumb, T.accent)
end

local function StyleControls()
    local controls = A.ResultControls()
    local T = Theme.Get()
    if controls.title then
        Hold(controls.title)
        Skin.FlatText(controls.title, controls.title.label, T.text)
    end
    for _, radio in ipairs(controls.radios) do StyleRadio(radio, T) end
    if controls.slider then StyleSlider(controls.slider, T) end
end

---------------------------------------------------------------------------
-- The texts of the table
---------------------------------------------------------------------------

local function StyleLabel(widget, color, all)
    if Skin.IsSkinned(widget) and not all then return false end
    Hold(widget)
    Skin.FlatText(widget, widget.label, color)
    return true
end

local function StyleContainer(container, color, all)
    if not container then return end
    local children = container.children
    for i = #children, 1, -1 do
        local child = children[i]
        if type(child) == "table" then
            if child.type == "Label" or child.type == "InteractiveLabel" then
                StyleLabel(child, color, all)
            elseif type(child.children) == "table" then
                if Skin.IsSkinned(child) and not all then return end
                Hold(child)
                A.EachLabel(child, function(label) StyleLabel(label, color, all) end)
            end
        end
    end
end

local function StyleTable(all)
    local T = Theme.Get()
    local tbl = A.ResultTable()
    StyleContainer(tbl.heads, T.header, all)
    StyleContainer(tbl.header, T.textDim, all)
    StyleContainer(tbl.names, T.text, all)
    StyleContainer(tbl.body, T.text, all)
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------

local function Apply(all)
    local parts = A.ResultParts()
    if parts then StyleHolder(parts) end
    if A.ResultsGroup() then StyleControls() end
    if parts then StyleTable(all) end
end

local function OnRows()
    if A.IsListView() then return end
    StyleTable(false)
end

local function OnView()
    if not A.IsListView() then Apply() end
end

function Skin.ResultsState()
    return { stripes = stripes, bars = bars, apply = Apply, zebra = Zebra, rows = OnRows }
end

Theme.OnChange(function()
    if ns.Modules.IsActive("results") and not A.IsListView() then ns.Modules.Run("results", Apply, true) end
end)

ns.Modules.Register("results", {
    requires = { "ToggleView", "Results", "Lang" },
    setting = "results",
    Enable = function()
        A.On("resultList", function() Apply(false) end, "results")
        A.On("resultRows", OnRows, "results")
        A.On("view", OnView, "results")
        Apply()
    end,
    Disable = function()
        Skin.Undo(OWN)
        local p = A.ResultParts()
        if p then Skin.Unbox(p.holder) end
        for _, list in pairs(stripes) do
            for _, tex in ipairs(list) do tex:Hide() end
        end
        for _, bar in pairs(bars) do
            bar.track:Hide()
            bar.thumb:Hide()
        end
    end,
})
