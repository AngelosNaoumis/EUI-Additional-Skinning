-- GearQuest Forever tracker and guide (BeautifulSkins port): their arrow (Media/GearQuest art) replaces GearQuest's invisible sheet, turned from the sheet cell GearQuest picks, in the accent or by direction, with the distance in yards or meters and the hunt's name, a check on arrival; size, free mode, lock, saved position and its reset apply at once; the tracker gets a background at the set opacity and an accent divider, the title in the accent at the quest tracker's header size, hunt names and descriptions in the tracker's fonts, sizes and colours, accent guide labels and row highlights, EUI checkboxes; a font change makes GearQuest lay the rows out once more (not again in a loop); repeat refreshes create nothing; the opacity setting applies at once; the guide's X becomes a soft-grey multiplication sign with an accent hover and keeps its click; every GearQuest method still runs.
local T = dofile('tests/support.lua')
PixelUtil = {GetPixelToUIUnitFactor = function() return 0.75 end} -- one screen pixel at scale 1
local ns = T.Load('Skins/GearQuestForever.lua')

local calls = {}
local function Method(name) return function() calls[name] = (calls[name] or 0) + 1 end end
UIParent = T.Frame('Frame', nil, 'UIParent')
local GQ = {Log = {}, Guide = {Init = Method('GuideInit')},
    Tracker = {Refresh = Method('TrackerRefresh'), UpdateCollapseButton = Method('Collapse')}}
_G.GearQuest = GQ
T.Install('GearQuestForever')
T.Flush()
local r, g, b = table.unpack(T.accent)

-- Guide:Init builds the guide frame: GearQuest's arrow sheet, distance text and a text X.
STANDARD_TEXT_FONT = 'Fonts/FRIZQT__.TTF'
local tip = {}
GameTooltip = {SetOwner = function() end, SetText = function(_, text) tip.text = text end,
    AddLine = function() end, Show = function() tip.shown = true end, Hide = function() tip.shown = false end}
local guide = T.Frame('Frame', UIParent, 'GearQuestGuide')
guide.arrow = T.Texture(guide, 'ARTWORK'); guide.distance = T.FontString(guide, '120 yards')
local close = T.Frame('Button', guide); local x = T.FontString(close, 'X'); x:SetTextColor(1, 0.82, 0)
local dismissed = 0
close:SetScript('OnClick', function() dismissed = dismissed + 1 end)
GQ.Guide.frame = guide
GQ.Guide.Dismiss = function() dismissed = dismissed + 1 end
GQ.Data = {GetEntryById = function(_, id) return {id = id} end, GetEntryDisplayName = function() return 'Shadow Goggles' end}
GQ.Guide:Init()
assert(calls.GuideInit == 1, 'Guide:Init replaced')
assert(x.text == '\195\151' and x.font == 'eui' and x.size == 13 and x.flags == 'OUTLINE', 'X not our glyph and font')
assert(x.textColor[1] == 0.72, 'X not soft grey')
close.scripts.OnEnter(close); assert(x.textColor[1] == r, 'X hover not accent')
close.scripts.OnLeave(close); close.scripts.OnClick(close)
assert(x.textColor[1] == 0.72 and dismissed == 1, 'X leave colour or its click lost')

-- Our arrow: GearQuest's sheet and distance invisible (and kept so), ours above the tracker.
local holder = _G.EUIASGearQuestArrow
assert(holder and holder.parent == guide and ns.OwnFrames[holder], 'arrow holder missing, not on the guide, or not ours')
assert(guide.arrow.alpha == 0 and guide.distance.alpha == 0, "GearQuest's arrow or distance still shown")
guide.arrow:SetAlpha(1)
assert(guide.arrow.alpha == 0, "GearQuest's arrow came back")
local art -- the arrow frame (the holder's other child is the free arrow's X)
for _, child in ipairs(holder.children) do if #child.regions > 4 then art = child end end
local function Part(file)
    for _, region in ipairs(art.regions) do
        if type(region.path) == 'string' and region.path:find('Media\\GearQuest\\' .. file .. '.tga', 1, true) then return region end
    end
end
local chevron, check = Part('chevron'), nil
assert(chevron and Part('ring') and Part('block'), 'arrow art not loaded from Media/GearQuest')
assert(art.scale == 0.8, 'arrow not at 80 %')
-- GearQuest picks cell 8 of 32 (a quarter turn right): ours turns, in the accent, rows in our words.
guide.distanceText = '120 yards'; guide.entryId = 7
guide.arrow:SetTexCoord(8 / 32, 9 / 32, 0, 1)
assert(chevron.shown and math.abs(chevron.rotation + math.pi / 2) < 1e-6, 'arrow not turned from the sheet cell')
assert(chevron.vertex[1] == r, 'arrow not in the accent')
local rows = {}
for _, region in ipairs(art.regions) do if region.kind == 'FontString' then rows[#rows + 1] = region end end
assert(rows[1].text == '120 yd' and rows[2].text == 'Shadow Goggles', 'distance or name row wrong')
-- A name GearQuest doesn't have yet is asked for again, but at most once a second.
local entryName, asked = nil, 0
GQ.Data.GetEntryDisplayName = function() asked = asked + 1; return entryName end
guide.entryId = 8
for i = 1, 5 do guide.arrow:SetTexCoord(i / 32, (i + 1) / 32, 0, 1) end
assert(rows[2].text == '' and asked == 1, 'a missing name was looked up every frame: ' .. asked)
entryName = 'Late Hunt'; T.now = T.now + 1
guide.arrow:SetTexCoord(9 / 32, 10 / 32, 0, 1)
assert(rows[2].text == 'Late Hunt', 'a name that arrived later is not shown')
guide.arrow:SetTexCoord(10 / 32, 11 / 32, 0, 1)
assert(asked == 2, 'a known name was looked up again')
guide.entryId = 7
guide.distanceText = 'Here'; guide.arrow:SetTexCoord(0, 1 / 32, 0, 1)
for _, region in ipairs(art.regions) do
    if type(region.path) == 'string' and region.path:find('check.tga', 1, true) and region.shown then check = region end
end
assert(check and not chevron.shown and rows[1].text == 'Arrived', 'arrival check not shown')

-- Settings apply at once: meters, direction colours, size, the free arrow and its lock.
local function Set(key, value, default) ns.SetSkinSetting('GearQuestForever', key, value, default) end
local function Apply(key)
    for _, section in ipairs(ns.skinSettings.GearQuestForever.sections) do
        for _, setting in ipairs(section.settings) do
            if setting.key == key or setting.label == key then return (setting.apply or setting.onClick)() end
        end
    end
end
Set('arrowUnit', 'm', 'yd'); Set('arrowColor', 'DIRECTION', 'ACCENT'); Set('arrowScale', 120, 80); Apply('arrowScale')
guide.distanceText = '110 yards'; guide.arrow:SetTexCoord(16 / 32, 17 / 32, 0, 1)
assert(rows[1].text == '101 m', 'meters not used')
assert(math.abs(chevron.vertex[1] - 0xE5 / 255) < 1e-6, 'turning around is not red')
assert(art.scale == 1.2, 'size not applied')
Set('arrowFree', true, false); Apply('arrowFree')
assert(holder.parent == UIParent and holder.mouse == false and guide.alpha == 0 and guide.mouse == false,
    'free arrow not on its own, or GearQuest guide still visible/clickable')
guide:SetAlpha(1); assert(guide.alpha == 0, 'GearQuest guide came back in free mode')
guide:Hide(); assert(not holder.shown, 'free arrow shown without a guide')
guide:Show(); assert(holder.shown, 'free arrow hidden with a guide')
Set('arrowLocked', false, true); Apply('arrowLocked')
assert(holder.mouse == true, 'unlocked free arrow takes no mouse')
holder.scripts.OnDragStart(holder); assert(holder.moving, 'unlocked free arrow does not move')
holder.points = {{'CENTER', UIParent, 'CENTER', 12.34, -56.78}}
holder.scripts.OnDragStop(holder)
assert(ns.SkinSetting('GearQuestForever', 'arrowPoint', '') == 'CENTER|CENTER|12.3|-56.8', 'free arrow position not saved')
Apply('arrowFree')
assert(holder.points[1][1] == 'CENTER' and holder.points[1][4] == 12.3, 'saved position not used')
Apply('Reset Arrow Position')
assert(holder.points[1][1] == 'TOP' and holder.points[1][5] == -160, 'position not reset')
Set('arrowFree', false, false); Apply('arrowFree')
assert(holder.parent == guide and guide.alpha == 1 and guide.mouse == true, 'arrow not back above the tracker')

-- The tracker and its rows.
local tracker = T.Frame('Frame', UIParent, 'GearQuestTracker')
GQ.Tracker.frame = tracker
GQ.Tracker.title = T.FontString(tracker, 'GearQuest Tracker'); GQ.Tracker.title:SetTextColor(1, 0.82, 0)
GQ.Tracker.collapseBtn = T.Frame('Button', tracker); GQ.Tracker.collapseBtn.normal = T.Texture(GQ.Tracker.collapseBtn)
local row = T.Frame('Button', tracker); row.highlight = T.Texture(row, 'HIGHLIGHT')
row.name = T.FontString(row, 'Hunt'); row.desc = T.FontString(row, 'Kill things')
row.guideCheck = T.Frame('CheckButton', row)
row.guideLabel = T.FontString(row, 'Enable Guide'); row.guideLabel:SetTextColor(1, 0.82, 0)
GQ.Tracker.entryRows = {row}
GQ.Tracker:Refresh()
assert(calls.TrackerRefresh == 1, 'Tracker:Refresh replaced')
assert(GQ.Tracker.title.textColor[1] == r and GQ.Tracker.title.size == 13, 'title not accent at header size')
assert(row.name.font == 'eui' and row.name.size == 12 and row.desc.size == 10 and row.guideLabel.size == 10, 'row fonts')
assert(row.name.textColor[1] == 1.0 and row.name.textColor[2] == 0.910, 'hunt name not the tracker title colour')
assert(row.desc.textColor[1] == 0.72, 'description not objective grey')
assert(row.guideLabel.textColor[1] == r, 'guide label not accent')
assert(row.guideCheck.skin.Checkbox, 'guide checkbox not EUI')
assert(row.highlight.color[1] == r and row.highlight.color[4] == 0.10, 'row highlight not an accent wash')
assert(GQ.Tracker.collapseBtn.normal.vertex[1] == r and GQ.Tracker.collapseBtn.normal.desaturated, 'collapse not accent')
local bg, divider = tracker.regions[2], tracker.regions[3]
assert(bg.color[1] == 0.035 and bg.color[4] == 0.6, 'tracker background not 60 %')
assert(divider.color[1] == r and divider.height == 0.75, 'no accent divider, or not one screen pixel tall')

-- The font change asks GearQuest for one more layout; that layout does not loop.
assert(#T.timers == 1, 'no relayout queued')
T.Flush()
assert(calls.TrackerRefresh == 2, 'relayout did not run once')
local fontWrites = row.name.fontWrites
local regions = #tracker.regions
for _ = 1, 3 do GQ.Tracker:Refresh(); GQ.Tracker:UpdateCollapseButton() end
T.Flush()
assert(#tracker.regions == regions, 'tracker textures recreated')
assert(row.name.fontWrites == fontWrites, 'unchanged fonts were written again')
assert(calls.Collapse == 3, 'UpdateCollapseButton replaced')

-- The opacity setting applies without a reload.
local setting
for _, section in ipairs(ns.skinSettings.GearQuestForever.sections) do
    for _, s in ipairs(section.settings) do if s.key == 'trackerBackground' then setting = s end end
end
ns.SetSkinSetting('GearQuestForever', 'trackerBackground', 20, 60)
setting.apply(20)
assert(bg.color[4] == 0.2, 'opacity setting not applied')
ns.SetSkinSetting('GearQuestForever', 'trackerBackground', 0, 60)
setting.apply(0)
assert(bg.shown == false, 'background shown at 0 %')
local trackerHost
for _, child in ipairs(tracker.children or {}) do if ns.OwnFrames[child] then trackerHost = child end end
assert(trackerHost, 'tracker HUD border host missing or not tracked')
print('gearquestforever_hud_spec: ok')
