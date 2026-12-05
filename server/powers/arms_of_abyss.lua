-- server/powers/arms_of_abyss.lua
-- ••• (3 dots)  Arms of the Abyss
-- Cost: 1 blood.  Roll: Manipulation + Occult diff 7 (simple roll).
-- Successes = number of tentacles.

RegisterObtPower('ArmsOfAbyss', function(src, args)
    local cfg  = Config.Powers.ArmsOfAbyss

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'ArmsOfAbyss') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'ArmsOfAbyss') }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    local pool = Bridge.GetAttribute(src, 'Manipulation') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, cfg.rollDiff)

    if roll.botch then
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    local obtRating = Bridge.GetObtenebrRating(src)
    local potence   = Bridge.GetPotence(src)
    local celerity  = Bridge.GetCelerity(src)
    local stamina   = Bridge.GetStamina(src)
    local fortitude = Bridge.GetFortitude(src)

    -- Build tentacle stat blocks
    local tentacles = {}
    for i = 1, roll.successes do
        tentacles[i] = {
            id       = i,
            strength = obtRating + potence,
            dexterity = obtRating + celerity,
            lengthM  = cfg.tentacleLengthM,
            hp       = cfg.tentacleHealth,
            maxHp    = cfg.tentacleHealth,
            soakPool = stamina + fortitude,
            target   = nil,
        }
    end

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    State.SetActivePower(src, 'ArmsOfAbyss', cfg.duration, {
        tentacles = tentacles,
        coords    = { x = coords.x, y = coords.y, z = coords.z },
    })
    State.SetCooldown(src, 'ArmsOfAbyss', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'ArmsOfAbyss', true, {
        src       = src,
        coords    = { x = coords.x, y = coords.y, z = coords.z },
        tentacles = tentacles,
        duration  = cfg.duration,
    })

    return { ok = true, success = true, roll = roll, tentacles = tentacles }
end)

-- Upgrade a tentacle (spend blood to raise Str, Dex, or extend length)
RegisterNetEvent('obtenebration:armUpgrade', true)
AddEventHandler('obtenebration:armUpgrade', function(tentacleId, stat)
    local src = source
    local cfg = Config.Powers.ArmsOfAbyss
    local data = State.GetActivePowerData(src, 'ArmsOfAbyss')
    if not data then return end

    if not Bridge.SpendBloodPoints(src, cfg.upgradeCost) then
        Bridge.Notify(src, 'Insufficient blood for tentacle upgrade.', 'error')
        return
    end

    local t = data.extra.tentacles[tentacleId]
    if not t then return end

    if stat == 'strength' then
        t.strength = t.strength + 1
    elseif stat == 'dexterity' then
        t.dexterity = t.dexterity + 1
    elseif stat == 'length' then
        t.lengthM = t.lengthM + Config.Powers.ArmsOfAbyss.tentacleLengthM
    end

    TriggerClientEvent('obtenebration:armUpgraded', src, tentacleId, stat, t)
end)
