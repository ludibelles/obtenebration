-- client/powers/shadow_twin.lua
-- VFX for Shadow Twin (••••• ••).
-- Animates a copy of the caster's shadow as a separate ped.

local twinPed  = nil
local handles  = {}

local function StopVFX()
    if twinPed and DoesEntityExist(twinPed) then
        DeleteEntity(twinPed)
    end
    twinPed = nil
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

local function SpawnTwin(coords, stats)
    local ped     = PlayerPedId()
    local model   = GetEntityModel(ped)
    RequestModel(model)
    local t = GetGameTimer()
    while not HasModelLoaded(model) do
        if GetGameTimer() - t > 5000 then return end
        Wait(50)
    end
    twinPed = CreatePed(4, model,
        coords.x + 1.0, coords.y, coords.z, GetEntityHeading(ped), true, true)
    -- Make twin jet-black and partially transparent
    SetEntityAlpha(twinPed, 180, false)
    for ci = 0, 11 do
        SetPedComponentVariation(twinPed, ci, 0, 0, 2)
    end
    SetPedCanBeDraggedOut(twinPed, false)
    SetModelAsNoLongerNeeded(model)

    local c  = Config.Particles
    local sm = c.assets.darkSmoke
    local h = Particles.PlayLooped(sm.asset, sm.effect,
        { x = coords.x + 1.0, y = coords.y, z = coords.z }, 0.15)
    if h then handles[#handles+1] = h end
end

RegisterObtEffectHandler('ShadowTwin', function(active, data)
    local localSrc = GetPlayerServerId(PlayerId())
    if data.src ~= localSrc then return end

    if active then
        local coords = data.coords or GetEntityCoords(PlayerPedId())
        CreateThread(function() SpawnTwin(coords, data.twinStats) end)
        UIBridge.SetPowerActive('ShadowTwin', true, data.duration)
    else
        StopVFX()
        UIBridge.SetPowerActive('ShadowTwin', false)
    end
end)

RegisterObtResultHandler('ShadowTwin', function(result)
    if result.success then
        UIBridge.Toast(('Shadow Twin: Animated for %d hour(s).'):format(
            math.floor((result.duration or 3600) / 3600)), 'success')
    end
end)

RegisterNetEvent('obtenebration:willpowerLoss', true)
AddEventHandler('obtenebration:willpowerLoss', function(amount)
    UIBridge.Toast(('Shadow Twin destroyed! Lost %d Willpower.'):format(amount), 'error')
end)

RegisterObtCleanup('ShadowTwin', StopVFX)
