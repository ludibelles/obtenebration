-- server/powers/black_metamorphosis.lua
-- •••• (4 dots)  Black Metamorphosis
-- Cost: 2 blood.  Roll: Manipulation + Courage diff 7.
-- Failure: blood spent, no transform. Botch: 2 unsoakable lethal damage.

RegisterObtPower('BlackMetamorphosis', function(src, args)
    local cfg = Config.Powers.BlackMetamorphosis

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'BlackMetamorphosis') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'BlackMetamorphosis') }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local pool = Bridge.GetAttribute(src, 'Manipulation') + Bridge.GetCourage(src)
    local roll = RollPool(pool, cfg.rollDiff)

    if roll.botch then
        Bridge.ApplyDamage(src, cfg.botchDamage, 'lethal', true)
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    -- Two-turn transition for lower Generation vampires
    local gen    = Bridge.GetGeneration(src)
    local twoTurn = gen <= cfg.slowGenThreshold

    local obtRating = Bridge.GetObtenebrRating(src)
    local potence   = Bridge.GetPotence(src)
    local celerity  = Bridge.GetCelerity(src)
    local strength  = Bridge.GetAttribute(src, 'Strength')  + potence
    local dexterity = Bridge.GetAttribute(src, 'Dexterity') + celerity
    local stamina   = Bridge.GetStamina(src)
    local fortitude = Bridge.GetFortitude(src)

    local tentacles = {}
    for i = 1, cfg.tentacleCount do
        tentacles[i] = {
            id        = i,
            strength  = strength,
            dexterity = dexterity,
            hp        = 4,
            maxHp     = 4,
            soakPool  = stamina + fortitude,
        }
    end

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    State.SetActivePower(src, 'BlackMetamorphosis', cfg.duration, {
        tentacles = tentacles,
        twoTurn   = twoTurn,
    })
    State.SetCooldown(src, 'BlackMetamorphosis', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'BlackMetamorphosis', true, {
        src       = src,
        coords    = { x = coords.x, y = coords.y, z = coords.z },
        tentacles = tentacles,
        twoTurn   = twoTurn,
        duration  = cfg.duration,
    })

    -- Courage rolls for witnesses
    for _, pid in ipairs(GetPlayers()) do
        if tonumber(pid) ~= src then
            local pCoords = GetEntityCoords(GetPlayerPed(pid))
            local dist = #(coords - vector3(pCoords.x, pCoords.y, pCoords.z))
            if dist <= 20.0 then
                Bridge.TriggerCourageRoll(tonumber(pid), cfg.fearCourageDiff, 'black_metamorphosis')
            end
        end
    end

    return { ok = true, success = true, roll = roll, twoTurn = twoTurn, tentacles = tentacles }
end)
