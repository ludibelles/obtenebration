-- server/powers/shadow_play.lua
-- • (1 dot)  Shadow Play
-- Cost: 1 blood.  Roll: none.
-- Effect: passive bonuses/penalties, fear aura, lasts one scene.

RegisterObtPower('ShadowPlay', function(src, args)
    local cfg = Config.Powers.ShadowPlay

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShadowPlay') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShadowPlay') }
    end
    -- Toggle off if already active
    if State.IsActivePower(src, 'ShadowPlay') then
        State.ClearActivePower(src, 'ShadowPlay')
        TriggerClientEvent('obtenebration:effect', src, 'ShadowPlay', false)
        return { ok = true, success = true, toggled = 'off' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    State.SetActivePower(src, 'ShadowPlay', cfg.sceneDuration)
    State.SetCooldown(src, 'ShadowPlay', cfg.cooldown)

    -- Notify caster client and all nearby clients for fear aura VFX
    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    TriggerClientEvent('obtenebration:effect', src, 'ShadowPlay', true, { coords = coords })
    -- Nearby players trigger Courage checks server-side
    for _, pid in ipairs(GetPlayers()) do
        if tonumber(pid) ~= src then
            local otherPed    = GetPlayerPed(pid)
            local otherCoords = GetEntityCoords(otherPed)
            local dist = #(vector3(coords.x, coords.y, coords.z) -
                          vector3(otherCoords.x, otherCoords.y, otherCoords.z))
            if dist <= cfg.fearRadius then
                Bridge.TriggerCourageRoll(tonumber(pid), cfg.fearCourageDiff, 'shadow_play')
            end
        end
    end

    return { ok = true, success = true, duration = cfg.sceneDuration }
end)
