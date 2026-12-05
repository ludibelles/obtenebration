-- server/powers/shadowstep.lua
-- ••••• • (6 dots)  Shadowstep
-- Cost: none.  Roll: Dexterity + Occult (difficulty UNSPECIFIED IN SOURCE, default 7).
-- Teleports caster to target shadow within 50 ft.

RegisterObtPower('Shadowstep', function(src, args)
    local cfg = Config.Powers.Shadowstep

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'Shadowstep') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'Shadowstep') }
    end

    local pool = Bridge.GetAttribute(src, 'Dexterity') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, cfg.rollDiff)

    local ped       = GetPlayerPed(src)
    local cCoords   = GetEntityCoords(ped)
    local destCoords = {
        x = tonumber(args.x) or cCoords.x,
        y = tonumber(args.y) or cCoords.y,
        z = tonumber(args.z) or cCoords.z,
    }

    local dist = #(cCoords - vector3(destCoords.x, destCoords.y, destCoords.z))
    if dist > cfg.maxRangeM then
        return { ok = false, reason = 'out_of_range', maxRange = cfg.maxRangeM }
    end

    if roll.botch then
        Bridge.OnShadowstepBotch(src, cfg.botchHook)
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    State.SetCooldown(src, 'Shadowstep', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', src, 'Shadowstep', true, {
        dest = destCoords,
    })

    return { ok = true, success = true, roll = roll, dest = destCoords }
end)

-- Pull another individual (Strength + Occult)
RegisterObtPower('ShadowstepPull', function(src, args)
    local cfg    = Config.Powers.Shadowstep
    local target = tonumber(args.target)

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if not target or not GetPlayerName(target) then
        return { ok = false, reason = 'invalid_target' }
    end

    local pool = Bridge.GetAttribute(src, 'Strength') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, cfg.rollDiff)

    if roll.botch then
        Bridge.OnShadowstepBotch(src, cfg.botchHook)
        Bridge.OnShadowstepBotch(target, cfg.botchHook)
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    local cPed      = GetPlayerPed(src)
    local cCoords   = GetEntityCoords(cPed)
    local destCoords = {
        x = tonumber(args.x) or cCoords.x,
        y = tonumber(args.y) or cCoords.y,
        z = tonumber(args.z) or cCoords.z,
    }

    TriggerClientEvent('obtenebration:effect', target, 'Shadowstep', true, {
        dest = destCoords,
    })

    return { ok = true, success = true, roll = roll, target = target, dest = destCoords }
end)
