-- What Core/Core.lua provides before engine files load, for a benchmark of any copy of the addon
-- (this one or an older release). Each pure helper comes from that copy's own Core file when it has
-- it, else from this repository's Core/Core.lua, so a release is measured with its own code.
-- Usage: local Path = dofile('benchmarks/core.lua')(ns, root); assert(loadfile(Path('Menus')))(...)
-- Path finds a file in the layouts releases used: Engine/, Core/ or the addon folder itself.
local HELPERS = {'IsSecret', 'IsPlain', 'PlainNumber', 'IsShown', 'IsVisible', 'Clamp', 'PanelColor', 'ValidFrame'}

local function Read(path)
    local file = io.open(path, 'r')
    if not file then return nil end
    local source = file:read('*a')
    file:close()
    return source
end

return function(ns, root)
    local own = Read(root .. '/Core/Core.lua') or Read(root .. '/Core.lua') or ''
    local current = assert(Read('EUIAdditionalSkinning/Core/Core.lua'), 'run from the repository root')
    for _, name in ipairs(HELPERS) do
        local pattern = '\n(function ns%.' .. name .. '%(.-\nend)\n'
        local body = own:match(pattern) or current:match(pattern)
        assert((loadstring or load)('local ns = ...\n' .. body, '=Core ns.' .. name))(ns)
    end
    ns.OnEvent = function() end -- no events fire in these workloads
    ns.OwnFrames = ns.OwnFrames or {}
    return function(name)
        for _, folder in ipairs({'/Engine/', '/Core/', '/'}) do
            local path = root .. folder .. name .. '.lua'
            local file = io.open(path, 'r')
            if file then file:close(); return path end
        end
    end
end
