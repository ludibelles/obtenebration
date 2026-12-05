-- client/powers/darkness_within.lua
-- VFX for The Darkness Within (••••• •).

local handles = {}

local function StopVFX()
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('DarknessWithin', function(active, data)
    if active then
        local c  = Config.Particles
        local sm = c.assets.darkSmoke
        local coords = data.coords or GetEntityCoords(PlayerPedId())
        -- Cloud erupts "from mouth" – we place a rising wisp in front of face
        local h = Particles.PlayLooped(sm.asset, sm.effect,
            { x = coords.x, y = coords.y, z = coords.z + 0.7 }, 0.28)
        if h then handles[#handles+1] = h end
        UIBridge.SetPowerActive('DarknessWithin', true)
        UIBridge.Effect('bloodVialFlicker', {})
    else
        StopVFX()
        UIBridge.SetPowerActive('DarknessWithin', false)
    end
end)

RegisterObtResultHandler('DarknessWithin', function(result)
    if result.success then
        UIBridge.Toast('The Darkness Within: Shadow unleashed.', 'success')
    end
end)

RegisterNetEvent('obtenebration:darknessWithinEnd', true)
AddEventHandler('obtenebration:darknessWithinEnd', function(voluntary, returned)
    StopVFX()
    UIBridge.SetPowerActive('DarknessWithin', false)
    if voluntary then
        UIBridge.Toast(('Darkness Within: Recalled. +'  .. tostring(returned or 0) .. ' blood.'), 'info')
    else
        UIBridge.Toast('Darkness Within: Interrupted.', 'warning')
    end
end)

RegisterObtCleanup('DarknessWithin', StopVFX)
