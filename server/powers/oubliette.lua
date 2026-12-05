-- server/powers/oubliette.lua
-- ••••• ••• (8 dots)  Oubliette
-- Cost: 1 blood.  Contested: Wits + Larceny vs target's Dexterity + Occult, diff 7.
-- Traps one target in a pocket shadow. No air; mortals suffocate.

RegisterObtPower('Oubliette', function(src, args)
    local cfg    = Config.Powers.Oubliette
    local target = tonumber(args.target)

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'Oubliette') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'Oubliette') }
    end
    if State.IsActivePower(src, 'Oubliette') then
        return { ok = false, reason = 'already_active' }  -- one at a time
    end
    if not target or not GetPlayerName(target) then
        return { ok = false, reason = 'invalid_target' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    -- Caster roll
    local castPool = Bridge.GetAttribute(src, 'Wits') + Bridge.GetAbility(src, 'Larceny')
    local castRoll = RollPool(castPool, cfg.rollDiff)

    -- Target roll
    local targPool = Bridge.GetAttribute(target, 'Dexterity') + Bridge.GetAbility(target, 'Occult')
    local targRoll = RollPool(targPool, cfg.rollDiff)

    local won = castRoll.successes > targRoll.successes

    if castRoll.botch then
        return { ok = true, success = false, botch = true, roll = castRoll, targetRoll = targRoll }
    end
    if not won then
        return { ok = true, success = false, roll = castRoll, targetRoll = targRoll }
    end

    local ped       = GetPlayerPed(src)
    local coords    = GetEntityCoords(ped)
    local tStamina  = Bridge.GetStamina(target)
    -- Mortals suffocate in Stamina minutes.
    -- We store this duration but do not auto-kill; GM oversight via expire event.
    local suffocateSeconds = tStamina * 60

    State.SetActivePower(src, 'Oubliette', nil, {
        target           = target,
        suffocateSeconds = suffocateSeconds,
        trapped          = GetGameTimer() / 1000,
    })
    State.SetCooldown(src, 'Oubliette', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'Oubliette', true, {
        src      = src,
        target   = target,
        coords   = { x = coords.x, y = coords.y, z = coords.z },
        suffocateSeconds = suffocateSeconds,
    })

    return {
        ok = true, success = true,
        roll = castRoll, targetRoll = targRoll,
        target = target, suffocateSeconds = suffocateSeconds,
    }
end)

-- Release (caster voluntarily ends it)
RegisterNetEvent('obtenebration:oublietteRelease', true)
AddEventHandler('obtenebration:oublietteRelease', function()
    local src  = source
    local data = State.GetActivePowerData(src, 'Oubliette')
    if not data then return end
    local target = data.extra.target
    State.ClearActivePower(src, 'Oubliette')
    TriggerClientEvent('obtenebration:effect', -1, 'Oubliette', false, {
        src = src, target = target
    })
end)
