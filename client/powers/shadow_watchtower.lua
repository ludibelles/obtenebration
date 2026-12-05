-- client/powers/shadow_watchtower.lua
-- VFX for Shadow Watchtower (••••• •••).
-- Caster dissolves into local shadow; sees everything around anchor.

local handles  = {}
local watchCam = nil

local function StopVFX()
    local ped = PlayerPedId()
    SetEntityAlpha(ped, 255, false)
    SetEntityVisible(ped, true, false)
    if watchCam then
        RenderScriptCams(false, true, 500, true, false)
        DestroyCam(watchCam, false)
        watchCam = nil
    end
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('ShadowWatchtower', function(active, data)
    local localSrc = GetPlayerServerId(PlayerId())

    if active == true then
        if data.src ~= localSrc then return end
        local ped    = PlayerPedId()
        local coords = data.coords or GetEntityCoords(ped)
        SetEntityAlpha(ped, 0, false)
        SetEntityVisible(ped, false, false)

        -- Fixed overview camera at anchor position
        watchCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        SetCamCoord(watchCam, coords.x, coords.y, coords.z + 3.0)
        SetCamPointAtCoord(watchCam, coords.x, coords.y, coords.z)
        SetCamActive(watchCam, true)
        RenderScriptCams(true, true, 500, true, false)

        local c  = Config.Particles
        local sm = c.assets.shadowPulse
        local h = Particles.PlayLooped(sm.asset, sm.effect,
            { x = coords.x, y = coords.y, z = coords.z }, 0.20)
        if h then handles[#handles+1] = h end

        UIBridge.SetPowerActive('ShadowWatchtower', true)
        UIBridge.Toast('Shadow Watchtower: You dissolve into the shadow.', 'success')
    elseif active == 'shift' and data.dest then
        if data.src ~= localSrc then return end
        if watchCam then
            SetCamCoord(watchCam, data.dest.x, data.dest.y, data.dest.z + 3.0)
            SetCamPointAtCoord(watchCam, data.dest.x, data.dest.y, data.dest.z)
        end
    else
        if data.src ~= localSrc then return end
        StopVFX()
        UIBridge.SetPowerActive('ShadowWatchtower', false)
        UIBridge.Toast('Shadow Watchtower: Returned.', 'info')
    end
end)

RegisterObtResultHandler('ShadowWatchtower', function(result)
    if result.toggled == 'off' then
        UIBridge.Toast('Shadow Watchtower: Dismissed.', 'info')
    end
end)

RegisterObtCleanup('ShadowWatchtower', StopVFX)
