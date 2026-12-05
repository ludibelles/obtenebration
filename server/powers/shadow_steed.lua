-- server/powers/shadow_steed.lua
-- ••••• • (6 dots)  Shadow Steed
-- Cost: 1 blood.  Roll: Charisma + Occult diff 7.
-- Conjures a shadow horse; lasts until sunrise.

RegisterObtPower('ShadowSteed', function(src, args)
    local cfg = Config.Powers.ShadowSteed

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShadowSteed') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShadowSteed') }
    end
    -- One steed at a time
    if State.IsActivePower(src, 'ShadowSteed') then
        return { ok = false, reason = 'already_active' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local pool = Bridge.GetAttribute(src, 'Charisma') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, cfg.rollDiff)

    if roll.botch then
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    -- Steed lasts until sunrise; we store it without expiry and
    -- have the client handle sunrise dismissal via event.
    State.SetActivePower(src, 'ShadowSteed', nil, { summoned = GetGameTimer() / 1000 })
    State.SetCooldown(src, 'ShadowSteed', cfg.cooldown)

    -- Fire bridge hook for Tenebrous Avatar effect (UNSPECIFIED IN SOURCE)
    Bridge.OnTenebrousAvatarEffect(src, cfg.tenebrousAvatarHook)

    TriggerClientEvent('obtenebration:effect', src, 'ShadowSteed', true, {
        coords = { x = coords.x, y = coords.y, z = coords.z },
    })

    return { ok = true, success = true, roll = roll }
end)
