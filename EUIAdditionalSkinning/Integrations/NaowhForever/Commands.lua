local ADDON, A = ...
local NS = A.Naowh
local Config = NS.Config

local TOGGLES = {
    font = {"useFont", "EllesmereUI font"},
    colors = {"useColors", "EllesmereUI colors"},
    shell = {"useShell", "EllesmereUI-style window backgrounds"},
    slots = {"itemPlates", "Dark item slots"},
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

local function ModeLabel(kind)
    local setting = A.SkinBorderSetting and A.SkinBorderSetting("NaowhForever", kind) or "default"
    if setting == "default" then
        local resolved = A.ResolvedBorderMode and A.ResolvedBorderMode("NaowhForever", kind) or "blizzWin"
        local text = resolved == "manual" and "manual" or resolved == "off" and "off" or "EllesmereUI Windows"
        return "default (" .. text .. ")"
    end
    if setting == "off" then return "off" end
    if setting == "manual" then
        local cfg = A.GetBorderConfig("NaowhForever", kind)
        return ("manual (%s, %s)"):format(cfg.texture or "solid", cfg.thickness or "thin")
    end
    return "EllesmereUI Windows"
end

local function Status()
    local db = Config:Get()
    Print(("EllesmereUI font %s, window shell %s, item slots %s, window border %s, HUD border %s, dividers %d%%, button border %d%%.")
        :format(OnOff(db.useFont), OnOff(db.useShell), OnOff(db.itemPlates), ModeLabel("window"), ModeLabel("hud"), db.borderAlpha, db.buttonBorderAlpha))
    Print("/easnf font | colors | shell | slots - turn each part on or off")
    Print("/easnf edge [window|hud] default | windows | off | <0-4> - set border mode or a solid edge (0 = off)")
    Print("/easnf border <0-100> - divider and inner line strength")
    Print("/easnf button <0-100> - button border strength")
    Print("/easnf reset - back to the defaults")
    Print("/easnf debug - show whether the skin is active")
end

local function ApplyEdgeDomain(domain, mode, size)
    if mode == "default" or mode == "blizzWin" or mode == "off" then
        if A.SetSkinBorderMode then A.SetSkinBorderMode("NaowhForever", mode, domain) end
        return
    end
    if A.SetSkinBorderMode then A.SetSkinBorderMode("NaowhForever", "manual", domain) end
    local cfg = A.EditBorderConfig and A.EditBorderConfig("NaowhForever", domain)
    if cfg then
        cfg.texture = "solid"
        cfg.thickness = A.BORDER_LABEL_OF_STEP[size] or "thin"
        cfg.px = false
        cfg.offX, cfg.offY, cfg.shiftX, cfg.shiftY = nil, nil, nil, nil
    end
end

local function RefreshNaowhBorders(domain)
    if A.InvalidateBorderStyle then A.InvalidateBorderStyle() end
    if A.RefreshConfiguredBorders then A.RefreshConfiguredBorders("NaowhForever", nil, domain) end
end

local function Edge(argument)
    local domain, target = argument:match("^(window)%s+(.-)%s*$")
    if not domain then domain, target = argument:match("^(hud)%s+(.-)%s*$") end
    if domain then argument = target end
    local domains = domain and {domain} or {"window", "hud"}
    local label = domain == "window" and "Window borders" or domain == "hud" and "HUD borders" or "Borders"
    if argument == "default" or argument == "windows" or argument == "off" then
        local mode = argument == "windows" and "blizzWin" or argument
        for _, d in ipairs(domains) do ApplyEdgeDomain(d, mode) end
        RefreshNaowhBorders(domain)
        Print(label .. (argument == "windows" and " use EllesmereUI Windows."
            or argument == "off" and " turned off." or " inherit their global default."))
        return
    end
    local size = tonumber(argument)
    if not size or size < 0 or size > Config.EDGE_MAX then
        Print("/easnf edge [window|hud] default | windows | off - set border mode")
        Print("/easnf edge [window|hud] <0-" .. Config.EDGE_MAX .. "> - a solid manual border (0 = off)")
        return
    end
    size = math.floor(size + 0.5)
    local thickness = A.BORDER_LABEL_OF_STEP[size] or "thin"
    for _, d in ipairs(domains) do ApplyEdgeDomain(d, "manual", size) end
    RefreshNaowhBorders(domain)
    Print(size == 0 and (label .. " set to none.") or ("%s set to solid (%s)."):format(label, thickness))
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
