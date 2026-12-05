-- server/main.lua
-- Entry point: power registration, event handler, exports, dev/test commands.

-- Registry populated by each server/powers/*.lua file
local PowerHandlers = {}

function RegisterObtPower(name, handler)
    PowerHandlers[name] = handler
    if Config.Debug then
        print(('[Obtenebration] Registered power: %s'):format(name))
    end
end

-- ─── Activation Event ───────────────────────────────────────────────────────────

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

-- ─── Exports ─────────────────────────────────────────────────────────────────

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

-- ─── Dev / Test Commands ────────────────────────────────────────────────────────
--
-- All commands require the ACE permission `command.<name>`.
-- Grant via server.cfg:  add_ace group.admin command.obt_test allow
--                        add_ace group.admin command.obt_powers allow
--                        add_ace group.admin command.obt_grant allow
--                        add_ace group.admin command.obt_deactivate allow
--                        add_ace group.admin command.obt_state allow
--
-- obt_test bypasses ALL resource checks (blood, WP, cooldown, dot rating)
-- so any power can be tested immediately regardless of character state.
-- ───────────────────────────────────────────────────────────────────────────

-- Build sensible default args for powers that need them.
local function BuildTestArgs(src, power, cmdArgs)
    local ped    = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    local extra  = {}
    -- cmdArgs[2] = optional target src, cmdArgs[3..] = optional x y z offsets
    local targetSrc = tonumber(cmdArgs[2]) or src

    if power == 'ShroudOfNight' then
        -- Place cloud 4 m in front of the caster
        extra = { x = coords.x + 4.0, y = coords.y, z = coords.z }
    elseif power == 'DarknessWithin' then
        extra = { target = targetSrc }
    elseif power == 'ShadowPerspective' then
        -- Shift 1 sense to a point 10 m ahead
        extra = { senses = 1, tx = coords.x + 10.0, ty = coords.y, tz = coords.z, unseen = false }
    elseif power == 'ShadowSteed' then
        extra = {}
    elseif power == 'Shadowstep' then
        -- Step 10 m forward
        extra = { x = coords.x + 10.0, y = coords.y, z = coords.z }
    elseif power == 'ShadowstepPull' then
        extra = { target = targetSrc, x = coords.x + 10.0, y = coords.y, z = coords.z }
    elseif power == 'ShadowLair' then
        extra = { companions = {} }
    elseif power == 'Oubliette' then
        extra = { target = targetSrc }
    end
    return extra
end

-- ── /obt_test <power> [targetSrc] ───────────────────────────────────────
-- Activates a power, bypassing blood/WP costs, cooldowns and dot checks.
-- Works for both in-game players and the server console (src == 0 prints only).
RegisterCommand('obt_test', function(src, args)
    local power = args[1]
    if not power then
        local list = {}
        for k in pairs(PowerHandlers) do list[#list+1] = k end
        table.sort(list)
        print('[Obtenebration] Usage: /obt_test <power> [targetSrc]')
        print('[Obtenebration] Powers: ' .. table.concat(list, ', '))
        if src ~= 0 then
            Bridge.Notify(src, 'Usage: /obt_test <power> [targetSrc]', 'info')
        end
        return
    end

    local target = tonumber(args[2]) or src
    if target == 0 then
        print('[Obtenebration] /obt_test requires an in-game player (src cannot be 0).') return
    end

    local handler = PowerHandlers[power]
    if not handler then
        print(('[Obtenebration] Unknown power "%s". Use /obt_powers to list all.'):format(power))
        if src ~= 0 then Bridge.Notify(src, 'Unknown power: ' .. power, 'error') end
        return
    end

    -- ── Temporarily override bridge + state to bypass all resource checks ──
    local origFns = {
        SpendBloodPoints  = Bridge.SpendBloodPoints,
        SpendWillpower    = Bridge.SpendWillpower,
        GetObtenebrRating = Bridge.GetObtenebrRating,
        GetBloodPoints    = Bridge.GetBloodPoints,
        GetMaxBloodPoints = Bridge.GetMaxBloodPoints,
        GetWillpower      = Bridge.GetWillpower,
        IsOnCooldown      = State.IsOnCooldown,
    }

    Bridge.SpendBloodPoints  = function() return true end
    Bridge.SpendWillpower    = function() return true end
    Bridge.GetObtenebrRating = function() return 9    end
    Bridge.GetBloodPoints    = function() return 50   end
    Bridge.GetMaxBloodPoints = function() return 50   end
    Bridge.GetWillpower      = function() return 10, 10 end
    State.IsOnCooldown       = function() return false end

    local testArgs = BuildTestArgs(target, power, args)
    local ok, result = pcall(handler, target, testArgs)

    -- Restore originals immediately
    Bridge.SpendBloodPoints  = origFns.SpendBloodPoints
    Bridge.SpendWillpower    = origFns.SpendWillpower
    Bridge.GetObtenebrRating = origFns.GetObtenebrRating
    Bridge.GetBloodPoints    = origFns.GetBloodPoints
    Bridge.GetMaxBloodPoints = origFns.GetMaxBloodPoints
    Bridge.GetWillpower      = origFns.GetWillpower
    State.IsOnCooldown       = origFns.IsOnCooldown

    if not ok then
        print(('[Obtenebration:Test] Error in %s: %s'):format(power, tostring(result)))
        if src ~= 0 then Bridge.Notify(src, 'Test error: ' .. tostring(result), 'error') end
        return
    end

    result.power = power
    TriggerClientEvent('obtenebration:result', target, result)

    local status = result.botch and 'BOTCH'
               or (not result.success and 'FAILED')
               or 'SUCCESS'
    print(('[Obtenebration:Test] %s → %s (src=%d)'):format(power, status, target))
    if result.roll then
        local r = result.roll
        print(('  Pool %d / Diff %d → %d success(es), %d one(s)%s'):
            format(r.pool, r.difficulty, r.successes, r.ones,
                   r.botch and ' [BOTCH]' or ''))
    end
    if src ~= 0 then
        Bridge.Notify(src, ('[Test] %s: %s'):format(power, status),
            result.botch and 'error' or (result.success and 'success' or 'warning'))
    end
end, true)

-- ── /obt_deactivate <power> [src] ────────────────────────────────────
-- Force-deactivates a power for a player (useful for cleanup after testing).
RegisterCommand('obt_deactivate', function(src, args)
    local power  = args[1]
    local target = tonumber(args[2]) or src
    if target == 0 then
        print('[Obtenebration] /obt_deactivate requires an in-game player.') return
    end
    if not power then
        if src ~= 0 then
            Bridge.Notify(src, 'Usage: /obt_deactivate <power> [src]', 'info')
        end
        return
    end
    State.ClearActivePower(target, power)
    TriggerClientEvent('obtenebration:deactivated', target, power)
    print(('[Obtenebration] Deactivated %s for src %d'):format(power, target))
    if src ~= 0 then
        Bridge.Notify(src, ('Deactivated %s for %d'):format(power, target), 'info')
    end
end, true)

-- ── /obt_deactivate_all [src] ────────────────────────────────────────
-- Clears ALL active powers for a player in one shot.
RegisterCommand('obt_deactivate_all', function(src, args)
    local target = tonumber(args[1]) or src
    if target == 0 then
        print('[Obtenebration] /obt_deactivate_all requires an in-game player.') return
    end
    local active = State.GetAllActivePowers(target)
    local count  = 0
    for power in pairs(active) do
        State.ClearActivePower(target, power)
        TriggerClientEvent('obtenebration:deactivated', target, power)
        count = count + 1
    end
    State.ClearPlayer(target)  -- also wipe cooldowns
    print(('[Obtenebration] Cleared %d active power(s) for src %d'):format(count, target))
    if src ~= 0 then
        Bridge.Notify(src, ('Cleared %d active power(s).'):format(count), 'info')
    end
end, true)

-- ── /obt_powers ────────────────────────────────────────────────────────────
-- Lists all registered powers with their dot cost.
RegisterCommand('obt_powers', function(src, args)
    local list = {}
    for id, cfg in pairs(Config.Powers) do
        list[#list+1] = { id = id, dots = cfg.dots or 0 }
    end
    table.sort(list, function(a, b) return a.dots < b.dots end)
    local lines = { '[Obtenebration] Registered powers:' }
    for _, p in ipairs(list) do
        lines[#lines+1] = ('  %-26s  dots=%d%s'):format(
            p.id, p.dots,
            PowerHandlers[p.id] and '' or '  [NO HANDLER]')
    end
    -- Also show ShadowstepPull which isn't in Config.Powers
    if PowerHandlers['ShadowstepPull'] then
        lines[#lines+1] = '  ShadowstepPull              dots=6'
    end
    local out = table.concat(lines, '\n')
    print(out)
    if src ~= 0 then
        Bridge.Notify(src, 'Power list printed to server console.', 'info')
    end
end, true)

-- ── /obt_grant [src] [dots] ─────────────────────────────────────────
-- Stores a debug dot-rating override in state (stub bridge only).
-- In production, use your character editor to set obtenebration metadata.
RegisterCommand('obt_grant', function(src, args)
    local target = tonumber(args[1]) or src
    if target == 0 then
        print('[Obtenebration] /obt_grant requires an in-game player.') return
    end
    local dots = tonumber(args[2]) or 9
    State.SetExtra(target, 'debugObtRating', dots)
    print(('[Obtenebration] Granted %d Obtenebration dots to src %d'):format(dots, target))
    Bridge.Notify(target, ('Debug: Obtenebration set to %d dots'):format(dots), 'info')
end, true)

-- ── /obt_state [src] ──────────────────────────────────────────────────
-- Prints all active powers and cooldowns for a player.
RegisterCommand('obt_state', function(src, args)
    local target = tonumber(args[1]) or src
    if target == 0 then
        print('[Obtenebration] /obt_state requires an in-game player.') return
    end
    local now    = GetGameTimer() / 1000
    local active = State.GetAllActivePowers(target)
    print(('[Obtenebration] State for src %d:'):format(target))
    if not next(active) then
        print('  (no active powers)')
    else
        for k, v in pairs(active) do
            local rem = v.expiry and math.max(0, v.expiry - now) or 'indefinite'
            print(('  %-26s  remaining=%s'):format(k, tostring(rem)))
        end
    end
end, true)
