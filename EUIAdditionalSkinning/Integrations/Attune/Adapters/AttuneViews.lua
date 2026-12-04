local _, root = ...
local ns = root.AttunePort
-- Attune adapter, continued from Attune.lua: the chain graph, list rows, status mapping,
-- actions, search and results. Ported 1:1 from BeautifulSkins_Attune (MIT, HeartOfD2).

local A = ns.Attune
local Lang = A.Lang
local helpers = ns.AttuneAdapterHelpers
local IsFrame, DB, Plain = helpers.IsFrame, helpers.DB, helpers.Plain
local TOLERANCE = 0.02
local ZOOM_MIN, ZOOM_MAX = 0.1, 1.5
local ATTUNE_ZOOM_MIN, ATTUNE_ZOOM_MAX = 0.5, 1.0
local unknownStates = {}

---------------------------------------------------------------------------
-- Chain graph: geometry, card parts, lines, header, scroll
---------------------------------------------------------------------------

A.GRAPH = {
    nodeWidth = 170, nodeHeight = 48, hGap = 10, vGap = 30, iconSize = 32, lineThickness = 6,
    sidePad = 10, sideGap = 8, sideBoxGap = 28,
}

A.DUNGEON_ART_ALPHA = 0.08

function A.NodeWidth(step)
    if type(step) == "table" and step.HALFSIZE then return (A.GRAPH.nodeWidth - A.GRAPH.hGap) / 2 end
    return A.GRAPH.nodeWidth
end

function A.StepIcon(step)
    if type(step) ~= "table" then return nil end
    if A.TypeKey(step) == "end" then
        local a = A.AttuneById(step.ID_ATTUNE)
        if a and a.ICON then return a.ICON end
    end
    return step.ICON
end

function A.NodePosition(node)
    if not IsFrame(node) then return nil end
    local _, _, _, x, y = node:GetPoint(1)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y
end

function A.NodeBadge(parts, step)
    local notif, text = parts and parts.notif, parts and parts.notifText
    if not IsFrame(notif) or not notif:IsShown() then return nil end
    local count = text and type(text.GetText) == "function" and text:GetText() or nil
    count = Plain(count)
    if count == nil or count == "" then return nil end
    local kind = A.TypeKey(step) == "end" and "done" or "here"
    local normal = type(notif.GetNormalTexture) == "function" and notif:GetNormalTexture() or nil
    local file = normal and type(normal.GetTexture) == "function" and normal:GetTexture() or nil
    if type(file) == "string" then
        file = file:lower()
        if file:find("completion", 1, true) then kind = "done" elseif file:find("notification", 1, true) then kind = "here" end
    end
    return tostring(count), kind
end

function A.IncomingLines(step, node)
    local list = {}
    if type(step) ~= "table" or step.ID == nil then return list end
    local follows = tostring(step.FOLLOWS or "0")
    if follows == "0" then return list end
    local id = tostring(step.ID)
    local curX, curY = A.NodePosition(node)
    if not curX then return list end
    for from in follows:gmatch("[^&|]+") do
        local l1 = _G["Attune_Line1_" .. id .. "_" .. from]
        local l2 = _G["Attune_Line2_" .. id .. "_" .. from]
        local l3 = _G["Attune_Line3_" .. id .. "_" .. from]
        local px, py = A.NodePosition(_G["Attune_Node_" .. from])
        if px and IsFrame(l1) and IsFrame(l2) and IsFrame(l3) and l1:IsShown() then
            list[#list + 1] = { line1 = l1, line2 = l2, line3 = l3, dx = px - curX, dy = py - curY, from = from }
        end
    end
    return list
end

function A.SpacerFill(step)
    local line = type(step) == "table" and _G["Attune_SpacerFill_" .. tostring(step.ID)] or nil
    return IsFrame(line) and line:IsShown() and line or nil
end

function A.SideFeeder(step)
    local line = type(step) == "table" and _G["Attune_SideFeeder_" .. tostring(step.ID)] or nil
    return IsFrame(line) and line:IsShown() and line or nil
end

function A.ChainHeader()
    local scroll = A.GraphScroll()
    if not scroll then return nil end
    local kids = type(scroll.children) == "table" and scroll.children or {}
    local h = { scroll = scroll, labels = {} }
    for i, w in ipairs(kids) do
        if type(w) == "table" then
            local first = type(w.children) == "table" and w.children[1] or nil
            if w.type == "SimpleGroup" and i == #kids and i > 1 then
                h.mask = w
            elseif w.type == "SimpleGroup" and type(first) == "table" and first.type == "Label" and not h.group then
                h.group, h.title = w, first
                h.labels[#h.labels + 1] = w
            elseif w.type == "Label" then
                h.labels[#h.labels + 1] = w
                local fs = w.label
                local text = fs and type(fs.GetText) == "function" and fs:GetText() or nil
                if h.group and not h.desc and type(text) == "string" and text:find("%S") then h.desc = w end
            end
        end
    end
    return h
end

function A.WorkInProgress()
    local scroll = A.GraphScroll()
    local frame = scroll and scroll.frame
    if not IsFrame(frame) then return nil end
    for _, child in ipairs({ frame:GetChildren() }) do
        local text = child.obj == nil and child ~= _G.AttuneSkipCheck and child.text or nil
        if type(text) == "table" and type(text.GetObjectType) == "function" and text:GetObjectType() == "FontString" then
            return child
        end
    end
    return nil
end

function A.Zoom()
    local rootFrame = A.GraphRoot()
    local zoom = rootFrame and rootFrame:GetScale() or A.StoredZoom() or 1
    if type(zoom) ~= "number" or zoom < 0.01 then zoom = 1 end
    return zoom
end

local graphHeader, graphHeight

function A.SetGraphHeader(height)
    graphHeader = type(height) == "number" and height > 0 and height or nil
    A.PlaceGraph()
end

function A.GraphHeader()
    return graphHeader
end

function A.PlaceGraph()
    local rootFrame = A.GraphRoot()
    if not rootFrame or not graphHeader or rootFrame:GetNumPoints() < 1 then return end
    local point, relative, relativePoint, x = rootFrame:GetPoint(1)
    if point ~= "TOP" or not IsFrame(relative) then return end
    rootFrame:ClearAllPoints()
    rootFrame:SetPoint("TOP", relative, relativePoint or "TOP", type(x) == "number" and x or 0, -graphHeader / A.Zoom())
end

-- Remember the chain header height at zoom 1 (the adapter hooks call it on a selection).
function A.NoteGraphHeight()
    local h = A.ChainHeader()
    local mask = h and h.mask
    if not mask or type(mask.frame) ~= "table" then
        graphHeight = nil
        return
    end
    local zoom = A.StoredZoom() or 1
    graphHeight = math.max(0, ((mask.frame:GetHeight() or 50) - 50) / (zoom > 0 and zoom or 1))
end

function A.GraphHeight()
    return graphHeight
end

local function LabelStack(h)
    local stack = 0
    for _, w in ipairs(h.labels) do
        if type(w.frame) == "table" then stack = stack + (w.frame:GetHeight() or 0) end
    end
    return stack
end

function A.FitGraphContent()
    local h = A.ChainHeader()
    if not h or not h.mask or not graphHeight then return false end
    local stack = LabelStack(h)
    local header = graphHeader or stack + 8
    local need = header + graphHeight * A.Zoom() + 50 - stack
    if type(h.mask.SetHeight) ~= "function" or type(h.scroll.DoLayout) ~= "function" then return false end
    h.mask:SetHeight(math.max(1, need))
    h.scroll:DoLayout()
    return true
end

function A.GraphScrollState()
    local scroll = A.GraphScroll()
    if not scroll or not IsFrame(scroll.scrollframe) or not IsFrame(scroll.content) then return nil end
    local status = scroll.status or scroll.localstatus or {}
    return tonumber(status.offset) or 0, scroll.scrollframe:GetHeight() or 0, scroll.content:GetHeight() or 0,
        scroll.scrollBarShown and true or false
end

function A.ScrollGraphTo(offset)
    local scroll = A.GraphScroll()
    local _, view, content, shown = A.GraphScrollState()
    if not shown or type(offset) ~= "number" or not IsFrame(scroll.scrollbar) then return false end
    local range = content - view
    if range <= 0 then return false end
    offset = math.max(0, math.min(range, offset))
    scroll.scrollbar:SetValue(offset / range * 1000)
    return true
end

function A.ChainExtent()
    local extent = 0
    for _, item in ipairs(A.ShownNodes()) do
        local x = A.NodePosition(item.node)
        if x then extent = math.max(extent, math.abs(x) + A.NodeWidth(item.step) / 2) end
    end
    for _, b in ipairs(A.Boxes()) do
        local box = b.box
        if box:IsShown() then
            local x = A.NodePosition(box)
            if x then extent = math.max(extent, math.abs(x) + (box:GetWidth() or 0) / 2) end
        end
    end
    return extent
end

function A.ChainBottom()
    local bottom = 0
    for _, item in ipairs(A.ShownNodes()) do
        local _, y = A.NodePosition(item.node)
        if y then bottom = math.max(bottom, -y + (item.node:GetHeight() or A.GRAPH.nodeHeight)) end
    end
    for _, b in ipairs(A.Boxes()) do
        local box = b.box
        if box:IsShown() then
            local _, y = A.NodePosition(box)
            if y then bottom = math.max(bottom, -y + (box:GetHeight() or 0)) end
        end
    end
    return bottom
end

function A.GraphTop()
    if graphHeader then return graphHeader end
    local h = A.ChainHeader()
    return h and LabelStack(h) + 8 or 0
end

function A.GraphViewWidth()
    local scroll = A.GraphScroll()
    return scroll and IsFrame(scroll.scrollframe) and scroll.scrollframe:GetWidth() or nil
end

function A.GraphViewHeight()
    local scroll = A.GraphScroll()
    return scroll and IsFrame(scroll.scrollframe) and scroll.scrollframe:GetHeight() or nil
end

---------------------------------------------------------------------------
-- List rows
---------------------------------------------------------------------------

function A.TreeParts(tree)
    tree = tree or A.Tree()
    if not tree then return nil end
    return {
        widget = tree, frame = tree.frame, treeframe = tree.treeframe, border = tree.border, dragger = tree.dragger,
        scrollbar = tree.scrollbar, buttons = type(tree.buttons) == "table" and tree.buttons or {},
    }
end

local function TreeStatus(tree)
    return type(tree) == "table" and (tree.status or tree.localstatus) or nil
end

function A.RowInfo(button)
    local line = type(button) == "table" and button.treeline or nil
    if type(line) ~= "table" then return nil end
    local node
    if type(line.tree) == "table" then
        for _, sibling in ipairs(line.tree) do
            if type(sibling) == "table" and sibling.value == line.value then
                node = sibling
                break
            end
        end
    end
    local status = TreeStatus(button.obj)
    local groups = status and status.groups
    local plain = tostring(line.text or "")
    plain = plain:gsub("|c%x%x%x%x%x%x%x%x", "")
    plain = plain:gsub("|r", "")
    local info = {
        level = tonumber(line.level) or 1,
        text = plain,
        selected = button.selected and true or false,
        id = line.value,
    }
    if line.hasChildren then
        info.section = true
        info.expanded = groups and groups[line.uniquevalue] and true or false
        if node and type(node.children) == "table" then
            local done = 0
            for _, child in ipairs(node.children) do
                if type(child) == "table" and child.done then done = done + 1 end
            end
            info.done, info.total = done, #node.children
        end
        return info
    end
    local name, levels = plain:match("^(.-)%s*(%(%d+%s*%-%s*%d+%))$")
    info.text, info.levels = name or plain, levels
    info.icon = node and node.sourceIcon or line.icon
    info.done = node and node.done and true or false
    info.dim = node and node.dim and true or false
    info.skipped = node and node.skipped and not node.done and true or false
    if A.TracksProgress(line.value) then info.progress = A.Progress(line.value) end
    return info
end

---------------------------------------------------------------------------
-- Status mapping
---------------------------------------------------------------------------

local NODE_COLORS = {
    { "done", 0.373, 0.729, 0.275 },
    { "ready", 0.851, 0.608, 0.0 },
    { "locked", 0.1, 0.1, 0.1 },
    { "key_open", 0.557, 0.055, 0.075 },
    { "key_done", 0.055, 0.306, 0.576 },
}

local LINE_LAYERS = { [2] = "done", [1] = "ready", [0] = "locked" }
local MARKER_TINTS = { dungeon = { 1, 0.5, 0.05 }, raid = { 0.9, 0.15, 0.12 } }
local MARKER_MIX = 0.15

function A.StepMarker(step)
    if type(step) ~= "table" then return nil end
    local fn = _G.Attune_StepMarker
    if type(fn) == "function" then
        local ok, marker = pcall(fn, step)
        if ok and MARKER_TINTS[marker] then return marker end
    end
    return MARKER_TINTS[step.MARKER] and step.MARKER or nil
end

local function Near(a, b)
    return type(a) == "number" and math.abs(a - b) <= TOLERANCE
end

local function NoteUnknown(kind, text)
    local key = kind .. " " .. text
    unknownStates[key] = (unknownStates[key] or 0) + 1
end

function A.UnknownStates()
    local list = {}
    for key, count in pairs(unknownStates) do list[#list + 1] = { key = key, count = count } end
    table.sort(list, function(x, y) return x.key < y.key end)
    return list
end

function A.NodeState(node, step)
    if not IsFrame(node) then return "unknown" end
    step = step or A.FindStep(A.CurrentAttune(), A.StepIdOfNode(node))
    if step and A.TypeKey(step) == "spacer" then return "spacer" end
    if type(node.GetBackdropColor) ~= "function" then return "unknown" end
    local r, g, b, a = node:GetBackdropColor()
    if type(r) ~= "number" then
        NoteUnknown("card", "no colour")
        return "unknown"
    end
    if type(a) == "number" and a < 0.01 then return "spacer" end
    local function Match(cr, cg, cb)
        for _, entry in ipairs(NODE_COLORS) do
            if Near(cr, entry[2]) and Near(cg, entry[3]) and Near(cb, entry[4]) then return entry[1] end
        end
    end
    local state = Match(r, g, b)
    local tint = not state and MARKER_TINTS[A.StepMarker(step)]
    if tint then
        local keep = 1 - MARKER_MIX
        state = Match((r - tint[1] * MARKER_MIX) / keep, (g - tint[2] * MARKER_MIX) / keep,
            (b - tint[3] * MARKER_MIX) / keep)
    end
    if not state then
        NoteUnknown("card", ("%.3f %.3f %.3f %.2f"):format(r, g, b, a or 1))
        return "unknown"
    end
    if step and not A.TracksProgress(step.ID_ATTUNE) then return "other_class" end
    return state
end

function A.LineState(line)
    if not IsFrame(line) or type(line.GetDrawLayer) ~= "function" then return "unknown" end
    local layer, sublevel = line:GetDrawLayer()
    local state = layer == "ARTWORK" and LINE_LAYERS[sublevel] or nil
    if state then return state end
    NoteUnknown("line", ("%s %s"):format(tostring(layer), tostring(sublevel)))
    return "unknown"
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

function A.ToggleWindow()
    local handler = _G.Attune_SlashCommandHandler
    if type(handler) ~= "function" then return false end
    handler("")
    return true
end

function A.IsWindowShown()
    local frame = A.MainFrame()
    return frame ~= nil and frame:IsShown()
end

function A.SelectAttune(id)
    if id == nil then return false, "not_in_list" end
    id = tostring(id)
    if not A.IsWindowShown() then A.ToggleWindow() end
    if not A.IsWindowShown() then return false, "no_window" end
    if not A.Tree() and type(_G.Attune_ToggleView) == "function" then _G.Attune_ToggleView() end
    local tree = A.Tree()
    if not tree or type(tree.SelectByPath) ~= "function" then return false, "no_list" end
    local pathFor = _G.Attune_PathForAttune
    local path = type(pathFor) == "function" and pathFor(id) or nil
    if type(path) ~= "string" then return false, "not_in_list" end
    tree:SelectByPath(strsplit("\001", path))
    return true
end

function A.ApplyZoom(zoom)
    if type(zoom) ~= "number" then return nil end
    zoom = math.max(ZOOM_MIN, math.min(ZOOM_MAX, zoom))
    local db = DB()
    if zoom >= ATTUNE_ZOOM_MIN - 0.0001 and zoom <= ATTUNE_ZOOM_MAX then
        local apply = _G.Attune_ApplyGraphZoom
        if type(apply) == "function" then
            apply(zoom)
            return zoom
        end
        if not db then return nil end
    end
    if not db then return nil end
    db.zoom = zoom
    local rootFrame, limits = A.GraphRoot(), _G.Attune_UpdateGraphPanLimits
    if rootFrame and A.GraphScroll() then
        if type(limits) == "function" then
            rootFrame:SetScale(zoom)
            limits()
        else
            local selectFn, current = _G.Attune_Select, A.CurrentAttune()
            if type(selectFn) == "function" and current then selectFn(current, true) end
        end
    end
    return zoom
end

function A.AttuneZoomMax()
    return ATTUNE_ZOOM_MAX
end

function A.ZoomRange()
    return ZOOM_MIN, ZOOM_MAX
end

---------------------------------------------------------------------------
-- Search: data source, statuses, bringing a card into view
---------------------------------------------------------------------------

function A.HiddenGroupsKey(db)
    local hidden = type(db) == "table" and db.hiddenGroups
    if type(hidden) ~= "table" then return "" end
    local keys = {}
    for key, off in pairs(hidden) do
        if off then keys[#keys + 1] = tostring(key) end
    end
    table.sort(keys)
    return table.concat(keys, ",")
end

function A.IndexKey()
    local db = DB() or {}
    return table.concat({
        tostring(A.Version()), tostring(type(GetLocale) == "function" and GetLocale() or ""),
        db.showAllClassQuests and "c1" or "c0", db.showDeprecatedAttunes and "d1" or "d0",
        tostring(A.PlayerClass()), tostring(A.PlayerFaction()),
        db.deadminesAsDM and "m1" or "m0", A.HiddenGroupsKey(db),
    }, "|")
end

local SEARCH_KIND = {
    quest = "quest", pickup = "quest", turnin = "quest", item = "item", kill = "npc", interact = "npc",
    click = "other", level = "other", rep = "other", attune = "other",
}

function A.SearchKind(step)
    return SEARCH_KIND[A.TypeKey(step)]
end

function A.SearchName(step)
    if type(step) ~= "table" then return nil end
    local key = A.TypeKey(step)
    if key == "quest" or key == "pickup" or key == "turnin" or key == "item" or key == "kill" or key == "interact" then
        return A.StepName(step)
    end
    local text = step.STEP
    if type(text) ~= "string" or text == "" then return nil end
    return Lang(text) or text
end

function A.SearchIds(step)
    local kind = A.SearchKind(step)
    local ids = {}
    if kind == "other" or kind == nil or step.ID_WOWHEAD == nil then return ids end
    for part in tostring(step.ID_WOWHEAD):gmatch("%d+") do ids[#ids + 1] = part end
    return ids
end

function A.SearchSource()
    local list = {}
    for _, a in pairs(A.Attunes()) do
        if A.IsVisibleInList(a) then
            local steps = {}
            for _, step in ipairs(A.StepsOf(a.ID)) do
                if A.SearchKind(step) and A.IsStepVisible(step) then steps[#steps + 1] = step end
            end
            list[#list + 1] = { attune = a, steps = steps }
        end
    end
    table.sort(list, function(x, y)
        return (tonumber(x.attune.ID) or 0) < (tonumber(y.attune.ID) or 0)
    end)
    return list
end

function A.AttuneLevel(a)
    local first = type(a) == "table" and tostring(a.LEVELS or ""):match("%d+")
    return tonumber(first) or 999
end

function A.AttuneStatus(id)
    if not A.TracksProgress(id) then return "open" end
    local progress = A.Progress(id)
    if progress == nil or progress <= 0 then return "open" end
    if progress >= 100 then return "done" end
    return "active"
end

function A.StepStatus(attuneId, step)
    if type(step) ~= "table" then return "open" end
    if A.IsStepDone(attuneId, step.ID) then return "done" end
    if A.SearchKind(step) == "quest" then
        for _, id in ipairs(A.SearchIds(step)) do
            if A.IsQuestActive(id) then return "active" end
        end
    end
    return "open"
end

function A.RevealNode(stepId)
    local node = A.Node(stepId)
    if not node then return nil end
    local _, y = A.NodePosition(node)
    if not y then return node end
    local _, view = A.GraphScrollState()
    local middle = A.GraphTop() + (-y + (node:GetHeight() or A.GRAPH.nodeHeight) / 2) * A.Zoom()
    A.ScrollGraphTo(middle - (view or 0) / 2)
    return node
end

function A.NodeSide(node)
    local scroll = A.GraphScroll()
    local view = scroll and scroll.scrollframe
    if not IsFrame(view) or not IsFrame(node) then return nil end
    local nl, nr, vl, vr = node:GetLeft(), node:GetRight(), view:GetLeft(), view:GetRight()
    if not (nl and nr and vl and vr) then return nil end
    local nScale, vScale = node:GetEffectiveScale() or 1, view:GetEffectiveScale() or 1
    nl, nr, vl, vr = nl * nScale, nr * nScale, vl * vScale, vr * vScale
    if nr <= vl then return "left" end
    if nl >= vr then return "right" end
    return nil
end

---------------------------------------------------------------------------
-- Quest details, reward window, results table
---------------------------------------------------------------------------

function A.DetailParts()
    local panel = A.QuestDetail()
    if not panel or type(panel.title) ~= "table" or not IsFrame(panel.map) then return nil end
    local close
    for _, child in ipairs({ panel:GetChildren() }) do
        if child:GetObjectType() == "Button" then
            close = child
            break
        end
    end
    local zoomButtons = {}
    for _, child in ipairs({ panel.map:GetChildren() }) do
        if child:GetObjectType() == "Button" then
            local text = child:GetText()
            zoomButtons[#zoomButtons + 1] = { button = child, kind = text == "+" and "plus" or "minus" }
        end
    end
    return {
        panel = panel, title = panel.title, subtitle = panel.subtitle, close = close, scroll = panel.rewardScroll,
        child = panel.rewardChild, xp = panel.xpText, empty = panel.empty, separator = panel.separator, map = panel.map,
        giver = panel.giver, rows = type(panel.rows) == "table" and panel.rows or {},
        headers = type(panel.headers) == "table" and panel.headers or {}, zoomButtons = zoomButtons,
    }
end

function A.RewardParts()
    local frame = A.RewardFrame()
    if not frame then return nil end
    local close
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:GetObjectType() == "Button" and child ~= frame.urlBtn then
            close = child
            break
        end
    end
    return {
        frame = frame, title = frame.title, link = frame.urlBtn, empty = frame.empty, scroll = frame.scroll,
        content = frame.content, rows = type(frame.rows) == "table" and frame.rows or {},
        headers = type(frame.headers) == "table" and frame.headers or {}, chrome = frame.bronze, close = close,
    }
end

function A.ResultRowHeight()
    local height = _G.Attune_ResultRowHeight
    if type(height) == "function" then
        local ok, value = pcall(height)
        if ok and type(value) == "number" then return value end
    end
    return 26
end

function A.ResultParts()
    local holder = _G.attunelocal_resultHolder
    if not IsFrame(holder) then return nil end
    return {
        holder = holder, headerBg = holder.headerBg, nameShade = holder.nameShade, divider = holder.divider,
        headerLine = holder.headerLine, vbar = holder.vbar, hbar = holder.hbar, nameContent = holder.nameContent,
        bodyContent = holder.bodyContent, headerContent = holder.headerContent, nameHead = holder.nameHead,
    }
end

local function MountedWidget(content)
    if not IsFrame(content) then return nil end
    local found
    for _, child in ipairs({ content:GetChildren() }) do
        local widget = child.obj
        if type(widget) == "table" and widget.frame == child and child:IsShown()
            and type(widget.children) == "table" then
            found = widget
        end
    end
    return found
end

function A.ResultTable()
    local p = A.ResultParts()
    if not p then return {} end
    return {
        heads = MountedWidget(p.nameHead), header = MountedWidget(p.headerContent),
        names = MountedWidget(p.nameContent), body = MountedWidget(p.bodyContent),
    }
end

function A.EachLabel(container, fn)
    if type(container) ~= "table" or type(container.children) ~= "table" then return end
    for _, child in ipairs(container.children) do
        if type(child) == "table" then
            if (child.type == "Label" or child.type == "InteractiveLabel") and type(child.label) == "table" then
                fn(child)
            elseif type(child.children) == "table" then
                A.EachLabel(child, fn)
            end
        end
    end
end

function A.ResultControls()
    local controls = { radios = {} }
    local group = A.ResultsGroup()
    for _, child in ipairs(group and type(group.children) == "table" and group.children or {}) do
        if type(child) == "table" and child.type == "SimpleGroup" then
            for _, widget in ipairs(type(child.children) == "table" and child.children or {}) do
                if type(widget) == "table" then
                    if widget.type == "CheckBox" then
                        controls.radios[#controls.radios + 1] = widget
                    elseif widget.type == "Slider" then
                        controls.slider = widget
                    elseif widget.type == "Label" and not controls.title then
                        controls.title = widget
                    end
                end
            end
        end
    end
    return controls
end
