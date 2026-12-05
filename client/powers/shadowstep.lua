-- client/powers/shadowstep.lua
-- Teleport VFX for Shadowstep (••••• •).

local function PlayTeleportVFX(coords)
    local c  = Config.Particles
    local sm = c.assets.darkSmoke
    -- Brief smoke puff at origin and destination
    Particles.PlayOnce(sm.asset, sm.effect, GetEntityCoords(PlayerPedId()), 0.30)
    Particles.PlayOnce(sm.asset, sm.effect, coords, 0.30)
end

RegisterObtResultHandler('Shadowstep', function(result)
    if result.success and result.dest then
        local ped  = PlayerPedId()
        local dest = result.dest
        PlayTeleportVFX(dest)
        -- Small fade to simulate stepping through shadow
        SetEntityAlpha(ped, 0, false)
        SetEntityCoords(ped, dest.x, dest.y, dest.z, false, false, false, true)
        Wait(150)
        SetEntityAlpha(ped, 255, false)
        UIBridge.Toast('Shadowstep: Stepped through shadow.', 'success')
    elseif result.botch then
        UIBridge.Toast('Shadowstep: Botch — trapped between shadows.', 'error')
    elseif not result.success then
        UIBridge.Toast('Shadowstep: Failed. Cannot step through.', 'warning')
    end
end)

-- Called when another player (or the caster pulling someone) triggers teleport
RegisterObtEffectHandler('Shadowstep', function(active, data)
    if active and data.dest then
        local ped  = PlayerPedId()
        local dest = data.dest
        PlayTeleportVFX(dest)
        SetEntityAlpha(ped, 0, false)
        SetEntityCoords(ped, dest.x, dest.y, dest.z, false, false, false, true)
        Wait(150)
        SetEntityAlpha(ped, 255, false)
    end
end)
