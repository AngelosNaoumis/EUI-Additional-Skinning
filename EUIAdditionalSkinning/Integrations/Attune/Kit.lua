local _, root = ...
local ns = root.AttunePort
-- UI kit: small themed building blocks for our own frames, ported 1:1 from BeautifulSkins
-- (UI/Kit.lua, MIT, HeartOfD2).
local Theme = ns.Theme
local Paint, Bind, Box, Refresh = Theme.Paint, Theme.Bind, Theme.Box, Theme.Refresh

local Kit = {}
ns.Kit = Kit

local WHEEL_STEP = 30

---------------------------------------------------------------------------
-- Text, dividers, hints, tooltips
---------------------------------------------------------------------------

function Kit.TextToken(T, key)
    if key == "accent" then return T.accentText or T.accent end
    return T[key] or T.text
end

function Kit.Text(parent, size, colorKey, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs.fnSize = size or 12
    if colorKey ~= false then fs.fnColor = colorKey or "text" end
    fs:SetJustifyH("LEFT")
    Bind(fs, function(self, T)
        if not (self.fnFont and self:SetFont(self.fnFont, self.fnSize, "") ~= false) then
            Theme.SetFont(self, self.fnSize)
        end
        if self.fnColor then Paint(self, Kit.TextToken(T, self.fnColor)) end
    end)
    return fs
end

function Kit.SetTextColor(fs, colorKey)
    fs.fnColor = colorKey
    Refresh(fs)
end

function Kit.SetTextSize(fs, size)
    fs.fnSize = size
    Refresh(fs)
end

function Kit.Divider(parent, vertical)
    local line = parent:CreateTexture(nil, "ARTWORK")
    Theme.Crisp(line)
    if vertical then line:SetWidth(1) else line:SetHeight(1) end
    Bind(line, function(self, T) Paint(self, T.border) end)
    return line
end

function Kit.Hint(parent, text)
    local fs = Kit.Text(parent, 12, "textDim")
    fs:SetPoint("LEFT", 12, 0)
    fs:SetPoint("RIGHT", -12, 0)
    fs:SetJustifyH("CENTER")
    fs:SetText(text or "")
    return fs
end

function Kit.Tooltip(frame, content, anchor)
    frame:HookScript("OnEnter", function(self)
        local lines = content
        if type(lines) == "function" then lines = lines(self) end
        if not lines then return end
        if type(lines) == "string" then lines = { lines } end
        GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
        GameTooltip:SetText(lines[1], 1, 1, 1)
        for i = 2, #lines do GameTooltip:AddLine(lines[i], 0.82, 0.82, 0.82, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Hover(button)
    local hl = button:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    Bind(hl, function(self, T) Paint(self, T.hover) end)
    button.hl = hl
    return hl
end

function Kit.Panel(parent, bgKey, edgeKey, role)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Bind(f, function(self, T) Box(self, T, bgKey, edgeKey, role) end)
    return f
end

---------------------------------------------------------------------------
-- Glyphs: vector icons drawn with lines
---------------------------------------------------------------------------

local function Circle(cx, cy, r, steps)
    local segs = {}
    for i = 0, steps - 1 do
        local a1, a2 = (i / steps) * 2 * math.pi, ((i + 1) / steps) * 2 * math.pi
        segs[#segs + 1] = {
            cx + r * math.cos(a1), cy + r * math.sin(a1),
            cx + r * math.cos(a2), cy + r * math.sin(a2),
        }
    end
    return segs
end

local LOCK_BODY = {
    { 0.25, 0.12, 0.75, 0.12 }, { 0.75, 0.12, 0.75, 0.52 },
    { 0.75, 0.52, 0.25, 0.52 }, { 0.25, 0.52, 0.25, 0.12 },
}

local GLYPHS = {
    close = { { 0.22, 0.22, 0.78, 0.78 }, { 0.22, 0.78, 0.78, 0.22 } },
    plus = { { 0.5, 0.18, 0.5, 0.82 }, { 0.18, 0.5, 0.82, 0.5 } },
    minus = { { 0.18, 0.5, 0.82, 0.5 } },
    up = { { 0.2, 0.36, 0.5, 0.66 }, { 0.5, 0.66, 0.8, 0.36 } },
    down = { { 0.2, 0.64, 0.5, 0.34 }, { 0.5, 0.34, 0.8, 0.64 } },
    left = { { 0.64, 0.2, 0.34, 0.5 }, { 0.34, 0.5, 0.64, 0.8 } },
    right = { { 0.36, 0.2, 0.66, 0.5 }, { 0.66, 0.5, 0.36, 0.8 } },
    back = { { 0.18, 0.5, 0.82, 0.5 }, { 0.18, 0.5, 0.42, 0.74 }, { 0.18, 0.5, 0.42, 0.26 } },
    check = { { 0.18, 0.5, 0.42, 0.26 }, { 0.42, 0.26, 0.84, 0.74 } },
    grip = { { 0.3, 0.12, 0.88, 0.7 }, { 0.5, 0.12, 0.88, 0.5 }, { 0.7, 0.12, 0.88, 0.3 } },
    search = Circle(0.43, 0.57, 0.24, 14),
    gear = Circle(0.5, 0.5, 0.2, 12),
    fit = {
        { 0.12, 0.88, 0.36, 0.88 }, { 0.12, 0.88, 0.12, 0.64 },
        { 0.88, 0.88, 0.64, 0.88 }, { 0.88, 0.88, 0.88, 0.64 },
        { 0.12, 0.12, 0.36, 0.12 }, { 0.12, 0.12, 0.12, 0.36 },
        { 0.88, 0.12, 0.64, 0.12 }, { 0.88, 0.12, 0.88, 0.36 },
        { 0.36, 0.38, 0.64, 0.38 }, { 0.64, 0.38, 0.64, 0.62 },
        { 0.64, 0.62, 0.36, 0.62 }, { 0.36, 0.62, 0.36, 0.38 },
    },
    lock = {
        { 0.35, 0.52, 0.35, 0.72 }, { 0.35, 0.72, 0.42, 0.82 },
        { 0.42, 0.82, 0.58, 0.82 }, { 0.58, 0.82, 0.65, 0.72 },
        { 0.65, 0.72, 0.65, 0.52 },
    },
    unlock = {
        { 0.35, 0.52, 0.35, 0.8 }, { 0.35, 0.8, 0.42, 0.9 },
        { 0.42, 0.9, 0.58, 0.9 }, { 0.58, 0.9, 0.65, 0.8 },
        { 0.65, 0.8, 0.65, 0.7 },
    },
    ignore = Circle(0.5, 0.5, 0.36, 16),
    checkbox = {
        { 0.2, 0.2, 0.8, 0.2 }, { 0.8, 0.2, 0.8, 0.8 },
        { 0.8, 0.8, 0.2, 0.8 }, { 0.2, 0.8, 0.2, 0.2 },
        { 0.32, 0.5, 0.46, 0.35 }, { 0.46, 0.35, 0.7, 0.65 },
    },
    bullets = {
        { 0.12, 0.74, 0.26, 0.74 }, { 0.38, 0.74, 0.88, 0.74 },
        { 0.12, 0.5, 0.26, 0.5 }, { 0.38, 0.5, 0.88, 0.5 },
        { 0.12, 0.26, 0.26, 0.26 }, { 0.38, 0.26, 0.88, 0.26 },
    },
}
for _, kind in ipairs({ "lock", "unlock" }) do
    for _, seg in ipairs(LOCK_BODY) do table.insert(GLYPHS[kind], seg) end
end
table.insert(GLYPHS.ignore, { 0.25, 0.75, 0.75, 0.25 })
table.insert(GLYPHS.search, { 0.6, 0.4, 0.82, 0.18 })
for i = 0, 7 do
    local a = i / 8 * 2 * math.pi
    table.insert(GLYPHS.gear, {
        0.5 + 0.3 * math.cos(a), 0.5 + 0.3 * math.sin(a),
        0.5 + 0.4 * math.cos(a), 0.5 + 0.4 * math.sin(a),
    })
end
Kit.GLYPHS = GLYPHS

local function PixelUnit(frame)
    local factor
    if PixelUtil and type(PixelUtil.GetPixelToUIUnitFactor) == "function" then
        factor = PixelUtil.GetPixelToUIUnitFactor()
    elseif type(GetPhysicalScreenSize) == "function" then
        local _, h = GetPhysicalScreenSize()
        if type(h) == "number" and h > 0 then factor = 768 / h end
    end
    local scale = frame:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    return (type(factor) == "number" and factor > 0 and factor or 1) / scale
end

local raster = {}
local SUB = 4

local function Rasterize(kind, n, t)
    local key = kind .. ":" .. n .. ":" .. t
    if raster[key] then return raster[key] end
    local segs = GLYPHS[kind] or GLYPHS.close
    local half = t / 2
    local odd = t % 2 == 1
    local function Hint(v)
        local p = v * n
        if odd then
            p = math.floor(p) + 0.5
            return math.max(0.5, math.min(n - 0.5, p))
        end
        p = math.floor(p + 0.5)
        return math.max(1, math.min(n - 1, p))
    end
    local cover = {}
    for _, seg in ipairs(segs) do
        local x1, y1, x2, y2 = Hint(seg[1]), Hint(seg[2]), Hint(seg[3]), Hint(seg[4])
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local ux, uy = 1, 0
        if len > 0 then ux, uy = dx / len, dy / len end
        local minX = math.max(0, math.floor(math.min(x1, x2) - half - 1))
        local maxX = math.min(n - 1, math.floor(math.max(x1, x2) + half + 1))
        local minY = math.max(0, math.floor(math.min(y1, y2) - half - 1))
        local maxY = math.min(n - 1, math.floor(math.max(y1, y2) + half + 1))
        for cy = minY, maxY do
            for cx = minX, maxX do
                local hits = 0
                for sy = 0, SUB - 1 do
                    local py = cy + (sy + 0.5) / SUB - y1
                    for sx = 0, SUB - 1 do
                        local px = cx + (sx + 0.5) / SUB - x1
                        local along = px * ux + py * uy
                        local across = math.abs(px * uy - py * ux)
                        if across <= half and along >= -half and along <= len + half then hits = hits + 1 end
                    end
                end
                if hits > 0 then
                    local index = cy * n + cx
                    local c = hits / (SUB * SUB)
                    if c > (cover[index] or 0) then cover[index] = c end
                end
            end
        end
    end
    local runs = {}
    for cy = 0, n - 1 do
        local runX, runA
        for cx = 0, n do
            local c = cx < n and cover[cy * n + cx] or 0
            local a = (c >= 0.8 and 1) or (c >= 0.5 and 0.66) or (c >= 0.22 and 0.33) or 0
            if a ~= runA then
                if runA and runA > 0 then runs[#runs + 1] = { runX, cy, cx - runX, runA } end
                runX, runA = cx, a
            end
        end
    end
    raster[key] = runs
    return runs
end
Kit.RasterizeGlyph = Rasterize

local glyphs = setmetatable({}, { __mode = "k" })

function Kit.Glyph(parent, kind, size, colorKey)
    local g = CreateFrame("Frame", nil, parent)
    g:SetSize(size, size)
    g.size = size
    g.cells = {}
    g.runs = {}
    g.colorKey = colorKey or "textDim"
    function g:Render()
        local unit = PixelUnit(self)
        local n = math.max(5, math.floor(self.size / unit + 0.5))
        local t = math.max(1, math.floor(n / 8 + 0.5))
        if n % 2 ~= t % 2 then n = n - 1 end
        local runs = Rasterize(self.kind, n, t)
        local offset = (self.size - n * unit) / 2
        for i, r in ipairs(runs) do
            local cell = self.cells[i]
            if not cell then
                cell = self:CreateTexture(nil, "ARTWORK")
                Theme.Crisp(cell)
                self.cells[i] = cell
            end
            cell:ClearAllPoints()
            cell:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", offset + r[1] * unit, offset + r[2] * unit)
            cell:SetSize(r[3] * unit, unit)
            cell.alpha = r[4]
            cell:Show()
        end
        for i = #runs + 1, #self.cells do self.cells[i]:Hide() end
        self.runs = runs
        self.renderedUnit = unit
        Refresh(self)
    end
    function g:CheckScale()
        if self.kind and PixelUnit(self) ~= self.renderedUnit then self:Render() end
    end
    function g:SetKind(newKind)
        self.kind = newKind
        self:Render()
    end
    function g:SetColorKey(key)
        self.colorKey = key
        Refresh(self)
    end
    Bind(g, function(self, T)
        local color = T[self.colorKey] or T.textDim
        for i = 1, #self.runs do Paint(self.cells[i], color, self.cells[i].alpha) end
    end)
    g:HookScript("OnShow", g.CheckScale)
    glyphs[g] = true
    g:SetKind(kind)
    return g
end

function Kit.RefreshGlyphs()
    for g in pairs(glyphs) do g:CheckScale() end
end

ns.OnReady(function()
    ns.OnEvent("UI_SCALE_CHANGED", function()
        if ns.IsLive() then Kit.RefreshGlyphs() end
    end)
    ns.OnEvent("DISPLAY_SIZE_CHANGED", function()
        if ns.IsLive() then Kit.RefreshGlyphs() end
    end)
end)

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

local VARIANTS = {
    normal = { bg = "control", edge = "border", text = "text" },
    primary = { bg = "accent", text = "onAccent" },
    danger = { bg = "control", edge = "danger", text = "danger" },
    ghost = { text = "textDim" },
}

local buttons = setmetatable({}, { __mode = "k" })

local function IsMenuStyle()
    return root.ButtonStyle and root.ButtonStyle("Attune") == "gamemenu"
        and ns.S and type(ns.S.Button) == "function"
end

local function SetFFDVisible(b, show)
    local E = _G.EllesmereUI
    local bs = E and E._ModuleNS and E._ModuleNS.EllesmereUIBlizzardSkin
    local ws = bs and bs.WSkin
    local data = ws and ws.GetFFD and ws.GetFFD(b)
    if not data then return end
    if data.hover then data.hover:SetAlpha(show and 1 or 0) end
    if data.bg then data.bg:SetAlpha(show and 1 or 0) end
    if data.btnBorder then
        if show and data.btnBorder.Show then data.btnBorder:Show()
        elseif not show and data.btnBorder.Hide then data.btnBorder:Hide() end
    end
    local pp = E and (E.PanelPP or E.PP)
    if show and pp and pp.ShowBorder then pp.ShowBorder(b)
    elseif not show and pp and pp.HideBorder then pp.HideBorder(b) end
end

local function PaintButton(b, T)
    if IsMenuStyle() then
        if b.fnBox then
            b.fnBox.bg:Hide()
            for i = 1, 4 do b.fnBox.edges[i]:Hide() end
        end
        if b.hl then b.hl:SetAlpha(0) end
        if not b.fnMenuStyled then
            b.fnMenuStyled = true
            ns.S.Button(b)
        else
            SetFFDVisible(b, true)
        end
        Paint(b.label, T.text, b:IsEnabled() and 1 or 0.45)
        return
    end
    if b.fnMenuStyled then SetFFDVisible(b, false) end
    if b.hl then b.hl:SetAlpha(1) end
    local v = VARIANTS[b.variant] or VARIANTS.normal
    Box(b, T, v.bg, v.edge, v.bg == "control" and "button" or nil)
    Paint(b.label, T[v.text], b:IsEnabled() and 1 or 0.45)
end

function Kit.Button(parent, w, text, onClick, h, variant)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w or 100, h or 22)
    b.variant = variant or "normal"
    b.label = Kit.Text(b, 12, false)
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -6, 0)
    b.label:SetJustifyH("CENTER")
    b.label:SetWordWrap(false)
    b.label:SetText(text or "")
    Hover(b)
    b.onClick = onClick
    b:SetScript("OnClick", function(self, button)
        if self.onClick then self.onClick(self, button) end
    end)
    b:SetScript("OnEnable", Refresh)
    b:SetScript("OnDisable", Refresh)
    function b:SetLabel(newText) self.label:SetText(newText or "") end
    function b:SetVariant(newVariant)
        self.variant = newVariant
        Refresh(self)
    end
    buttons[b] = true
    Bind(b, PaintButton)
    return b
end

ns.OnReady(function()
    if root.RefreshButtonStyle then
        hooksecurefunc(root, "RefreshButtonStyle", function(id)
            if (id == nil or id == "Attune") and ns.IsLive() then
                for b in pairs(buttons) do Refresh(b) end
            end
        end)
    end
end)

function Kit.IconButton(parent, size, kind, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    Hover(b)
    if GLYPHS[kind] then
        b.glyph = Kit.Glyph(b, kind, math.floor(size * 0.7 + 0.5), "textDim")
        b.glyph:SetPoint("CENTER")
    else
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(kind)
        b.icon:SetPoint("CENTER")
        b.icon:SetSize(size * 0.8, size * 0.8)
    end
    local function Tint(self)
        if not self.glyph then return end
        local key = self.colorOverride or (self.active and "accent") or (self.hovered and "text") or "textDim"
        self.glyph:SetColorKey(key)
    end
    b:SetScript("OnEnter", function(self) self.hovered = true; Tint(self) end)
    b:SetScript("OnLeave", function(self) self.hovered = false; Tint(self) end)
    b:SetScript("OnClick", function(self, button) if onClick then onClick(self, button) end end)
    function b:SetActive(on)
        self.active = on and true or false
        Tint(self)
    end
    function b:SetColorOverride(key)
        self.colorOverride = key
        Tint(self)
    end
    function b:SetGlyph(newKind)
        if self.glyph then self.glyph:SetKind(newKind) end
    end
    if tip then Kit.Tooltip(b, tip, "ANCHOR_TOP") end
    return b
end

---------------------------------------------------------------------------
-- Inputs
---------------------------------------------------------------------------

function Kit.PaintSelection(edit, T)
    local c = T and T.accent
    if c and type(edit.SetHighlightColor) == "function" then
        edit:SetHighlightColor(c[1], c[2], c[3], 0.55)
    end
end

function Kit.AttachCaret(edit)
    local caret = edit:CreateTexture(nil, "OVERLAY", nil, 7)
    edit.fnCaret = caret
    caret:SetWidth(2)
    caret:SetHeight(14)
    caret:Hide()
    Bind(caret, function(self, T) Paint(self, T.text) end)
    local anim
    if caret.CreateAnimationGroup then
        anim = caret:CreateAnimationGroup()
        anim:SetLooping("REPEAT")
        local fadeOut = anim:CreateAnimation("Alpha")
        fadeOut:SetOrder(1)
        fadeOut:SetFromAlpha(1)
        fadeOut:SetToAlpha(0)
        fadeOut:SetDuration(0.1)
        fadeOut:SetStartDelay(0.4)
        local fadeIn = anim:CreateAnimation("Alpha")
        fadeIn:SetOrder(2)
        fadeIn:SetFromAlpha(0)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.1)
        fadeIn:SetStartDelay(0.4)
    end
    local function Restart()
        caret:Show()
        if anim then
            anim:Stop()
            anim:Play()
        end
    end
    local function Place(_, x, y, _, h)
        if type(x) ~= "number" then return end
        caret:ClearAllPoints()
        caret:SetPoint("TOPLEFT", edit, "TOPLEFT", x, y)
        caret:SetHeight(math.max(8, h or 14))
        if edit:HasFocus() then Restart() end
    end
    edit:HookScript("OnCursorChanged", Place)
    edit:HookScript("OnEditFocusGained", Restart)
    edit:HookScript("OnEditFocusLost", function()
        if anim then anim:Stop() end
        caret:Hide()
    end)
    edit:HookScript("OnHide", function()
        if anim then anim:Stop() end
        caret:Hide()
    end)
    return caret
end

function Kit.EditBox(parent, w, h, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetSize(w or 140, h or 22)
    local e = CreateFrame("EditBox", nil, f)
    e:SetPoint("TOPLEFT", 6, 0)
    e:SetPoint("BOTTOMRIGHT", -6, 0)
    e:SetAutoFocus(false)
    e:SetMultiLine(false)
    if opts.maxLetters then e:SetMaxLetters(opts.maxLetters) end
    if opts.numeric then e:SetNumeric(true) end
    f.edit = e
    f.placeholder = Kit.Text(f, opts.size or 12, "textDim")
    f.placeholder:SetPoint("LEFT", 6, 0)
    f.placeholder:SetPoint("RIGHT", -6, 0)
    f.placeholder:SetWordWrap(false)
    f.placeholder:SetText(opts.placeholder or "")

    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", function(self)
        if opts.onEnter then opts.onEnter(self:GetText()) end
        self:ClearFocus()
    end)
    e:SetScript("OnEditFocusGained", function() f.focused = true; Refresh(f) end)
    e:SetScript("OnEditFocusLost", function() f.focused = false; Refresh(f) end)
    e:SetScript("OnTextChanged", function(self, userInput)
        f.placeholder:SetShown(self:GetText() == "" and not f.focused)
        if opts.onChange then opts.onChange(self:GetText(), userInput) end
    end)
    Kit.AttachCaret(e)
    f:EnableMouse(true)
    f:SetScript("OnMouseDown", function() e:SetFocus() end)

    function f:SetText(text) self.edit:SetText(text or "") end
    function f:GetText() return self.edit:GetText() end
    function f:SetFocus() self.edit:SetFocus() end
    function f:ClearFocus() self.edit:ClearFocus() end
    Bind(f, function(self, T)
        Box(self, T, "inputBg", "border", "input")
        if self.focused then Theme.Edge(self, T.accent) end
        Theme.SetFont(self.edit, opts.size or 12)
        Paint(self.edit, T.text)
        Kit.PaintSelection(self.edit, T)
        self.placeholder:SetShown(self.edit:GetText() == "" and not self.focused)
    end)
    return f
end

function Kit.Checkbox(parent, text, get, set, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(20)
    b.box = Kit.Panel(b, "inputBg", "border", "input")
    b.box:SetSize(14, 14)
    b.box:SetPoint("LEFT", 0, 0)
    b.mark = Kit.Glyph(b.box, "check", 12, "accent")
    b.mark:SetPoint("CENTER")
    b.label = Kit.Text(b, size or 12, "text")
    b.label:SetPoint("LEFT", b.box, "RIGHT", 6, 0)
    b.label:SetText(text or "")
    function b:Update()
        self.mark:SetShown(get() and true or false)
        self:SetWidth(20 + self.label:GetStringWidth())
    end
    b:SetScript("OnClick", function(self)
        set(not get())
        self:Update()
    end)
    Bind(b, function(self) self:Update() end)
    return b
end

---------------------------------------------------------------------------
-- Scrolling
---------------------------------------------------------------------------

local function ScrollBar(owner, onScroll)
    local bar = CreateFrame("Frame", nil, owner)
    bar:SetWidth(5)
    bar:SetPoint("TOPRIGHT", -2, -2)
    bar:SetPoint("BOTTOMRIGHT", -2, 2)
    bar.track = bar:CreateTexture(nil, "BACKGROUND")
    bar.track:SetAllPoints()
    bar.thumb = CreateFrame("Button", nil, bar)
    bar.thumb:SetWidth(5)
    bar.thumb.tex = bar.thumb:CreateTexture(nil, "ARTWORK")
    bar.thumb.tex:SetAllPoints()
    bar.offset, bar.max, bar.ratio = 0, 0, 1
    Bind(bar, function(self, T)
        Paint(self.track, T.track)
        Paint(self.thumb.tex, T.thumb)
    end)
    function bar:Update(offset, maxOffset, ratio)
        self.offset, self.max, self.ratio = offset, maxOffset, ratio
        if maxOffset <= 0 then
            self:Hide()
            return
        end
        self:Show()
        local trackH = self:GetHeight()
        local thumbH = math.max(16, trackH * math.min(1, ratio))
        self.thumb:SetHeight(thumbH)
        self.thumb:ClearAllPoints()
        self.thumb:SetPoint("TOP", self, "TOP", 0, -(trackH - thumbH) * offset / maxOffset)
    end
    bar.thumb:SetScript("OnMouseDown", function(thumb)
        local _, y = GetCursorPosition()
        thumb.dragY, thumb.dragOffset = y / thumb:GetEffectiveScale(), bar.offset
        -- lint-allow: polling by Angelos: BeautifulSkins Kit scrollbar thumb drag, ported 1:1
        thumb:SetScript("OnUpdate", function(self)
            local _, cy = GetCursorPosition()
            local travel = bar:GetHeight() - self:GetHeight()
            if travel <= 0 then return end
            local delta = (self.dragY - cy / self:GetEffectiveScale()) * bar.max / travel
            onScroll(self.dragOffset + delta)
        end)
    end)
    -- lint-allow: polling by Angelos: clearing BeautifulSkins Kit scrollbar thumb drag
    bar.thumb:SetScript("OnMouseUp", function(thumb) thumb:SetScript("OnUpdate", nil) end)
    -- lint-allow: polling by Angelos: clearing BeautifulSkins Kit scrollbar thumb drag
    bar.thumb:SetScript("OnHide", function(thumb) thumb:SetScript("OnUpdate", nil) end)
    return bar
end

function Kit.ScrollArea(parent)
    local f = CreateFrame("Frame", nil, parent)
    local sf = CreateFrame("ScrollFrame", nil, f)
    sf:SetPoint("TOPLEFT")
    sf:SetPoint("BOTTOMRIGHT", -10, 0)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(1, 1)
    sf:SetScrollChild(child)
    f.scroll, f.child = sf, child
    local function MaxOffset() return math.max(0, child:GetHeight() - sf:GetHeight()) end
    function f:SetOffset(value)
        local maxOffset = MaxOffset()
        value = math.max(0, math.min(maxOffset, value or 0))
        sf:SetVerticalScroll(value)
        local view = sf:GetHeight()
        self.bar:Update(value, maxOffset, view / math.max(view, child:GetHeight()))
    end
    function f:SetContentHeight(h)
        child:SetHeight(math.max(1, h))
        self:SetOffset(sf:GetVerticalScroll())
    end
    function f:GetOffset() return sf:GetVerticalScroll() end
    f.bar = ScrollBar(f, function(value) f:SetOffset(value) end)
    sf:SetScript("OnSizeChanged", function(self, w)
        child:SetWidth(w)
        f:SetOffset(self:GetVerticalScroll())
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta) self:SetOffset(sf:GetVerticalScroll() - delta * WHEEL_STEP) end)
    return f
end
