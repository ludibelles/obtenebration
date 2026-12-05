-- server/powers/shadow_lair.lua
-- ••••• •• (7 dots)  Shadow Lair
-- Extends Shadowstep: pause mid-step in a dark realm.
-- Cost: 1 blood to enter, 1/hour to stay.

RegisterObtPower('ShadowLair', function(src, args)
    local cfg = Config.Powers.ShadowLair

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShadowLair') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShadowLair') }
    end
    if State.IsActivePower(src, 'ShadowLair') then
        return { ok = false, reason = 'already_active' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCostDelay) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    State.SetActivePower(src, 'ShadowLair', 3600, {
        entryCoords = { x = coords.x, y = coords.y, z = coords.z },
        hours       = 0,
        companions  = args.companions or {},
    })
    State.SetCooldown(src, 'ShadowLair', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', src, 'ShadowLair', true, {
        coords = { x = coords.x, y = coords.y, z = coords.z },
    })

    return { ok = true, success = true }
end)

-- Extend stay by one hour
RegisterNetEvent('obtenebration:shadowLairExtend', true)
AddEventHandler('obtenebration:shadowLairExtend', function()
    local src  = source
    local cfg  = Config.Powers.ShadowLair
    local data = State.GetActivePowerData(src, 'ShadowLair')
    if not data then
        Bridge.Notify(src, 'You are not in the Shadow Lair.', 'error')
        return
    end
    local hours = data.extra.hours or 0
    if hours + 1 >= cfg.maxHours then
        Bridge.Notify(src, 'Maximum time in Shadow Lair reached. Exiting.', 'warning')
        State.ClearActivePower(src, 'ShadowLair')
        TriggerClientEvent('obtenebration:effect', src, 'ShadowLair', false, {})
        return
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCostHour) then
        Bridge.Notify(src, 'Insufficient blood to remain in Shadow Lair. Exiting.', 'warning')
        State.ClearActivePower(src, 'ShadowLair')
        TriggerClientEvent('obtenebration:effect', src, 'ShadowLair', false, {})
        return
    end
    data.extra.hours = hours + 1
    -- Refresh 1-hour timer
    State.SetActivePower(src, 'ShadowLair', 3600, data.extra)
    Bridge.Notify(src, 'Shadow Lair extended by 1 hour.', 'info')
end)

-- Exit to a different shadow (requires Dex + Occult roll)
RegisterNetEvent('obtenebration:shadowLairExit', true)
AddEventHandler('obtenebration:shadowLairExit', function(destCoords)
    local src  = source
    local cfg  = Config.Powers.Shadowstep  -- uses same roll as Shadowstep
    local data = State.GetActivePowerData(src, 'ShadowLair')
    if not data then return end

    local sameEntry = not destCoords  -- no roll needed if returning to entry
    if sameEntry then
        State.ClearActivePower(src, 'ShadowLair')
        TriggerClientEvent('obtenebration:effect', src, 'ShadowLair', false,
            { dest = data.extra.entryCoords })
        return
    end

    local pool = Bridge.GetAttribute(src, 'Dexterity') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, cfg.rollDiff)

    if roll.botch then
        Bridge.OnShadowstepBotch(src, cfg.botchHook)
        State.ClearActivePower(src, 'ShadowLair')
        TriggerClientEvent('obtenebration:effect', src, 'ShadowLair', false, {})
        return
    end
    if roll.successes == 0 then
        -- Failure: cannot exit to different shadow, still inside
        Bridge.Notify(src, 'Failed to find a shadow to exit through. Still trapped.', 'warning')
        return
    end

    State.ClearActivePower(src, 'ShadowLair')
    TriggerClientEvent('obtenebration:effect', src, 'ShadowLair', false, { dest = destCoords, roll = roll })
end)
