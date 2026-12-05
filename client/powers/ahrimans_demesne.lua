-- client/powers/ahrimans_demesne.lua
-- VFX and channel logic for Ahriman's Demesne (••••• ••••).
-- Client manages the 3-turn channel indicator and sends result to server.

local channelThread = nil
local handles       = {}

local function StopVFX()
    if channelThread then
        channelThread = false
    end
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('AhrimansDemesne', function(active, data)
    if active then
        local c  = Config.Particles
        local sm = c.assets.darkSmoke
        local coords = data.coords or GetEntityCoords(PlayerPedId())
        local r  = data.radius or Config.Powers.AhrimansDemesne.radiusM

        -- Radiating darkness
        for _, off in ipairs({{ 0,0,0.3 },{ r*.5,0,0.3 },{ -r*.5,0,0.3 },{ 0,r*.5,0.3 },{ 0,-r*.5,0.3 }}) do
            local h = Particles.PlayLooped(sm.asset, sm.effect,
                { x = coords.x + off[1], y = coords.y + off[2], z = coords.z + off[3] }, 0.30)
            if h then handles[#handles+1] = h end
        end
        UIBridge.Toast(('Ahriman\'s Demesne: %d damage levels in %.0f m!'):format(
            data.dmg or 0, r), 'success')

        -- Auto-cleanup after 3 seconds
        CreateThread(function()
            Wait(3000)
            StopVFX()
        end)
    end
end)

-- Channel flow: NUI triggers activate after client counts 3 turns
RegisterNUICallback('ahrimansChannel', function(data, cb)
    -- Begins channel phase; after channelTurns the NUI calls 'activate'
    UIBridge.Toast('Ahriman\'s Demesne: Channelling darkness…', 'warning')
    cb({})
end)

RegisterObtResultHandler('AhrimansDemesne', function(result)
    if result.success then
        UIBridge.Toast(('Ahriman\'s Demesne: %d health levels dealt!'):format(
            result.dmgLevels or 0), 'success')
    elseif result.botch then
        UIBridge.Toast('Ahriman\'s Demesne: Botch!', 'error')
    end
end)

RegisterObtCleanup('AhrimansDemesne', StopVFX)
