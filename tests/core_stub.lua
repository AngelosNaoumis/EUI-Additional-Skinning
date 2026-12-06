-- Core for specs that load engine files without it (the TOC loads Core/Core.lua first): Core's
-- own pure helpers, read from Core/Core.lua so they cannot drift, plus its event delivery and
-- own-frame set. Usage: dofile('tests/core_stub.lua')(ns), before the engine files load.
local HELPERS = {'IsSecret', 'IsPlain', 'PlainNumber', 'IsShown', 'IsVisible', 'Clamp', 'PanelColor', 'ValidFrame'}

return function(ns)
    local file = assert(io.open('EUIAdditionalSkinning/Core/Core.lua', 'r'))
    local source = file:read('*a')
    file:close()
    for _, name in ipairs(HELPERS) do
        local body = source:match('\n(function ns%.' .. name .. '%(.-\nend)\n')
        assert(body, 'Core.lua has no ns.' .. name)
        assert((loadstring or load)('local ns = ...\n' .. body, '=Core.lua ns.' .. name))(ns)
    end
    function ns.OnEvent(event, callback)
        local f = CreateFrame('Frame'); f:RegisterEvent(event)
        f:SetScript('OnEvent', function(_, ...) callback(...) end)
    end
    ns.OwnFrames = ns.OwnFrames or {}
    return ns
end
