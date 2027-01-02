local ADDON, A = ...
-- Two small layout corrections in Naowh Forever's own windows. Anchors only, each written once per
-- frame, after Naowh has built it:
--   * Training Planner, Beasts tab: an ability's name and the line under it hang from the top of the
--     icon, so the pair sits low in its row. Here they meet at the icon's middle.
--   * Dungeon Journal, home page cards: the quest count is centred on the best-in-slot count beside
--     it. That text is empty on most cards, so its height is zero and the quest count sits lower
--     there than on other cards. Here both stand on the same bottom line.
local NS = A.Naowh
local Children = A.FrameReads.Children

local TRAINING, JOURNAL = "NaowhForever_Training", "NaowhForever_DungeonJournal"
local NAME_GAP, LINE_RIGHT, MIDDLE_GAP = 10, 8, 1 -- as Naowh's row, and half the gap between the lines
local COUNT_GAP = 10 -- between the two counts

local placed = setmetatable({}, {__mode = "k"}) -- row or card -> done
local hooked = {}

local function CentreRow(row)
    local icon, name, sub = row.icon, row.name, row.sub
    name:ClearAllPoints()
    name:SetPoint("BOTTOMLEFT", icon, "RIGHT", NAME_GAP, MIDDLE_GAP)
    name:SetPoint("BOTTOMRIGHT", row, "RIGHT", -LINE_RIGHT, MIDDLE_GAP)
    sub:ClearAllPoints()
    sub:SetPoint("TOPLEFT", icon, "RIGHT", NAME_GAP, -MIDDLE_GAP)
    sub:SetPoint("TOPRIGHT", row, "RIGHT", -LINE_RIGHT, -MIDDLE_GAP)
end

-- Ability rows are the only children of the list with an icon, a name and a second line.
local function BeastRows(training)
    local body = training.View and training.View.body
    if not body then return end
    for _, row in ipairs(Children(body)) do
        if not placed[row] and row.icon and row.name and row.sub then
            placed[row] = true
            CentreRow(row)
        end
    end
end

local function AlignCards(content)
    for _, card in ipairs(Children(content)) do
        if not placed[card] and card.dungeon and card.quests and card.bis then
            placed[card] = true
            card.quests:ClearAllPoints()
            card.quests:SetPoint("BOTTOMRIGHT", card.bis, "BOTTOMLEFT", -COUNT_GAP, 0)
        end
    end
end

-- Home.Build(window, select) puts a frame on the window, in it a scroll frame, in that the cards.
local function HomeCards(window)
    if not window then return end
    for _, home in ipairs(Children(window)) do
        for _, scroll in ipairs(Children(home)) do
            local content = scroll.GetScrollChild and scroll:GetScrollChild()
            if content then AlignCards(content) end
        end
    end
end

local function HookOnce(key, object, method, callback)
    if hooked[key] or type(object) ~= "table" or type(object[method]) ~= "function" then return end
    hooked[key] = true
    hooksecurefunc(object, method, function(...)
        if not NS.Live() then return end
        local ok, err = pcall(callback, ...)
        if not ok then NS:Report(err) end
    end)
end

local function Install(name)
    local naowh = _G[NS.NAOWH]
    if type(naowh) ~= "table" or not NS.Live() then return end
    if name == TRAINING and type(naowh.Training) == "table" then
        HookOnce(name, naowh.Training.BeastsView, "Draw", function() BeastRows(naowh.Training) end)
    elseif name == JOURNAL and type(naowh.Journal) == "table" then
        HookOnce(name, naowh.Journal.Home, "Build", HomeCards)
    end
end

A.OnEvent("ADDON_LOADED", function(_, name)
    if name == TRAINING or name == JOURNAL then Install(name) end
end)
A.OnEvent("PLAYER_LOGIN", function()
    for _, name in ipairs({TRAINING, JOURNAL}) do
        if A.AddOnLoaded(name) then Install(name) end
    end
end)
