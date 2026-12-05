-- server/powers/shadow_perspective.lua
-- ••••• • (6 dots)  Shadow Perspective
-- Cost: 1 blood per sense moved.  Roll: Perception + Awareness diff 9 (unseen area only).

RegisterObtPower('ShadowPerspective', function(src, args)
    local cfg    = Config.Powers.ShadowPerspective
    local senses = tonumber(args.senses) or 1   -- number of senses being moved
    local unseen = args.unseen == true

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShadowPerspective') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShadowPerspective') }
    end
    senses = math.max(1, math.min(5, senses))  -- cap at 5 (all senses)
    local bloodCost = senses * cfg.bloodCostPerSense
    if not Bridge.SpendBloodPoints(src, bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local roll = nil
    if unseen then
        local pool = Bridge.GetAttribute(src, 'Perception') + Bridge.GetAbility(src, 'Awareness')
        roll = RollPool(pool, cfg.rollDiff)
        if roll.successes == 0 then
            -- Blood is still spent per SPEC
            return { ok = true, success = false, roll = roll }
        end
    end

    local targetCoords = {
        x = tonumber(args.tx) or 0,
        y = tonumber(args.ty) or 0,
        z = tonumber(args.tz) or 0,
    }

    -- Validate distance (must be within maxRange and have shadow – client validates shadow presence)
    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    local dist   = #(coords - vector3(targetCoords.x, targetCoords.y, targetCoords.z))
    if dist > cfg.maxRange then
        return { ok = false, reason = 'out_of_range', maxRange = cfg.maxRange }
    end

    local allSenses = senses >= 5
    State.SetActivePower(src, 'ShadowPerspective', nil, {
        targetCoords = targetCoords,
        senses       = senses,
        allSenses    = allSenses,
    })
    State.SetCooldown(src, 'ShadowPerspective', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', src, 'ShadowPerspective', true, {
        targetCoords = targetCoords,
        senses       = senses,
        allSenses    = allSenses,
    })

    return { ok = true, success = true, roll = roll, senses = senses, targetCoords = targetCoords }
end)
