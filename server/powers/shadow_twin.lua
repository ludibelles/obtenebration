-- server/powers/shadow_twin.lua
-- ••••• •• (7 dots)  Shadow Twin
-- Cost: 1 blood.  Roll: Willpower diff 8.
-- Duration: 1 hour per success (or until sunrise).

RegisterObtPower('ShadowTwin', function(src, args)
    local cfg = Config.Powers.ShadowTwin

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ShadowTwin') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ShadowTwin') }
    end
    if State.IsActivePower(src, 'ShadowTwin') then
        return { ok = false, reason = 'already_active' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local wpCur, _ = Bridge.GetWillpower(src)
    local roll = RollPool(wpCur, cfg.rollDiff)

    if roll.botch then
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    local duration  = roll.successes * cfg.hourPerSuccess
    local obtRating = Bridge.GetObtenebrRating(src)

    -- Twin's stats are half the parent's (round down).
    local twinStats = {
        strength  = math.floor(Bridge.GetAttribute(src, 'Strength')  / 2),
        dexterity = math.floor(Bridge.GetAttribute(src, 'Dexterity') / 2),
        stamina   = math.floor(Bridge.GetStamina(src)                / 2),
        obt       = math.floor(obtRating                             / 2),
        wits      = math.floor(Bridge.GetAttribute(src, 'Wits')      / 2),
    }

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    State.SetActivePower(src, 'ShadowTwin', duration, {
        twinStats = twinStats,
        hp        = 7,  -- standard 7 health levels
        maxHp     = 7,
    })
    State.SetCooldown(src, 'ShadowTwin', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'ShadowTwin', true, {
        src       = src,
        coords    = { x = coords.x, y = coords.y, z = coords.z },
        twinStats = twinStats,
        duration  = duration,
    })

    -- Nearby witnesses
    for _, pid in ipairs(GetPlayers()) do
        if tonumber(pid) ~= src then
            local pCoords = GetEntityCoords(GetPlayerPed(pid))
            local dist = #(coords - vector3(pCoords.x, pCoords.y, pCoords.z))
            if dist <= 15.0 then
                Bridge.TriggerCourageRoll(tonumber(pid), cfg.fearCourageDiff, 'shadow_twin')
            end
        end
    end

    return { ok = true, success = true, roll = roll, duration = duration, twinStats = twinStats }
end)

-- Called when the twin takes lethal damage / is killed
RegisterNetEvent('obtenebration:shadowTwinKilled', true)
AddEventHandler('obtenebration:shadowTwinKilled', function()
    local src = source
    local cfg = Config.Powers.ShadowTwin
    State.ClearActivePower(src, 'ShadowTwin')

    -- Parent loses half Willpower points
    local wpCur, _ = Bridge.GetWillpower(src)
    local loss = math.ceil(wpCur / 2)
    -- We can't directly reduce WP via Bridge in every framework; fire an event.
    TriggerClientEvent('obtenebration:willpowerLoss', src, loss)
    Bridge.TriggerRotschreck(src, cfg.rotschreckDiff, 'shadow_twin_killed')
end)
