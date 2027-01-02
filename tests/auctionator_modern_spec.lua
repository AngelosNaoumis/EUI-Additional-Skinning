-- Auctionator on the modern auction house: unified backdrop, bottom-tab focus,
-- result headers and rows, money inputs, labels and warm idempotence.
local timers, modules, events, created = {}, {}, {}, 0
local enabled, combat = true, false
local ns = {
    IsEnabled = function() return enabled end,
}
dofile('tests/core_stub.lua')(ns) -- Core's helpers, which the real TOC loads first
function ns.RegisterModule(id, _, available, install) modules[id] = {available = available, install = install} end
function ns.DefineSkin(_, factory) factory() end -- Core runs it once the target loads
C_Timer = {After = function(_, fn) timers[#timers + 1] = fn end}
InCombatLockdown = function() return combat end
geterrorhandler = function() return function(e) error(e) end end
NORMAL_FONT_COLOR = {GetRGB = function() return 1, 0.82, 0 end}
PixelUtil = {GetPixelToUIUnitFactor = function() return 0.5 end} -- one screen pixel at scale 1
hooksecurefunc = function(obj, key, callback)
    local original = obj[key]
    obj[key] = function(...)
        local result = table.pack(original(...)); callback(...); return table.unpack(result, 1, result.n)
    end
end
local function flush()
    local rounds = 0
    while #timers > 0 do
        local batch = timers; timers = {}; for _, fn in ipairs(batch) do fn() end
        rounds = rounds + 1; assert(rounds < 20, 'refresh loop')
    end
end
local function anchors(o)
    function o:ClearAllPoints() self.points = {} end
    function o:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = {...} end
    function o:GetNumPoints() return #(self.points or {}) end
    function o:GetPoint(i) return table.unpack(self.points[i]) end
    function o:SetAllPoints(rel) self.all = rel or true end
end
local function texture(layer, w, h)
    created = created + 1
    local t = {kind = 'Texture', layer = layer, alpha = 1, w = w or 16, h = h or 16, masks = {}}
    anchors(t)
    function t:GetObjectType() return self.kind end
    function t:GetDrawLayer() return self.layer end
    function t:GetTexture() return self.path end
    function t:SetTexture(p) self.path = p end
    function t:GetAtlas() return self.atlas end
    function t:SetAtlas(a) self.atlas = a end
    function t:SetColorTexture(...) self.color = {...} end
    function t:SetVertexColor(...) self.vertex = {...} end
    function t:GetVertexColor() return table.unpack(self.vertex or {1, 1, 1, 1}) end
    function t:SetDesaturated(v) self.desaturated = v end
    function t:SetAlpha(a) self.alpha = a end
    function t:GetAlpha() return self.alpha end
    function t:GetSize() return self.w, self.h end
    function t:SetSize(w, h) self.w, self.h = w, h end
    function t:GetHeight() return self.h end
    function t:SetHeight(h) self.h = h end
    function t:SetWidth(w) self.w = w end
    function t:SetShown(v) self.shown = v end
    function t:Hide() self.shown = false end
    function t:SetTexCoord(...) self.crop = {...} end
    function t:GetNumMaskTextures() return #self.masks end
    function t:GetMaskTexture(i) return self.masks[i] end
    function t:AddMaskTexture(m) self.masks[#self.masks + 1] = m end
    function t:RemoveMaskTexture(m) for i, v in ipairs(self.masks) do if v == m then table.remove(self.masks, i) end end end
    return t
end
local function fontString(text, r, g, b)
    local fs = {text = text, color = {r or 1, g or 1, b or 1}}
    function fs:GetObjectType() return 'FontString' end
    function fs:GetAlpha() return self.alpha or 1 end
    function fs:SetAlpha(value) self.alpha = value end
    function fs:GetText() return self.text end
    function fs:GetTextColor() return table.unpack(self.color) end
    function fs:SetTextColor(...) self.color = {...} end
    return fs
end
local function frame(kind, parent, name)
    created = created + 1
    local f = {kind = kind or 'Frame', children = {}, regions = {}, scripts = {}, shown = true, alpha = 1, w = 100, h = 24, name = name}
    anchors(f)
    function f:GetObjectType() return self.kind end
    function f:GetName() return self.name end
    function f:IsForbidden() return false end
    function f:IsProtected() return false end
    function f:GetParent() return self.parent end
    function f:GetChildren() return table.unpack(self.children) end
    function f:GetRegions() return table.unpack(self.regions) end
    function f:GetNumChildren() return #self.children end
    function f:GetNumRegions() return #self.regions end
    function f:GetFrameLevel() return 4 end
    function f:SetFrameLevel(v) self.level = v end
    function f:GetEffectiveScale() return 1 end
    function f:GetHeight() return self.h end
    function f:SetHeight(h) self.h = h end
    function f:GetWidth() return self.w end
    function f:SetWidth(w) self.w = w end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetAlpha() return self.alpha end
    function f:IsShown() return self.shown end
    function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function f:SetHitRectInsets(...) self.hit = {...} end
    function f:HookScript(key, fn) local old = self.scripts[key]; self.scripts[key] = function(...) if old then old(...) end; fn(...) end end
    function f:SetScript(key, fn) self.scripts[key] = fn end
    function f:RegisterEvent(e) self.events = self.events or {}; self.events[e] = true end
    function f:CreateTexture(_, layer)
        local t = texture(layer); self.regions[#self.regions + 1] = t; return t
    end
    function f:GetFontString() return self.label end
    function f:GetNormalTexture() return self.normal end
    function f:SetJustifyH(v) self.justifyH = v end
    function f:SetJustifyV(v) self.justifyV = v end
    function f:SetTextInsets(...) self.insets = {...} end
    function f:GetID() return self.id end
    function f:GetLeft() return self.l end
    function f:GetRight() return self.r end
    function f:GetTop() return self.t end
    function f:GetBottom() return self.b end
    if parent then f.parent = parent; parent.children[#parent.children + 1] = f end
    return f
end
CreateFrame = function(kind, name, parent)
    local f = frame(kind, parent, name)
    if name then _G[name] = f end
    if not parent then events[#events + 1] = f end
    return f
end
local S = {apiVersion = 4}
function S.Shell(f) f.shell = true end
function S.Panel(f, opts) f.panel = true; f.panelOptions = opts end
function S.Inset(f) f.inset = true end
function S.Tab(f, opts)
    if not f.tab and f.Text then
        f.copy = fontString(f.Text:GetText())
        table.insert(f.regions, f.copy)
    end
    if not f.tab then f.plate = f:CreateTexture(nil, 'BACKGROUND') end
    f.tab = true; if opts and opts.darkActive then f.darkActive = true end
end
local hostData = {}
function S.SetTabSelection(f, v)
    f.selected = v
    if hostData[f] and hostData[f].underline then hostData[f].selOverride = v end
end
function S.EditBox(f, opts) f.input = (f.input or 0) + 1; f.soft = f.soft or (opts and opts.noBorder) end
function S.Button(f) f.button = true end
function S.ItemButton(f) f.nativeItemButton = true end
assert(loadfile('EUIAdditionalSkinning/Engine/EUI.lua'))('EUIAdditionalSkinning', ns)
function ns.EUI.KnownFrameData(f) return hostData[f] end
function S.SortHeaderBar(list)
    list.nativeHeaderCalls = (list.nativeHeaderCalls or 0) + 1
    local data = hostData[list]
    if not data then
        data = {strip = list:CreateTexture(nil, 'BACKGROUND')}
        hostData[list] = data
    end
    data.strip:SetAlpha(1)
    for _, column in ipairs(list.HeaderContainer.children) do
        column.nativeHeader = true
        if not hostData[column] then
            hostData[column] = {hover = column:CreateTexture(nil, 'HIGHLIGHT')}
        end
    end
end
function S.ScrollBar(f) f.scroll = true end
function S.SquareIcon(icon, owner) icon.square = (icon.square or 0) + 1; icon.owner = owner end
function S.White(fs) fs.color = {1, 1, 1} end
function S.GetAccentColor() return 0.1, 0.8, 0.6 end
function S.Dropdown(f) f.dropdown = true end
for _, key in ipairs({'Font', 'FadeNineSlice', 'CloseButton', 'Checkbox', 'StateButtonLabel', 'PageButton'}) do S[key] = function() end end
assert(loadfile('EUIAdditionalSkinning/Engine/Palette.lua'))('EUIAdditionalSkinning', ns)
for _, file in ipairs({'Palette', 'FrameWalk', 'Art', 'Controls'}) do
    assert(loadfile('EUIAdditionalSkinning/Engine/' .. file .. '.lua'))('EUIAdditionalSkinning', ns)
end
assert(loadfile('EUIAdditionalSkinning/Engine/Skin.lua'))('EUIAdditionalSkinning', ns)
assert(loadfile('EUIAdditionalSkinning/Skins/Auctionator.lua'))('EUIAdditionalSkinning', ns)

-- Blizzard's modern host with its tab row and EUI's zone-seam host.
AuctionHouseFrame = frame()
local host = AuctionHouseFrame
local nativeNames = {'AuctionHouseFrameBuyTab', 'AuctionHouseFrameSellTab', 'AuctionHouseFrameAuctionsTab'}
host.Tabs = {}
local function PaintNativeMode(mode)
    for index, tab in ipairs(host.Tabs) do
        tab.selected = index == mode
        hostData[tab].selOverride = tab.selected
    end
end
for index, name in ipairs(nativeNames) do
    local tab = frame('Button', host)
    host.Tabs[index], _G[name] = tab, tab
    hostData[tab] = {underline = true}
end
host.SetDisplayMode = function(self, mode)
    self.mode = mode
    if mode ~= nil then C_Timer.After(0, function() PaintNativeMode(mode) end) end
end
host.mode = 3
PaintNativeMode(host.mode)
local zone = frame('Frame', host)
zone.alpha = 0.8
zone.regions = {texture('ARTWORK', 900, 1), texture('ARTWORK', 900, 1)}
frame('Frame', zone); frame('Frame', zone)
hostData[host] = {zoneHost = zone}
local unrelatedZone = frame('Frame', host)
-- Auctionator's panels, tabs and controls.
Auctionator = {Tabs = {State = {knownTabs = {{name = 'Shopping', tabFrameName = 'AuctionatorShoppingFrame'},
    {name = 'Selling', tabFrameName = 'AuctionatorSellingFrame'},
    {name = 'Cancelling', tabFrameName = 'AuctionatorCancellingFrame'},
    {name = 'Info', tabFrameName = 'AuctionatorInfoFrame'}}}}}
AuctionatorSellingFrame = frame('Frame', host); local selling = AuctionatorSellingFrame
AuctionatorShoppingFrame = frame('Frame', host); local shopping = AuctionatorShoppingFrame
-- Cancelling's refresh: icon set by file ID (no name to match), Auctionator's own button art.
AuctionatorCancellingFrame = frame('Frame', host); AuctionatorCancellingFrame.shown = false
local cancelRefresh = frame('Button', AuctionatorCancellingFrame)
cancelRefresh.Icon = cancelRefresh:CreateTexture(nil, 'ARTWORK'); cancelRefresh.Icon:SetTexture(1121272)
cancelRefresh.normal = cancelRefresh:CreateTexture(nil, 'BACKGROUND')
-- An icon-only button elsewhere is not a refresh button.
local listIcon = frame('Button', shopping); listIcon.Icon = listIcon:CreateTexture(nil, 'ARTWORK')
AuctionatorInfoFrame = frame('Frame', host)
AuctionatorAHTabsContainer = {Tabs = {}}
for _, view in ipairs({shopping, selling, AuctionatorCancellingFrame, AuctionatorInfoFrame}) do
    local tab = frame('Button'); tab.frameRef = view; view.shown = false
    table.insert(AuctionatorAHTabsContainer.Tabs, tab)
end
local shoppingTab, sellingTab = table.unpack(AuctionatorAHTabsContainer.Tabs)
selling.BagInset = frame('Frame', selling); selling.HistoricalPriceInset = frame('Frame', selling)
local spinner = selling.HistoricalPriceInset:CreateTexture(nil, 'OVERLAY')
local sale = frame('Frame', selling); selling.SaleItemFrame = sale
sale.regions = {fontString('Quantity'), fontString('24'), fontString('Deposit:', 1, 0.82, 0)}
sale.Quantity = frame('EditBox', sale)
local price = frame('Frame', sale); price.MoneyInput = frame('Frame', price); local moneyInput = price.MoneyInput
for _, key in ipairs({'GoldBox', 'SilverBox', 'CopperBox'}) do
    local box = frame('EditBox', moneyInput); moneyInput[key] = box
    box.regions = {texture('BACKGROUND', 8, 20), texture('ARTWORK', 13, 13)}
end
local post = frame('Button', sale); post.label = fontString('Post')
moneyInput.CopperBox.l, moneyInput.CopperBox.r, moneyInput.CopperBox.t, moneyInput.CopperBox.b = 490, 546, 400, 360
post.l, post.t, post.b = 546, 400, 360
local refreshButton = frame('Button', sale); refreshButton.Icon = refreshButton:CreateTexture(nil, 'ARTWORK')
refreshButton.Icon:SetAtlas('UI-RefreshButton')
local bag = frame('Button', selling); bag.Icon = bag:CreateTexture(nil, 'ARTWORK'); bag.IconBorder = bag:CreateTexture(nil, 'OVERLAY')
bag.IconBorder:SetVertexColor(0.12, 1, 0, 1); bag.Icon:AddMaskTexture({})
local plain = frame('Button', selling); plain.Icon = plain:CreateTexture(nil, 'ARTWORK'); plain.IconBorder = plain:CreateTexture(nil, 'OVERLAY')
plain.IconBorder:SetVertexColor(1, 1, 1, 1)
local nativeSlot = frame('Button', selling)
nativeSlot.Icon = nativeSlot:CreateTexture(nil, 'ARTWORK')
nativeSlot.IconBorder = nativeSlot:CreateTexture(nil, 'OVERLAY')
function nativeSlot:SetItemButtonTexture() end
function nativeSlot:SetItemButtonQuality() end
local listing = frame('Frame', selling); listing.HeaderContainer = frame('Frame', listing)
listing.l, listing.r, listing.HeaderContainer.l, listing.HeaderContainer.r = 100, 600, 86, 600
local prices = frame('Frame', selling); prices:SetPoint('BOTTOMLEFT', selling, 'BOTTOMLEFT', 20, 0)
for index, key in ipairs({'CurrentPricesTab', 'PriceHistoryTab', 'YourHistoryTab'}) do
    prices[key] = frame('Button', prices); prices[key].id = index
    prices[key].Text = fontString(key)
    table.insert(prices[key].regions, prices[key].Text)
end
prices.selectedTab = 1; prices.CurrentPricesTab.l = 105
local column = frame('Button', listing.HeaderContainer); column.label = fontString('Buyout Price', 1, 0.82, 0)
column.Middle = column:CreateTexture(nil, 'BACKGROUND')
listing.ScrollArea = frame('Frame', listing); local box = frame('Frame', listing.ScrollArea); listing.ScrollArea.ScrollBox = box
listing.ScrollArea.l, listing.ScrollArea.r = 95, 640; selling.CurrentPricesListing = listing
-- An option widget: dropdown with its own arrow button, and a field reset button.
local widget = frame('Frame', sale); widget.DropDown = frame('Button', widget)
local arrow = frame('Button', widget.DropDown); arrow:CreateTexture(nil, 'ARTWORK')
widget.ResetButton = frame('Button', widget); widget.ResetButton:CreateTexture(nil, 'BACKGROUND')
widget.ResetButton.texture = widget.ResetButton:CreateTexture(nil, 'ARTWORK')
widget.ResetButton.texture.SetDrawLayer = function(self, layer) self.layer = layer end
-- A regular full-width list and a short header on the same kind of scroll area.
local function StandardListing(height)
    local f = frame('Frame', selling)
    f.l, f.r = 160, 360
    f.HeaderContainer = frame('Frame', f)
    f.HeaderContainer.h = height
    f.ScrollArea = frame('Frame', f)
    f.ScrollArea.l, f.ScrollArea.r = 160, 360
    f.ScrollArea:SetPoint('BOTTOMRIGHT', f, 'BOTTOMRIGHT', 0, 0)
    f.ScrollArea:SetPoint('TOPLEFT', f, 'TOPLEFT', 0, -height)
    local button = frame('Button', f.HeaderContainer)
    button.label = fontString('Price')
    return f, button
end
local standard, standardColumn = StandardListing(26)
local compact = StandardListing(18)
local pool = {}
box.ForEachFrame = function(_, fn) for _, row in ipairs(pool) do fn(row) end end
box.Update = function() end
local function row()
    local r = frame('Button', box); r.cells = {}
    r.NormalTexture = r:CreateTexture(nil, 'BACKGROUND'); r.HighlightTexture = r:CreateTexture(nil, 'HIGHLIGHT')
    local cell = frame('Frame', r); cell.Icon = cell:CreateTexture(nil, 'ARTWORK'); r.cells[1] = cell
    pool[#pool + 1] = r; return r
end
local first = row()
shopping.ListsContainer = frame('Frame', shopping); shopping.ListsContainer.w = 326
for _, key in ipairs({'NewListButton', 'ImportButton', 'ExportButton'}) do shopping[key] = frame('Button', shopping) end
shopping.ExportButton:SetPoint('LEFT', shopping.ImportButton, 'RIGHT', 0, 0)
shopping.ShoppingResultsInset = frame('Frame', shopping)
-- Extended Search Options popup, with its form on an inset.
AuctionatorShoppingTabItemFrame = frame('Frame', host); AuctionatorShoppingTabItemFrame.Inset = frame('Frame', AuctionatorShoppingTabItemFrame)
shopping.SearchOptions = frame('Frame', shopping); shopping.SearchOptions:SetPoint('TOPLEFT', shopping, 'TOPLEFT', 0, -10)
shopping.SearchOptions.SearchString = frame('EditBox', shopping.SearchOptions); shopping.SearchOptions.SearchString.b = 60
shopping.ContainerTabs = frame('Frame', shopping)
shopping.ContainerTabs.ListsTab = frame('Button', shopping.ContainerTabs); shopping.ContainerTabs.ListsTab.t = 58
shopping.ContainerTabs.RecentsTab = frame('Button', shopping.ContainerTabs)
local recent = shopping.ContainerTabs.RecentsTab
recent.Text = fontString('Recent Searches')
table.insert(recent.regions, recent.Text)
-- No replacement is drawn for this one: its only label must stay visible.
local lists = shopping.ContainerTabs.ListsTab
lists.label = fontString('Shopping Lists')
table.insert(lists.regions, lists.label)

AuctionatorShoppingTabFrameMixin = {OnLoad = function() end}
modules.Auctionator.install(S, modules.Auctionator); flush()
-- Auctionator tabs align with the host row. At first the native Auctions tab owns selection.
assert(shoppingTab.tab and sellingTab.tab and shoppingTab.h == 22)
assert(shoppingTab.points[1][2] == host.Tabs[3] and shoppingTab.points[1][4] == 0.5)
assert(sellingTab.points[1][2] == shoppingTab and shoppingTab.hit[1] == 0)
assert(shoppingTab.selected == false and host.Tabs[3].selected and zone.alpha == 0.8)
local addedTabs = AuctionatorAHTabsContainer.Tabs
local function View(active)
    for _, tab in ipairs(addedTabs) do
        local panel = tab.frameRef
        local shown = tab == active
        if panel.shown ~= shown then
            panel.shown = shown
            panel.scripts[shown and 'OnShow' or 'OnHide'](panel)
        end
    end
end
-- The native pack skips selection when there is no native display mode. Every add-on
-- tab must clear that stale highlight, even when a switch only fires view show/hide.
host:SetDisplayMode(nil)
for _, active in ipairs(addedTabs) do
    View(active); flush()
    for _, tab in ipairs(addedTabs) do assert(tab.selected == (tab == active)) end
    for _, tab in ipairs(host.Tabs) do assert(not tab.selected, 'stale native tab selection') end
    assert(host.mode == nil and zone.alpha == 0 and unrelatedZone.alpha == 1, 'wrong chrome for Auctionator view')
end
-- Host hide restores its own divider even if the add-on view remains shown.
host.shown = false; host.scripts.OnHide(host); flush()
assert(zone.alpha == 0.8 and not addedTabs[4].selected)
host.shown = true; host.scripts.OnShow(host); flush()
assert(zone.alpha == 0 and addedTabs[4].selected)
View(nil); host:SetDisplayMode(1); flush()
assert(host.Tabs[1].selected and not host.Tabs[3].selected and zone.alpha == 0.8)
assert(not sellingTab.selected and not addedTabs[4].selected and not unrelatedZone.tab, 'native tab return lost focus')
-- Tab panels and inset art recede into the same background, while working content stays visible.
assert(not selling.shell and not shopping.shell and not AuctionatorInfoFrame.shell)
assert(selling.HistoricalPriceInset.inset and #selling.HistoricalPriceInset.children == 0 and spinner.alpha == 1)
local area = listing.ScrollArea
assert(area.inset and #area.children == 1 and area.children[1] == box, 'a separate results background was created')
-- Option widgets: dropdown skinned and its arrow button cleared; reset icon kept above the block.
assert(widget.DropDown.dropdown and arrow.regions[1].alpha == 0)
local resetPlate = widget.ResetButton.regions[1] ~= widget.ResetButton.texture and widget.ResetButton.regions[1]
assert(not widget.ResetButton.button and widget.ResetButton.texture.layer == 'OVERLAY' and widget.ResetButton.texture.alpha == 1)
assert(resetPlate and resetPlate.alpha == 0, 'reset button kept its plate')
assert(selling.BagInset.inset and #selling.BagInset.children == 0 and shopping.ShoppingResultsInset.inset)
-- Header row: strip spans the table's row area (95..640 against a 86..600 header row).
local strip = listing.HeaderContainer.regions[1]
assert(strip.points[1][4] == 9 and strip.points[2][4] == 40 and strip.color[4] == 0.5)
-- Its colour is the palette's strip shade of the panel (0.4 of the default 0.06 panel).
assert(math.abs(strip.color[1] - 0.024) < 1e-6 and math.abs(strip.color[3] - 0.024) < 1e-6,
    'header strip is not the palette strip shade')
assert(column.Middle.alpha == 0 and not column.button and column.label.color[2] == 1)
assert(not listing.nativeHeaderCalls and not compact.nativeHeaderCalls and #compact.HeaderContainer.regions == 1,
    'an offset or short header used the fixed-size native strip')
assert(not standardColumn.button and not standard.nativeHeaderCalls,
    'a header visited before layout received generic button styling or an unanchored strip')
standard.HeaderContainer.l = 160
selling.shown = true
modules.Auctionator.refresh(); flush()
assert(standard.nativeHeaderCalls == 1 and standardColumn.nativeHeader and not standardColumn.button
    and #standard.HeaderContainer.regions == 0, 'standard header did not use only the public primitive')
modules.Auctionator.refresh(); flush()
assert(standard.nativeHeaderCalls == 1, 'a warm pass repainted the native header')
local lateColumn = frame('Button', standard.HeaderContainer); lateColumn.label = fontString('Quantity')
modules.Auctionator.refresh(); flush()
assert(standard.nativeHeaderCalls == 2 and lateColumn.nativeHeader and not lateColumn.button,
    'late sort column missed the native header style')
standard.r, standard.ScrollArea.r = 400, 400
modules.Auctionator.refresh(); flush()
assert(standard.nativeHeaderCalls == 3, 'a resized list did not re-anchor its native header')
local standardHeader = standard.HeaderContainer
standardHeader.h = 18
standardHeader.scripts.OnSizeChanged(standardHeader)
flush()
local fitted = standardHeader.regions[1]
assert(fitted.alpha == 1 and hostData[standard].strip.alpha == 0
    and hostData[standardColumn].hover.alpha == 0, 'shortening the header left native chrome visible')
standardHeader.h = 26
standardHeader.scripts.OnSizeChanged(standardHeader)
flush()
assert(standard.nativeHeaderCalls == 4 and fitted.alpha == 0
    and hostData[standard].strip.alpha == 1 and hostData[standardColumn].hover.alpha == 1,
    'restoring the header height did not restore native chrome')
standard.ScrollArea:ClearAllPoints()
standard.ScrollArea:SetPoint('TOPLEFT', standard, 'TOPLEFT', 4, -26)
standard.ScrollArea:SetPoint('BOTTOMRIGHT', standard, 'BOTTOMRIGHT', 0, 0)
standard.ScrollArea.scripts.OnSizeChanged(standard.ScrollArea)
flush()
assert(fitted.alpha == 1 and hostData[standard].strip.alpha == 0
    and #standardHeader.regions == 1, 'offset layout did not reuse the fitted strip')
selling.shown = false
-- Rows: Blizzard art faded, white washes, square cell icons; pooled rows on Update.
assert(first.NormalTexture.alpha == 0 and first.HighlightTexture.color[4] == 0.1 and first.cells[1].Icon.square == 1)
local second = row(); box:Update()
assert(second.HighlightTexture.color[4] == 0.1 and second.cells[1].Icon.square == 1)
-- Money: coins kept, boxes slimmer, copper narrower; quantity centered; labels gold.
local gold = moneyInput.GoldBox
assert(gold.regions[2].alpha == 1 and gold.h == 19 and moneyInput.CopperBox.w == 96, 'copper still touches Post')
assert(moneyInput.GoldBox.w == 100, 'boxes without a flush neighbour were narrowed')
assert(sale.Quantity.justifyH == 'CENTER' and sale.Quantity.insets[1] == 0)
assert(sale.regions[1].color[2] == 0.82 and sale.regions[2].color[2] == 1)
-- Refresh: white house glyph, original art faded.
local cancelGlyph = cancelRefresh.regions[#cancelRefresh.regions]
assert(cancelGlyph.atlas == 'UI-RefreshButton' and cancelGlyph.desaturated, 'panel refresh by file ID not glyphed')
assert(cancelRefresh.Icon.alpha == 0 and cancelRefresh.normal.alpha == 0, 'panel refresh kept its button art')
assert(listIcon.Icon.alpha ~= 0 and listIcon.regions[#listIcon.regions] == listIcon.Icon, 'non-refresh icon button glyphed')
assert(refreshButton.Icon.alpha == 0 and refreshButton.regions[2].atlas == 'UI-RefreshButton' and refreshButton.regions[2].desaturated)
-- Bag icons: unmasked, inset, re-squared when the pooled button refills.
assert(nativeSlot.nativeItemButton and not nativeSlot.euiQualityTop and not nativeSlot.button,
    'stock item slot did not use just the public item button primitive')
assert(#bag.Icon.masks == 0 and bag.Icon.points[1][2] == 2 and bag.euiQualityTop.alpha == 1 and plain.euiQualityTop.alpha == 0)
bag.Icon:AddMaskTexture({}); bag.Icon:SetAllPoints(bag); bag.Icon:SetTexture('next-item')
assert(#bag.Icon.masks == 0 and bag.Icon.points[1][2] == 2 and bag.Icon.square >= 2, 'pooled icon not re-squared')
assert(not recent.button and not shopping.ContainerTabs.ListsTab.button, 'Shopping tabs also styled as buttons')
assert(recent.copy:GetAlpha() == 1 and recent.Text:GetAlpha() == 0, 'one visible Recent Searches')
recent.Text:SetTextColor(1,1,1,1)
recent.Text:SetAlpha(1)
assert(recent.Text:GetAlpha() == 0, 'selection restored stock label')
assert(shopping.ContainerTabs.ListsTab.label:GetAlpha() == 1, 'preserve sole label')
-- Shopping buttons: three equal widths, 4px apart, inside the lists column.
assert(shopping.NewListButton.w == 106 and shopping.ImportButton.w == 106 and shopping.ExportButton.w == 106)
assert(shopping.NewListButton.points[1][2] == shopping.ListsContainer and #shopping.ExportButton.points == 1)
assert(shopping.ImportButton.points[1][2] == shopping.NewListButton and shopping.ExportButton.points[1][4] == 4)
-- Selling's price tabs are flat and their row lines up with the results zone.
assert(prices.points[1][4] == 10, 'price tabs not aligned with the zone')
-- Search row lifted until 6px clear of the list tabs.
assert(shopping.SearchOptions.points[1][5] == -6, 'search row still on the list tabs')
-- The popup is shelled; its form inset stays clear, no card of its own.
local popupInset = AuctionatorShoppingTabItemFrame.Inset
assert(AuctionatorShoppingTabItemFrame.shell and popupInset.inset and not popupInset.panel, 'popup form not plain')
-- Bordered EUI controls inside the modern auction house, not the soft variant.
assert(not gold.soft and not sale.Quantity.soft, 'soft borderless inputs inside the modern auction house')
assert(prices.CurrentPricesTab.plate.alpha == 0 and not prices.CurrentPricesTab.darkActive)
for _, key in ipairs({'CurrentPricesTab', 'PriceHistoryTab', 'YourHistoryTab'}) do
    assert(not prices[key].button, 'Selling tab also styled as button: ' .. key)
    assert(prices[key].Text:GetAlpha() == 0 and prices[key].copy:GetAlpha() == 1, key)
end
assert(prices.CurrentPricesTab.selected and prices.PriceHistoryTab.selected == false)
-- Warm refreshes: no new UI objects and no repeated resizing.
local before = created
for _ = 1, 10 do modules.Auctionator.refresh(); flush() end
assert(created == before, 'warm refresh created UI objects')
assert(gold.h == 19 and moneyInput.CopperBox.w == 96 and shoppingTab.h == 22 and shopping.ExportButton.w == 106)
assert(prices.points[1][4] == 10 and shopping.SearchOptions.points[1][5] == -6, 'warm refresh shifted again')
-- Hidden panels are not walked again until shown; showing one skins what changed meanwhile.
local lateButton = frame('Button', shopping); lateButton.label = fontString('Late')
modules.Auctionator.refresh(); flush()
assert(not lateButton.button, 'hidden panel walked on a warm refresh')
shopping.shown = true; shopping.scripts.OnShow(shopping); flush()
assert(lateButton.button, 'shown panel not skinned')
shopping.shown = false; modules.Auctionator.refresh(); flush()
-- Switching to stock releases the native divider and skips further styling.
View(sellingTab); host:SetDisplayMode(nil); flush()
assert(zone.alpha == 0, 'test did not start with the flattened Selling view')
EllesmereUI = {GetBlizzWindowStyle = function(key) assert(key == 'auctionhouse'); return 'off' end}
local lateTab = frame('Button'); lateTab.frameRef = frame('Frame', host); lateTab.frameRef.shown = false; table.insert(AuctionatorAHTabsContainer.Tabs, lateTab)
local lateInset = frame('Frame', selling); selling.ShoppingResultsInset = lateInset
modules.Auctionator.refresh(); flush()
assert(not lateTab.tab and not lateInset.inset and zone.alpha == 0.8,
    'stock auction house received new styling or lost its native divider')
EllesmereUI.GetBlizzWindowStyle = function() return 'blizzard' end; modules.Auctionator.refresh(); flush()
assert(not lateTab.tab, 'skinned under the Blizzard window style')
EllesmereUI.GetBlizzWindowStyle = function() return 'classic' end; modules.Auctionator.refresh(); flush()
assert(not lateTab.tab and not lateInset.inset, 'skinned under the Classic window style')
local function LoadShopping()
    local panel = frame('Frame', host)
    local search = frame('Button', panel); search.label = fontString('Search')
    local tabs = frame('Frame', panel)
    tabs.ListsTab, tabs.RecentsTab = frame('Button', tabs), frame('Button', tabs)
    AuctionatorShoppingTabFrameMixin.OnLoad(panel)
    flush()
    return search, tabs
end
local nativeSearch, nativeTabs = LoadShopping()
assert(not nativeSearch.button and not nativeTabs.RecentsTab.tab, 'Shopping OnLoad bypassed Classic')
selling.shown = true
EllesmereUI.GetBlizzWindowStyle = function() return 'modern' end; modules.Auctionator.refresh(); flush()
local customSearch, customTabs = LoadShopping()
assert(customSearch.button and customTabs.RecentsTab.tab, 'modern Shopping constructor skipped')
assert(lateTab.tab and lateInset.inset, 'EUI auction house style did not skin')
selling.shown = false; modules.Auctionator.refresh(); flush()
EllesmereUI = nil
-- Without the refresh atlas on the client, a refresh button keeps its native art.
C_Texture = {GetAtlasInfo = function() return nil end}
local bare = frame('Button', AuctionatorCancellingFrame); bare.Icon = bare:CreateTexture(nil, 'ARTWORK'); bare.Icon:SetTexture(1121272)
AuctionatorCancellingFrame.shown = true; modules.Auctionator.refresh(); flush()
assert(bare.Icon.alpha == 1 and #bare.regions == 1, 'refresh button blanked without its atlas')
AuctionatorCancellingFrame.shown = false; C_Texture = nil; modules.Auctionator.refresh(); flush()
-- Auctionator 341+ wraps the quantity input (Quantity.InputBox, 81ba5d0): the EditBox inside is
-- centered, with its separately anchored number text; the field label stays put. Number inputs get
-- EUI's font, written only when it differs (9e6cd0b).
local fontWrites, input = 0, nil
S.GetFont = function() return 'eui-font', '' end
S.Font = function(text) if text == input then fontWrites = fontWrites + 1; text.font = 'eui-font' end end
local wrapped = frame('Frame', selling); wrapped.Quantity = frame('Frame', wrapped)
input = frame('EditBox', wrapped.Quantity); wrapped.Quantity.InputBox = input
function input:GetFont() return self.font or 'native', 12, '' end
local number, label = fontString('1'), fontString('Quantity')
input.regions = {number, label}; input.Label = label
function number:ClearAllPoints() self.cleared = true end
function number:SetPoint() end
function number:SetJustifyH(v) self.justifyH = v end
function number:SetJustifyV() end
selling.shown = true; modules.Auctionator.refresh(); flush()
assert(input.justifyH == 'CENTER' and input.insets[1] == 0, 'wrapped quantity input not centered')
assert(number.cleared and number.justifyH == 'CENTER' and not label.cleared, 'number text not centered, or label moved')
assert(input.font == 'eui-font' and fontWrites == 1, 'number input not in EUI font')
modules.Auctionator.refresh(); flush()
assert(fontWrites == 1, 'number font rewritten although already in place')
selling.shown = false; modules.Auctionator.refresh(); flush()
S.GetFont, S.Font = nil, nil
-- Disabled: no further work.
enabled = false; selling.shown = true; host:SetDisplayMode({}); flush()
assert(zone.alpha == 0.8 and sellingTab.selected == false, 'disabled skin repainted')
print('PASS: Auctionator modern tab focus and unified background, clipped header strip, pooled rows/icons, money/quantity/labels, copper gap, refresh glyph (named and by panel), even list buttons, flat aligned price tabs, search gap, bordered controls, warm idempotence, visible-only rescans, EUI auction house style gate and disable, Quantity.InputBox wrapper and number font')
