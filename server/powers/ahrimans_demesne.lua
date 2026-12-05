-- server/powers/ahrimans_demesne.lua
-- ••••• •••• (9 dots)  Ahriman's Demesne
-- Cost: 2 Willpower.  Channel 3 turns.  Roll: Manipulation + Occult diff 6.
-- Each success = 1 health level of damage to everyone in 50 ft radius.
-- Aggravated for vampires, lethal for others.
-- Config.Powers.AhrimansDemesne.affectCaster controls whether caster is included.

RegisterObtPower('AhrimansDemesne', function(src, args)
    local cfg = Config.Powers.AhrimansDemesne

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'AhrimansDemesne') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'AhrimansDemesne') }
    end
    -- Channelling phase: client sends this after 3 turns.
    -- We validate here and apply damage.
    if not Bridge.SpendWillpower(src, cfg.willpowerCost) then
        return { ok = false, reason = 'insufficient_willpower' }
    end

    local pool = Bridge.GetAttribute(src, 'Manipulation') + Bridge.GetAbility(src, 'Occult')
    local roll = RollPool(pool, cfg.rollDiff)

    if roll.botch then
        return { ok = true, success = false, botch = true, roll = roll }
    end
    if roll.successes == 0 then
        return { ok = true, success = false, roll = roll }
    end

    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    local dmgLevels = roll.successes  -- each success = 1 health level

    -- Apply to all players in radius
    for _, pid in ipairs(GetPlayers()) do
        local pidNum = tonumber(pid)
        if cfg.affectCaster or pidNum ~= src then
            local pCoords = GetEntityCoords(GetPlayerPed(pidNum))
            local dist = #(coords - vector3(pCoords.x, pCoords.y, pCoords.z))
            if dist <= cfg.radiusM then
                -- Vampires: aggravated. Others: lethal.
                -- We rely on the bridge to know what kind of entity the target is.
                -- As a conservative default, we apply lethal and let the bridge/GM decide.
                Bridge.ApplyDamage(pidNum, dmgLevels, 'aggravated', false)
            end
        end
    end

    State.SetCooldown(src, 'AhrimansDemesne', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'AhrimansDemesne', true, {
        src      = src,
        coords   = { x = coords.x, y = coords.y, z = coords.z },
        radius   = cfg.radiusM,
        dmg      = dmgLevels,
    })

    return { ok = true, success = true, roll = roll, dmgLevels = dmgLevels }
end)
