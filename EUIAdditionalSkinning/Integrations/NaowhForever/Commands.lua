local ADDON, A = ...
local NS = A.Naowh
local Config = NS.Config

local TOGGLES = {
    font = {"useFont", "EllesmereUI font"},
    colors = {"useColors", "EllesmereUI colors"},
    shell = {"useShell", "EllesmereUI-style window backgrounds"},
    slots = {"itemPlates", "Dark item slots"},
    borders = {"useEdges", "Custom borders"},
}
local STRENGTH = {
    border = {"borderAlpha", "Divider"},
    button = {"buttonBorderAlpha", "Button border"},
}

local function Print(message)
    NS:Print(message)
end

local function Reload(message)
    Print(message .. " Type /reload to see it.")
end

local function OnOff(value)
    return value and "on" or "off"
end

local function Status()
    local db = Config:Get()
    local choice = "EllesmereUI Windows"
    if db.edgeMode == "default" then
        choice = "default (" .. (A.BorderMode and A.BorderMode() == "manual" and "manual" or "EllesmereUI Windows") .. ")"
    elseif db.edgeMode == "manual" or db.edgeMode == "solid" then
        local manual = Config:Manual()
        choice = ("manual (%s, %s)"):format(manual.texture, manual.thickness)
    end
    Print(("EllesmereUI font %s, window shell %s, item slots %s, border %s, dividers %d%%, button border %d%%.")
        :format(OnOff(db.useFont), OnOff(db.useShell), OnOff(db.itemPlates), choice, db.borderAlpha, db.buttonBorderAlpha))
    Print("/easnf font | colors | shell | slots | borders - turn each part on or off")
    Print("/easnf edge default | windows | <0-4> - inherit default, use EllesmereUI Windows, or set a solid edge (0 = off)")
    Print("/easnf border <0-100> - divider and inner line strength")
    Print("/easnf button <0-100> - button border strength")
    Print("/easnf reset - back to the defaults")
    Print("/easnf debug - show whether the skin is active")
end

local function Edge(argument)
    local db = Config:Get()
    if argument == "default" or argument == "windows" then
        db.edgeMode = argument == "windows" and "blizzWin" or "default"
        Reload(argument == "windows" and "Edges use EllesmereUI Windows." or "Edges inherit Default border source.")
        return
    end
    local size = tonumber(argument)
    if not size or size < 0 or size > Config.EDGE_MAX then
        Print("/easnf edge default | windows - inherit Default or use EllesmereUI Windows")
        Print("/easnf edge <0-" .. Config.EDGE_MAX .. "> - a solid manual border (0 = off)")
        return
    end
    size = math.floor(size + 0.5)
    local manual = Config:Manual()
    db.edgeMode, db.edgeSize = "manual", size
    manual.texture, manual.thickness, manual.px = "solid", Config.LABEL_OF_STEP[size] or "thin", false
    manual.offX, manual.offY, manual.shiftX, manual.shiftY = nil, nil, nil, nil
    Reload(size == 0 and "Edges off." or ("Solid manual border, size %s."):format(manual.thickness))
end

function NS.RegisterCommands(debugReport)
    SLASH_EASNF1 = "/easnf"
    SlashCmdList.EASNF = function(message)
        local command, value = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
        local toggle, percentage = TOGGLES[command], STRENGTH[command]
        if toggle then
            local db = Config:Get()
            local key = toggle[1]
            db[key] = not db[key]
            Reload(toggle[2] .. " " .. OnOff(db[key]) .. ".")
        elseif percentage then
            local amount = tonumber(value)
            if not amount or amount < 0 or amount > 100 then
                return Print("Give a number from 0 to 100, for example /easnf " .. command .. " 20")
            end
            amount = math.floor(amount + 0.5)
            Config:Get()[percentage[1]] = amount
            Reload(("%s strength set to %d%%."):format(percentage[2], amount))
        elseif command == "edge" then
            Edge(value)
        elseif command == "reset" then
            Config:Reset()
            Reload("Settings reset.")
        elseif command == "debug" then
            debugReport(value == "all")
        else
            Status()
        end
    end
end
