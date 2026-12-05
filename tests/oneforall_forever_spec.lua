-- OneForAll on Forever: real TOC/Core/catalog activation with the C_AddOns API, late EUI, combat deferral, one activation.
-- Real Camelot manifest/Core/Loader/adapter activation. The client (16001) and EllesmereUI both need
-- C_AddOns, so the old global add-on API is not modelled.
-- This models API availability, not the Forever executable or its secure runtime.
do
    local ns, callbacks, frames, errors = {}, {}, {}, {}
    local loaded, disabled, combat, skinEnabled = {}, false, false, true
    EUIAdditionalSkinningDB = {}; SlashCmdList = {}; OneForAll = nil
    EllesmereUI = nil; GetFileIDFromPath = nil; C_Item = nil
    for _,suffix in ipairs({'Frame','Confirm','BugReport','Discord','CraftList','ProfilePopup','QuestChain','WeightEditor','TrainerSpells','TalentCode','Welcome','WhatsNew','PreviewFrame','QuestSharePopup','CopyChat','BagsFull','NearbyAlert'}) do _G['OneForAll'..suffix]=nil end
    UIParent = {}; DEFAULT_CHAT_FRAME = {AddMessage=function() end}
    UnitName=function() return 'ForeverTester' end
    UnitGUID=function() return 'Player-ForeverTester' end
    InCombatLockdown=function() return combat end
    geterrorhandler=function() return function(e) errors[#errors+1]=e end end
    -- Activation queues exactly one thing: the session's first pass.
    local queued = {}
    C_Timer={After=function(_, fn) queued[#queued+1]=fn end}
    CreateFrame=function()
        local f={RegisterEvent=function() end}
        function f:SetScript(k, fn) self[k]=fn end
        frames[#frames+1]=f; return f
    end
    local function info(name) if name=='OneForAll' then return name end end
    local function isLoaded(name) return loaded[name] end
    local function modernState(name, guid)
        assert(name=='OneForAll' and guid=='Player-ForeverTester')
        return disabled and 0 or 2
    end
    local function noLoad() error('must not force-load target') end
    C_AddOns={GetAddOnInfo=info,GetAddOnEnableState=modernState,IsAddOnLoaded=isLoaded,LoadAddOn=noLoad}
    GetAddOnInfo,GetAddOnEnableState,IsAddOnLoaded,LoadAddOn=nil,nil,nil,nil
    local function event(name)
        local budget=#frames
        for i=1,budget do if frames[i].OnEvent then frames[i].OnEvent(frames[i],name) end end
    end
    local chain={'Core\\Catalog.lua','Engine\\EUI.lua','Engine\\Palette.lua','Core\\Core.lua','Engine\\FrameWalk.lua','Engine\\Art.lua','Engine\\Controls.lua','Engine\\Skin.lua','Skins\\OneForAll.lua'}
    local cursor=1
    for line in io.lines('EUIAdditionalSkinning/EUIAdditionalSkinning.toc') do
        if line==chain[cursor] then
            assert(loadfile('EUIAdditionalSkinning/'..(line:gsub('\\','/'))))('EUIAdditionalSkinning',ns)
            cursor=cursor+1
        end
    end
    assert(cursor==#chain+1,'TOC lost the skin or its required load order')
    local entry=assert(ns.skinCatalogByID.OneForAll)
    assert(entry.defined and not entry.loaded and #ns.modules==0)
    EllesmereUI={RegisterSkin=function(name,fn)
        assert(name=='EUI Additional Skinning - OneForAll' and not callbacks[name])
        callbacks[name]=fn
        fn({apiVersion=4,IsEnabled=function() return skinEnabled end})
    end}
    skinEnabled=false; event('PLAYER_LOGIN')
    loaded.OneForAll=true; event('ADDON_LOADED'); assert(not entry.loaded)
    skinEnabled=true; combat=true; event('ADDON_LOADED'); assert(not entry.loaded)
    combat=false; event('PLAYER_REGEN_ENABLED')
    assert(entry.loaded and #ns.modules==1 and not ns.modules[1].active,'namespace readiness must gate install')
    -- OptionalDeps/load ordering can leave the target namespace arriving later.
    OneForAll={UI={panels={},ASSET_ROOT='Interface\\AddOns\\OneForAll\\Assets\\'}}
    event('ADDON_LOADED')
    assert(ns.modules[1].active and #errors==0,table.concat(errors,'; '))
    assert(#queued==1,'activation queued more than the first pass: '..#queued)
    queued[1](); queued={}
    assert(#errors==0 and #queued==0,'first pass failed or queued more work: '..table.concat(errors,'; '))
    local count=#frames
    for i=1,50 do event('PLAYER_REGEN_ENABLED') end
    assert(#frames==count and #ns.modules==1,'warm recovery duplicated activation')
    -- Character disable is evaluated with the character's GUID.
    disabled=true
    UnitGUID=function() return 'Player-DisabledForever' end
    C_AddOns.GetAddOnEnableState=function(name,guid)
        assert(name=='OneForAll' and guid=='Player-DisabledForever'); return 0
    end
    assert(not ns.TargetEnabled(entry))
end
C_AddOns,GetAddOnInfo,GetAddOnEnableState,IsAddOnLoaded,LoadAddOn=nil,nil,nil,nil,nil
OneForAll=nil
print('PASS: OneForAll actual Camelot TOC, C_AddOns API, late EUI/namespace, disabled toggle/character, combat deferral, one activation, no force loading or idle allocations')
