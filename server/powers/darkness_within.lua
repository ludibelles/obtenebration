-- server/powers/darkness_within.lua
-- ••••• • (6 dots)  The Darkness Within
-- Cost: 1 blood.  Roll: Willpower diff 6.
-- Siphons 1 blood/turn from target; caster gets half back on recall.

RegisterObtPower('DarknessWithin', function(src, args)
    local cfg    = Config.Powers.DarknessWithin
    local target = tonumber(args.target)

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if not target or not GetPlayerName(target) then
        return { ok = false, reason = 'invalid_target' }
    end
    if State.IsOnCooldown(src, 'DarknessWithin') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'DarknessWithin') }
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

    State.SetActivePower(src, 'DarknessWithin', nil, {
        target     = target,
        siphoned   = 0,
    })
    State.SetCooldown(src, 'DarknessWithin', cfg.cooldown)

    -- Per-turn drain loop
    local function DrainLoop()
        CreateThread(function()
            while State.IsActivePower(src, 'DarknessWithin') do
                Wait(1000)  -- 1 real second ≈ 1 turn for FiveM purposes
                local d = State.GetActivePowerData(src, 'DarknessWithin')
                if not d then break end

                -- Target resists
                local targetStamina = Bridge.GetStamina(target)
                local resistRoll    = RollPool(math.max(1, targetStamina), cfg.resistDiff)
                if resistRoll.successes > 0 then
                    -- Target broke free
                    Bridge.Notify(src, 'Target resisted the Darkness Within.', 'warning')
                    Bridge.Notify(target, 'You resisted the Darkness Within.', 'info')
                    State.ClearActivePower(src, 'DarknessWithin')
                    TriggerClientEvent('obtenebration:darknessWithinEnd', src, false)
                    break
                end

                -- Drain blood from target
                local drained = Bridge.SpendBloodPoints(target, cfg.bloodDrainPerTurn) and cfg.bloodDrainPerTurn or 0
                d.extra.siphoned = (d.extra.siphoned or 0) + drained
            end
        end)
    end
    DrainLoop()

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    TriggerClientEvent('obtenebration:effect', src, 'DarknessWithin', true, {
        target = target,
        coords = { x = coords.x, y = coords.y, z = coords.z },
    })

    return { ok = true, success = true, roll = roll, target = target }
end)

-- Recall: caster manually ends the power
RegisterNetEvent('obtenebration:darknessWithinRecall', true)
AddEventHandler('obtenebration:darknessWithinRecall', function()
    local src  = source
    local cfg  = Config.Powers.DarknessWithin
    local data = State.GetActivePowerData(src, 'DarknessWithin')
    if not data then return end

    local siphoned = data.extra.siphoned or 0
    local returned = math.ceil(siphoned * cfg.bloodReturnRatio)
    if returned > 0 then
        Bridge.AddBloodPoints(src, returned)
    end

    State.ClearActivePower(src, 'DarknessWithin')
    TriggerClientEvent('obtenebration:darknessWithinEnd', src, true, returned)
end)

-- Interrupted by attack
RegisterNetEvent('obtenebration:darknessWithinInterrupt', true)
AddEventHandler('obtenebration:darknessWithinInterrupt', function()
    local src  = source
    local data = State.GetActivePowerData(src, 'DarknessWithin')
    if not data then return end
    State.ClearActivePower(src, 'DarknessWithin')
    TriggerClientEvent('obtenebration:darknessWithinEnd', src, false)
end)
