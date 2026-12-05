-- server/powers/shroud_of_night.lua
-- •• (2 dots)  Shroud of Night
-- Cost: 1 blood if outside line of sight.  Roll: Manipulation + Occult diff 7 (+2 outside LoS).

RegisterObtPower('ShroudOfNight', function(src, args)
    local cfg  = Config.Powers.ShroudOfNight
    local losBlocked = args.outsideLoS == true

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShroudOfNight') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShroudOfNight') }
    end

    local bloodNeeded = losBlocked and cfg.bloodCostLoS or cfg.bloodCost
    if bloodNeeded > 0 and not Bridge.SpendBloodPoints(src, bloodNeeded) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local diff = cfg.rollDiff + (losBlocked and cfg.rollDiffLoSAdd or 0)
    local pool = Bridge.GetAttribute(src, 'Manipulation') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, diff)

    if roll.botch then
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    -- Diameter doubles per extra success (caster may voluntarily reduce)
    local diameter = cfg.baseDiameter * (2 ^ (roll.successes - 1))
    if args.reduceDiameter then
        diameter = math.max(cfg.baseDiameter, math.min(diameter,
            tonumber(args.reduceDiameter) or diameter))
    end

    -- Target coords: provided by client or caster position
    local ped       = GetPlayerPed(src)
    local cCoords   = GetEntityCoords(ped)
    local targetX   = tonumber(args.x) or cCoords.x
    local targetY   = tonumber(args.y) or cCoords.y
    local targetZ   = tonumber(args.z) or cCoords.z
    local tCoords   = vector3(targetX, targetY, targetZ)

    -- Validate range
    local dist = #(cCoords - tCoords)
    if dist > cfg.maxRange then
        return { ok = false, reason = 'out_of_range', maxRange = cfg.maxRange }
    end

    State.SetActivePower(src, 'ShroudOfNight', nil, {
        coords   = { x = tCoords.x, y = tCoords.y, z = tCoords.z },
        diameter = diameter,
    })
    State.SetCooldown(src, 'ShroudOfNight', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'ShroudOfNight', true, {
        src      = src,
        coords   = { x = tCoords.x, y = tCoords.y, z = tCoords.z },
        diameter = diameter,
        successes = roll.successes,
    })

    -- Courage checks for anyone inside the cloud at spawn
    for _, pid in ipairs(GetPlayers()) do
        local pPed    = GetPlayerPed(pid)
        local pCoords = GetEntityCoords(pPed)
        local d = #(tCoords - vector3(pCoords.x, pCoords.y, pCoords.z))
        if d <= (diameter / 2) then
            Bridge.TriggerCourageRoll(tonumber(pid), cfg.fearCourageDiff, 'shroud_of_night')
        end
    end

    return { ok = true, success = true, roll = roll, diameter = diameter,
             coords = { x = tCoords.x, y = tCoords.y, z = tCoords.z } }
end)
