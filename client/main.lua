-- client/main.lua
-- Entry point: keybind, command, NUI callbacks, result dispatch.

local menuOpen   = false
local activePtfx = {}   -- power name -> handle list for per-power cleanup

-- ─── Menu Toggle ────────────────────────────────────────────────────────────

local function BuildPowerList(rating)
    local list = {}
    for id, cfg in pairs(Config.Powers) do
        if cfg.dots and cfg.dots <= rating then
            list[#list + 1] = {
                id         = id,
                dots       = cfg.dots,
                bloodCost  = cfg.bloodCost or 0,
                wpCost     = cfg.willpowerCost or 0,
                rollDiff   = cfg.rollDiff,
                cooldown   = cfg.cooldown,
            }
        end
    end
    -- Sort by dots ascending
    table.sort(list, function(a, b) return a.dots < b.dots end)
    return list
end

local function OpenMenu()
    if menuOpen then return end
    local blood    = Bridge.GetBloodPoints()
    local maxBlood = Bridge.GetMaxBloodPoints()
    local wp, maxWp = Bridge.GetWillpower()
    local rating   = Bridge.GetObtenebrRating()
    local powers   = BuildPowerList(rating)

    menuOpen = true
    SetNuiFocus(true, true)
    UIBridge.SetMenuOpen(true, powers, {
        rating   = rating,
        blood    = blood,
        maxBlood = maxBlood,
        wp       = wp,
        maxWp    = maxWp,
    })
end

local function CloseMenu()
    if not menuOpen then return end
    menuOpen = false
    SetNuiFocus(false, false)
    UIBridge.SetMenuOpen(false)
end

RegisterCommand(Config.Menu.command, function()
    if menuOpen then CloseMenu() else OpenMenu() end
end, false)

RegisterKeyMapping(Config.Menu.command, 'Open Obtenebration Menu', 'keyboard', Config.Menu.keybind)

-- NUI close callback
RegisterNUICallback('close', function(_, cb)
    CloseMenu()
    cb({})
end)

-- NUI power activation callback (from radial wheel click)
RegisterNUICallback('activate', function(data, cb)
    CloseMenu()
    local powerName = data.power
    local args      = data.args or {}
    TriggerServerEvent('obtenebration:activate', powerName, args)
    cb({})
end)

-- ─── Client Dev Commands ────────────────────────────────────────────────────────
-- These run on the CALLING client and go through normal server validation.
-- They are always registered (unrestricted) so any in-game dev can type them.
-- Use /obt_test (server command) to bypass resource checks.

-- /obt_activate <power> [args as key=value ...]
-- Examples:
--   /obt_activate ShadowPlay
--   /obt_activate Shadowstep
--   /obt_activate Oubliette target=3
--   /obt_activate ShroudOfNight outsideLoS=true
RegisterCommand('obt_activate', function(src, args)
    local power = args[1]
    if not power then
        UIBridge.Toast('Usage: /obt_activate <power>', 'info')
        return
    end

    -- Parse optional key=value pairs from remaining args
    local extraArgs = {}
    for i = 2, #args do
        local k, v = args[i]:match('^(.-)=(.+)$')
        if k and v then
            -- Coerce value types
            if v == 'true'  then v = true
            elseif v == 'false' then v = false
            elseif tonumber(v) then v = tonumber(v)
            end
            extraArgs[k] = v
        end
    end

    TriggerServerEvent('obtenebration:activate', power, extraArgs)
end, false)

-- /obt_deactivate <power>  (client-side convenience; asks server to clear the power)
RegisterCommand('obt_client_deactivate', function(src, args)
    local power = args[1]
    if not power then
        UIBridge.Toast('Usage: /obt_client_deactivate <power>', 'info')
        return
    end
    TriggerServerEvent('obtenebration:deactivate', power)
end, false)

-- ─── Result Handler ───────────────────────────────────────────────────────────

local resultHandlers = {}  -- registered by client/powers/*.lua

function RegisterObtResultHandler(power, fn)
    resultHandlers[power] = fn
end

RegisterNetEvent('obtenebration:result', true)
AddEventHandler('obtenebration:result', function(result)
    local power = result.power

    -- Show dice roll if applicable
    if result.roll then
        UIBridge.ShowRoll(power, result.roll)
    end

    -- Handle error reasons
    if not result.ok then
        local msgs = {
            insufficient_dots      = 'Insufficient Obtenebration rating.',
            insufficient_blood     = 'Not enough blood.',
            insufficient_willpower = 'Not enough Willpower.',
            cooldown               = 'Power is on cooldown.',
            already_active         = 'Power is already active.',
            invalid_target         = 'Invalid target.',
            out_of_range           = 'Target out of range.',
            unknown_power          = 'Unknown power.',
        }
        UIBridge.Toast(msgs[result.reason] or ('Error: ' .. tostring(result.reason)), 'error')
        return
    end

    if result.botch then
        UIBridge.Toast(power .. ': Botch!', 'error')
    elseif not result.success then
        UIBridge.Toast(power .. ': Failed.', 'warning')
    end

    local handler = resultHandlers[power]
    if handler then
        handler(result)
    end
end)

-- ─── Effect Handler (from other clients / server broadcast) ───────────────────

local effectHandlers = {}  -- registered by client/powers/*.lua

function RegisterObtEffectHandler(power, fn)
    effectHandlers[power] = fn
end

RegisterNetEvent('obtenebration:effect', true)
AddEventHandler('obtenebration:effect', function(power, active, data)
    local handler = effectHandlers[power]
    if handler then
        handler(active, data or {})
    end
end)

-- ─── Deactivation ───────────────────────────────────────────────────────────

local powerCleanup = {}  -- power name -> cleanup function

function RegisterObtCleanup(power, fn)
    powerCleanup[power] = fn
end

RegisterNetEvent('obtenebration:deactivated', true)
AddEventHandler('obtenebration:deactivated', function(power)
    UIBridge.SetPowerActive(power, false)
    local fn = powerCleanup[power]
    if fn then fn() end
end)

-- ─── Courage / Rötschreck Checks ───────────────────────────────────────────
-- These arrive from Bridge.TriggerCourageRoll / TriggerRotschreck.
-- The stub shows a UI toast; replace with your framework's courage/frenzy system.

RegisterNetEvent('obtenebration:courageCheck', true)
AddEventHandler('obtenebration:courageCheck', function(diff, context)
    -- Stub: show a toast. Your framework should intercept this and roll dice.
    UIBridge.Toast(('Courage check! Difficulty %d (%s)'):format(diff, context), 'warning')
end)

RegisterNetEvent('obtenebration:rotschreckCheck', true)
AddEventHandler('obtenebration:rotschreckCheck', function(diff, context)
    UIBridge.Toast(('R\195\182tschreck! Difficulty %d (%s)'):format(diff, context), 'error')
end)

-- ─── Resource Cleanup ──────────────────────────────────────────────────────────

AddEventHandler('onClientResourceStop', function(res)
    if res == GetCurrentResourceName() then
        for _, fn in pairs(powerCleanup) do
            pcall(fn)
        end
        Particles.StopAll()
        CloseMenu()
    end
end)
