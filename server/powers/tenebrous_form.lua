-- server/powers/tenebrous_form.lua
-- ••••• (5 dots)  Tenebrous Form
-- Cost: 3 blood.  Roll: none stated.
-- Becomes inky amoeboid shadow; immune to physical; mental Disciplines usable.

RegisterObtPower('TenebrousForm', function(src, args)
    local cfg = Config.Powers.TenebrousForm

    if Bridge.GetObtenebrRating(src) < cfg.dots then
        return { ok = false, reason = 'insufficient_dots' }
    end
    if State.IsOnCooldown(src, 'TenebrousForm') then
        return { ok = false, reason = 'cooldown',
                 remaining = State.GetCooldownRemaining(src, 'TenebrousForm') }
    end
    -- Toggle off
    if State.IsActivePower(src, 'TenebrousForm') then
        State.ClearActivePower(src, 'TenebrousForm')
        TriggerClientEvent('obtenebration:effect', -1, 'TenebrousForm', false, { src = src })
        return { ok = true, success = true, toggled = 'off' }
    end
    if not Bridge.SpendBloodPoints(src, cfg.bloodCost) then
        return { ok = false, reason = 'insufficient_blood' }
    end

    -- Generation determines turns to transition: handled client-side animation;
    -- server just records the state.
    local gen = Bridge.GetGeneration(src)
    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)

    State.SetActivePower(src, 'TenebrousForm', nil)  -- indefinite until dismissed
    State.SetCooldown(src, 'TenebrousForm', cfg.cooldown)

    TriggerClientEvent('obtenebration:effect', -1, 'TenebrousForm', true, {
        src    = src,
        coords = { x = coords.x, y = coords.y, z = coords.z },
        gen    = gen,
    })

    -- Witnesses make Courage rolls
    for _, pid in ipairs(GetPlayers()) do
        if tonumber(pid) ~= src then
            local pCoords = GetEntityCoords(GetPlayerPed(pid))
            local dist = #(coords - vector3(pCoords.x, pCoords.y, pCoords.z))
            if dist <= 20.0 then
                Bridge.TriggerCourageRoll(tonumber(pid), cfg.fearCourageDiff, 'tenebrous_form')
            end
        end
    end

    return { ok = true, success = true }
end)
