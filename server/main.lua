-- server/main.lua
-- Entry point: power registration, event handler, exports, debug commands.

-- Registry populated by each server/powers/*.lua file
local PowerHandlers = {}

function RegisterObtPower(name, handler)
    PowerHandlers[name] = handler
    if Config.Debug then
        print(('[Obtenebration] Registered power: %s'):format(name))
    end
end

-- ─── Activation Event ─────────────────────────────────────────────────────────

RegisterNetEvent('obtenebration:activate', true)
AddEventHandler('obtenebration:activate', function(powerName, args)
    local src = source
    local handler = PowerHandlers[powerName]

    if not handler then
        TriggerClientEvent('obtenebration:result', src, {
            ok = false, power = powerName, reason = 'unknown_power'
        })
        return
    end

    local result = handler(src, args or {})
    result.power  = powerName

    TriggerClientEvent('obtenebration:result', src, result)

    if Config.Debug then
        print(('[Obtenebration] %s activated %s → ok=%s success=%s botch=%s'):
            format(tostring(src), powerName, tostring(result.ok),
                   tostring(result.success), tostring(result.botch)))
    end
end)

-- ─── Deactivation Event ───────────────────────────────────────────────────────

RegisterNetEvent('obtenebration:deactivate', true)
AddEventHandler('obtenebration:deactivate', function(powerName)
    local src = source
    State.ClearActivePower(src, powerName)
    TriggerClientEvent('obtenebration:deactivated', src, powerName)
end)

-- ─── Exports ──────────────────────────────────────────────────────────────────

exports('HasShadowPlay',     function(src) return State.IsActivePower(src, 'ShadowPlay')      end)
exports('HasShroudOfNight',  function(src) return State.IsActivePower(src, 'ShroudOfNight')   end)
exports('HasArmsOfAbyss',    function(src) return State.IsActivePower(src, 'ArmsOfAbyss')     end)
exports('IsBlackMetamorphosis', function(src) return State.IsActivePower(src, 'BlackMetamorphosis') end)
exports('IsInTenebrousForm', function(src) return State.IsActivePower(src, 'TenebrousForm')   end)
exports('IsInShadowLair',    function(src) return State.IsActivePower(src, 'ShadowLair')      end)
exports('HasShadowTwin',     function(src) return State.IsActivePower(src, 'ShadowTwin')      end)
exports('HasOubliette',      function(src, target)
    local data = State.GetActivePowerData(src, 'Oubliette')
    if not data then return false end
    return data.extra.target == target
end)
exports('IsInShadowWatchtower', function(src) return State.IsActivePower(src, 'ShadowWatchtower') end)

exports('GetActivePowers',   function(src) return State.GetAllActivePowers(src) end)

exports('GetPowerDuration',  function(src, power)
    return State.GetPowerTimeRemaining(src, power)
end)

exports('GetObtenebrRating', function(src)
    return Bridge.GetObtenebrRating(src)
end)

-- ─── Debug Commands ───────────────────────────────────────────────────────────

if Config.Debug then
    RegisterCommand('obt_grant', function(src, args)
        -- Usage: /obt_grant [target_src] [dots]
        -- Sets Obtenebration rating via a bridge stub override stored in state extra.
        -- In production replace with your character editor.
        local target = tonumber(args[1]) or src
        local dots   = tonumber(args[2]) or 9
        State.SetExtra(target, 'debugObtRating', dots)
        print(('[Obtenebration] Granted %d dots to src %d'):format(dots, target))
        Bridge.Notify(target, ('Debug: Obtenebration set to %d dots'):format(dots), 'info')
    end, true)

    RegisterCommand('obt_state', function(src, args)
        local target = tonumber(args[1]) or src
        local powers = State.GetAllActivePowers(target)
        print(('[Obtenebration] Active powers for %d:'):format(target))
        for k, v in pairs(powers) do
            print(('  %s expiry=%s'):format(k, tostring(v.expiry)))
        end
    end, true)
end
