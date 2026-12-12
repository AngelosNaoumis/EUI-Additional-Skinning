local ADDON, ns = ...

-- The frame walk: shared frame reads, the helper set H every skin gets (safe calls, hooks,
-- the coalesced queue, Once, Scan), and its art and control parts (Engine/Art.lua, Engine/Controls.lua).

local Plain = ns.IsPlain

local EMPTY = {}

-- Stateless frame reads shared by every helper set and the soft skin.
local function Children(f)
    if f.GetNumChildren and f:GetNumChildren() == 0 then return EMPTY end
    return {f:GetChildren()}
end

local function Regions(f)
    if f.GetNumRegions and f:GetNumRegions() == 0 then return EMPTY end
    return {f:GetRegions()}
end

-- Children an EllesmereUI primitive created on a target's frame, mapped to that frame
-- (Engine/Skin.lua fills it). The walk skips one while it is still on that frame.
ns.Decorations = setmetatable({}, {__mode = "k"})
local Decorations = ns.Decorations

-- True when a backdrop has a real fill texture: a non-blank bgFile that is not an icon. An empty
-- or blank string is truthy in Lua but draws nothing, so it marks no panel.
function ns.HasBackdropFill(backdrop)
    if type(backdrop) ~= "table" then return false end
    local file = backdrop.bgFile
    if type(file) ~= "string" or not file:find("%S") then return false end
    return not file:lower():find("icons", 1, true)
end

-- Real UI object that is neither forbidden, protected, nor one of our own frames (ns.ValidFrame).
local Allowed = ns.ValidFrame

-- A missing value returns at once: callers probe optional fields (cell.Icon) on hot paths.
local function Texture(value)
    if value and Allowed(value) and value:GetObjectType() == "Texture" then return value end
end

-- The shared reads, for the soft skin in Engine/Controls.lua.
ns.FrameReads = {Children = Children, Regions = Regions, Allowed = Allowed, Texture = Texture}

-- Helper surface H given to every skin: safe calls, hooks, the coalesced queue and the scoped walk;
-- Engine/Art.lua and Engine/Controls.lua add the art and control helpers.
function ns.CreateSkinHelper(S, module)
    local H = {}
    local known, hooks, once = {}, {}, {}
    local pending, queued = {}, false
    local failures, scrolls = {}, {}

    H.Children, H.Regions, H.Allowed = Children, Regions, Allowed

    -- Reads H.Allowed late: a skin may replace it (OneForAll handles inherited protection).
    function H.Texture(value)
        if value and H.Allowed(value) and value:GetObjectType() == "Texture" then return value end
    end

    -- Execute fn, reporting each distinct error once through WoW's error handler.
    function H.Safe(fn, ...)
        local ok, err = pcall(fn, ...)
        if not ok and not failures[tostring(err)] then
            failures[tostring(err)] = true
            geterrorhandler()(ADDON .. ": " .. tostring(err))
        end
    end

    -- Post-hook object.name once; executes only while module is enabled.
    function H.Hook(object, name, callback)
        local kind = type(object)
        if (kind ~= "table" and kind ~= "userdata") or type(object[name]) ~= "function" then return end
        local h = hooks[object]
        if not h then h = {}; hooks[object] = h end
        if h[name] then return end
        h[name] = true
        hooksecurefunc(object, name, function(...)
            if ns.IsEnabled(module) then H.Safe(callback, ...) end
        end)
    end

    -- Post-hook a frame script once (HookScript, never SetScript); enabled-only, errors isolated.
    function H.Script(f, name, callback)
        if not H.Allowed(f) or not f.HookScript then return end
        if f.HasScript and not f:HasScript(name) then return end
        local h = hooks[f]
        if not h then h = {}; hooks[f] = h end
        local key = "script:" .. name
        if h[key] then return end
        h[key] = true
        f:HookScript(name, function(...)
            if ns.IsEnabled(module) then H.Safe(callback, ...) end
        end)
    end

    -- Coalesce callbacks under key onto the next frame.
    function H.Queue(key, callback)
        if not ns.IsEnabled(module) then return end
        pending[key] = callback
        if queued then return end
        queued = true
        C_Timer.After(0, function()
            queued = false
            local batch = pending; pending = {}
            if not ns.IsEnabled(module) then return end
            for k, fn in pairs(batch) do
                if not (batch[module] and scrolls[k]) then H.Safe(fn) end
            end
        end)
    end

    -- True the first time key is seen for f.
    function H.Once(f, key)
        local done = once[f]
        if not done then done = {}; once[f] = done end
        if done[key] then return false end
        done[key] = true
        return true
    end

    local scanRoots = setmetatable({}, {__mode = "k"})
    local ignoredKinds = {GameTooltip = true, PlayerModel = true, ModelScene = true}
    local MAX_DEPTH = 16

    local function PaintButton(frame)
        local label = (frame.GetFontString and frame:GetFontString()) or frame.Text or frame.text
        if label and not frame.icon and not frame.Icon then
            S.Button(frame)
            if S.StateButtonLabel then S.StateButtonLabel(frame) end
            return
        end
        local art = frame.GetNormalTexture and frame:GetNormalTexture()
        local path = art and art.GetTexture and art:GetTexture()
        if type(path) == "string" and Plain(path) and path:find("UI%-Panel%-MinimizeButton") then
            S.CloseButton(frame)
        end
    end

    local function PaintBar(frame)
        if not S.ApplyBarFill then return end
        S.ApplyBarFill(frame)
        local repainting = false
        H.Hook(frame, "SetStatusBarColor", function()
            if repainting then return end
            repainting = true
            S.ApplyBarFill(frame)
            repainting = false
        end)
    end

    local paint = {
        StatusBar = PaintBar,
        Button = PaintButton,
        CheckButton = function(frame) S.Checkbox(frame) end,
        DropdownButton = function(frame) S.Dropdown(frame) end,
        EditBox = function(frame) S.EditBox(frame, {padInput = true}) end,
        Slider = function(frame)
            if frame.GetThumbTexture and frame.GetOrientation and frame:GetOrientation() == "VERTICAL" then
                S.ScrollBar(frame)
            end
        end,
    }

    local function SquareButtonIcon(frame, icon)
        if not (icon and S.SquareIcon) then return end
        local width = frame.GetWidth and frame:GetWidth()
        local height = frame.GetHeight and frame:GetHeight()
        local square = Plain(width) and Plain(height) and type(width) == "number" and width > 0 and width == height
        if square then
            S.SquareIcon(icon, frame)
            return
        end
        local iw = icon.GetWidth and icon:GetWidth()
        local ih = icon.GetHeight and icon:GetHeight()
        if not (Plain(iw) and Plain(ih) and type(iw) == "number" and iw > 0 and math.abs(iw - ih) < 0.5) then
            return
        end
        if icon.GetTexCoord then
            local ulx, uly, _, _, _, _, lrx, lry = icon:GetTexCoord()
            if Plain(ulx) and Plain(uly) and Plain(lrx) and Plain(lry)
                and type(ulx) == "number" and type(uly) == "number"
                and type(lrx) == "number" and type(lry) == "number"
                and not (math.abs(ulx) < 0.01 and math.abs(uly) < 0.01
                    and math.abs(lrx - 1) < 0.01 and math.abs(lry - 1) < 0.01)
                and not (math.abs(ulx - 0.08) < 0.01 and math.abs(lrx - 0.92) < 0.01) then
                return
            end
        end
        S.SquareIcon(icon, nil)
    end

    local function Initialize(frame, kind, claimed, refresh)
        if not claimed then
            local primitive = paint[kind]
            if primitive then primitive(frame) end
            if kind == "Button" then
                SquareButtonIcon(frame, H.Icon(frame))
            end
            for _, region in ipairs(H.Regions(frame)) do
                if region:GetObjectType() == "FontString" then H.Font(region) end
            end
        end
        -- A click can build new content, so it queues a pass. Enable/disable changes no structure:
        -- labels (ns.StyledFacade) and skins that colour by state repaint that control themselves.
        if kind == "Button" or kind == "CheckButton" then H.Script(frame, "OnClick", refresh) end
        H.Script(frame, "OnShow", refresh)
        if kind == "ScrollFrame" and frame.ScrollBar then S.ScrollBar(frame.ScrollBar) end
    end

    local function AttachScroll(frame, scan)
        local context = scrolls[frame]
        if context then
            if scan.root ~= frame then context.scan = scan end
            return
        end
        context = {scan = scan}
        scrolls[frame] = context
        local function Restyle()
            local owner = context.scan
            H.Scan(frame, owner.refresh, owner.visit, owner.exclude)
        end
        H.Script(frame, "OnVerticalScroll", function()
            local owner = context.scan
            if owner.exclude then owner.refresh() else H.Queue(frame, Restyle) end
        end)
    end

    local function VisitTree(frame, scan, depth)
        if depth > MAX_DEPTH or not H.Allowed(frame) or (scan.exclude and scan.exclude[frame]) then return end
        local owner = Decorations[frame]
        if owner and frame:GetParent() == owner then return end
        local kind = frame:GetObjectType()
        if ignoredKinds[kind] then return end
        if kind == "ScrollFrame" then AttachScroll(frame, scan) end
        local claimed = scan.visit and scan.visit(frame, kind)
        if not known[frame] then
            known[frame] = true
            Initialize(frame, kind, claimed, scan.refresh)
        end
        if S.SortHeaderBar and frame.HeaderContainer and frame.HeaderContainer.GetChildren then
            S.SortHeaderBar(frame)
        end
        for _, child in ipairs(H.Children(frame)) do VisitTree(child, scan, depth + 1) end
    end

    -- Walk only the supplied frame subtree; never scans UIParent.
    function H.Scan(root, refresh, visit, exclude)
        if not root or not ns.IsEnabled(module) then return end
        local scan = scanRoots[root]
        if not scan then scan = {root = root}; scanRoots[root] = scan end
        scan.refresh, scan.visit, scan.exclude = refresh, visit, exclude
        VisitTree(root, scan, 0)
    end

    ns.AddArtHelpers(H, S, module)
    ns.AddControlHelpers(H, S, module)
    return H
end
