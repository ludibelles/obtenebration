-- client/powers/arms_of_abyss.lua
-- VFX for Arms of the Abyss (•••).

local handles = {}

local function StopVFX()
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
    UIBridge.Effect('tendrils', { active = false })
end

RegisterObtEffectHandler('ArmsOfAbyss', function(active, data)
    if active then
        local tentacles = data.tentacles or {}
        local c         = Config.Particles
        local tip       = c.assets.tentacleTip
        local cCoords   = data.coords or GetEntityCoords(PlayerPedId())

        for i, t in ipairs(tentacles) do
            -- Offset each tentacle tip away from the caster in cardinal directions
            local angle = (i - 1) * (360 / math.max(1, #tentacles)) * (math.pi / 180)
            local off   = t.lengthM or Config.Powers.ArmsOfAbyss.tentacleLengthM
            local h = Particles.PlayLooped(tip.asset, tip.effect, {
                x = cCoords.x + math.cos(angle) * off,
                y = cCoords.y + math.sin(angle) * off,
                z = cCoords.z + 0.5,
            }, 0.2)
            if h then handles[#handles+1] = h end
        end

        UIBridge.SetPowerActive('ArmsOfAbyss', true, Config.Powers.ArmsOfAbyss.duration)
        UIBridge.Effect('tendrils', { active = true, count = #tentacles })
    else
        StopVFX()
        UIBridge.SetPowerActive('ArmsOfAbyss', false)
    end
end)

RegisterObtResultHandler('ArmsOfAbyss', function(result)
    if result.success then
        UIBridge.Toast(('Arms of the Abyss: %d tentacle(s) conjured.'):format(
            result.roll and result.roll.successes or 0), 'success')
    end
end)

RegisterObtCleanup('ArmsOfAbyss', StopVFX)
