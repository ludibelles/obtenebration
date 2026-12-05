-- client/powers/shadow_steed.lua
-- Spawns a cosmetic dark horse for Shadow Steed (••••• •).

local steedHandle = nil
local handles     = {}

local function StopVFX()
    if steedHandle and DoesEntityExist(steedHandle) then
        DeleteEntity(steedHandle)
    end
    steedHandle = nil
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

local function SpawnSteed(coords)
    -- Black horse model
    local model = GetHashKey('a_c_horse_rangerbrown')
    if not IsModelInCdimage(model) then model = GetHashKey('a_c_boar') end
    RequestModel(model)
    local t = GetGameTimer()
    while not HasModelLoaded(model) do
        if GetGameTimer() - t > 5000 then return end
        Wait(50)
    end
    steedHandle = CreatePed(28, model,
        coords.x + 2.0, coords.y, coords.z, 0.0, true, true)
    SetEntityAlpha(steedHandle, 180, false)  -- translucent shadow
    -- Black out the steed by setting its material to 0
    SetPedComponentVariation(steedHandle, 0, 0, 0, 2)
    SetModelAsNoLongerNeeded(model)

    local c  = Config.Particles
    local sm = c.assets.darkSmoke
    local h  = Particles.PlayLooped(sm.asset, sm.effect,
        { x = coords.x + 2.0, y = coords.y, z = coords.z + 1.0 }, 0.20)
    if h then handles[#handles+1] = h end
end

RegisterObtEffectHandler('ShadowSteed', function(active, data)
    if active then
        local ped    = PlayerPedId()
        local coords = GetEntityCoords(ped)
        CreateThread(function() SpawnSteed(coords) end)
        UIBridge.SetPowerActive('ShadowSteed', true)
    else
        StopVFX()
        UIBridge.SetPowerActive('ShadowSteed', false)
    end
end)

RegisterObtResultHandler('ShadowSteed', function(result)
    if result.success then
        UIBridge.Toast('Shadow Steed: Your steed rises from shadow.', 'success')
    end
end)

RegisterObtCleanup('ShadowSteed', StopVFX)
