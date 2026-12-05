-- client/powers/tenebrous_form.lua
-- VFX for Tenebrous Form (•••••).
-- Makes the caster's ped near-transparent and spawns a shadow wisp cloud.

local handles = {}

local function StopVFX()
    local ped = PlayerPedId()
    SetEntityAlpha(ped, 255, false)
    SetEntityCollision(ped, true, true)
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('TenebrousForm', function(active, data)
    local localSrc = GetPlayerServerId(PlayerId())
    if data.src ~= localSrc then return end

    if active then
        local ped    = PlayerPedId()
        local coords = GetEntityCoords(ped)
        -- Fade to shadow
        CreateThread(function()
            for alpha = 255, 60, -5 do
                SetEntityAlpha(ped, alpha, false)
                Wait(40)
            end
        end)
        -- Remove physical collision (caster can still move; combat is role-played)
        SetEntityCollision(ped, false, false)

        local c  = Config.Particles
        local sm = c.assets.darkSmoke
        -- Surround ped with gentle dark smoke (behind/below, not on camera)
        local offsets = {
            { 0.0, -0.5, 0.2 }, { 0.4, -0.4, 0.4 }, { -0.4, -0.4, 0.4 }
        }
        for _, off in ipairs(offsets) do
            local h = Particles.PlayLooped(sm.asset, sm.effect,
                { x = coords.x + off[1], y = coords.y + off[2], z = coords.z + off[3] }, 0.20)
            if h then handles[#handles+1] = h end
        end

        UIBridge.SetPowerActive('TenebrousForm', true)
    else
        StopVFX()
        UIBridge.SetPowerActive('TenebrousForm', false)
    end
end)

RegisterObtResultHandler('TenebrousForm', function(result)
    if result.toggled == 'off' then
        UIBridge.Toast('Tenebrous Form: Dismissed.', 'info')
    elseif result.success then
        UIBridge.Toast('Tenebrous Form: You dissolve into shadow.', 'success')
    end
end)

RegisterObtCleanup('TenebrousForm', StopVFX)
