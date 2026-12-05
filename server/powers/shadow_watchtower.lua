-- server/powers/shadow_watchtower.lua
-- ••••• ••• (8 dots)  Shadow Watchtower
-- Advanced Tenebrous Form. Cost: 3 blood. No roll stated.
-- Merges with shadow; can shift to other shadows; immune to damage except sunlight.

RegisterObtPower('ShadowWatchtower', function(src, args)
    local cfg = Config.Powers.ShadowWatchtower

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShadowWatchtower') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShadowWatchtower') }
    end
    -- Toggle off
    if State.IsActivePower(src, 'ShadowWatchtower') then
        State.ClearActivePower(src, 'ShadowWatchtower')
        TriggerClientEvent('obtenebration:effect', -1, 'ShadowWatchtower', false, { src = src })
        return { ok = true, success = true, toggled = 'off' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    -- Requires nearby shadow – validated client-side; server records state.
    State.SetActivePower(src, 'ShadowWatchtower', nil, {
        anchorCoords = { x = coords.x, y = coords.y, z = coords.z },
    })
    State.SetCooldown(src, 'ShadowWatchtower', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'ShadowWatchtower', true, {
        src    = src,
        coords = { x = coords.x, y = coords.y, z = coords.z },
    })

    return { ok = true, success = true }
end)

-- Shift to another shadow
RegisterNetEvent('obtenebration:watchtowerShift', true)
AddEventHandler('obtenebration:watchtowerShift', function(destCoords)
    local src  = source
    if not State.IsActivePower(src, 'ShadowWatchtower') then return end
    if not destCoords then
        -- No destination shadow: return to physical form
        State.ClearActivePower(src, 'ShadowWatchtower')
        TriggerClientEvent('obtenebration:effect', -1, 'ShadowWatchtower', false, { src = src })
        return
    end
    -- Update anchor
    local data = State.GetActivePowerData(src, 'ShadowWatchtower')
    if data then
        data.extra.anchorCoords = destCoords
    end
    TriggerClientEvent('obtenebration:effect', src, 'ShadowWatchtower', 'shift', {
        dest = destCoords
    })
end)
