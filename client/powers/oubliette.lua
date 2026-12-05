-- client/powers/oubliette.lua
-- VFX for Oubliette (••••• •••).
-- Target appears as a dense shadow patch.

local handles = {}

local function StopVFX()
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('Oubliette', function(active, data)
    if active then
        local localSrc = GetPlayerServerId(PlayerId())
        if data.src == localSrc or data.target == localSrc then
            local c  = Config.Particles
            local sm = c.assets.darkSmoke
            local coords = data.coords or GetEntityCoords(PlayerPedId())
            -- Dense shadow patch at target location
            for _, off in ipairs({ {0,0,0}, {0.3,0,0}, {-0.3,0,0} }) do
                local h = Particles.PlayLooped(sm.asset, sm.effect,
                    { x = coords.x + off[1], y = coords.y + off[2],
                      z = coords.z + off[3] }, 0.28)
                if h then handles[#handles+1] = h end
            end
        end
        if data.target == localSrc then
            -- Target is trapped: freeze in place
            FreezeEntityPosition(PlayerPedId(), true)
            UIBridge.Toast('You have been imprisoned in an Oubliette!', 'error')
        else
            UIBridge.SetPowerActive('Oubliette', true)
        end
    else
        StopVFX()
        local localSrc = GetPlayerServerId(PlayerId())
        if data.target == localSrc then
            FreezeEntityPosition(PlayerPedId(), false)
            UIBridge.Toast('The Oubliette releases you.', 'info')
        else
            UIBridge.SetPowerActive('Oubliette', false)
        end
    end
end)

RegisterObtResultHandler('Oubliette', function(result)
    if result.success then
        UIBridge.Toast(('Oubliette: Target imprisoned (%ds air).'):format(
            result.suffocateSeconds or 0), 'success')
    end
end)

RegisterObtCleanup('Oubliette', function()
    StopVFX()
    FreezeEntityPosition(PlayerPedId(), false)
end)
