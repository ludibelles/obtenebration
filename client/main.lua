-- client/main.lua
-- Entry point: radial power wheel (F6 / /obt), hotbar keys 1-9, HUD state (active powers,
-- durations, cooldowns, blood), server handshake and exports.

local menuOpen = false
local blockWeaponKeys          -- set further down, if the hotbar blocks the weapon keys
local perms = { dev = Config.DevMode, devMode = Config.DevMode }
Obt.Perms = perms

-------------------------------------------------------------------------------
-- Power list for the NUI
-------------------------------------------------------------------------------
local function slotOf(id)
    for i, sid in ipairs(Config.Hotbar.slots or {}) do
        if sid == id then return i end
    end
end

local function powerList()
    local list = {}
    for _, id in ipairs(Runner.order) do
        local d = Runner.defs[id]
        list[#list + 1] = {
            id = id, label = d.label, dots = d.dots or 1, icon = d.icon or 'wisps', combo = d.combo,
            desc = d.description or '', slot = Config.Hotbar.enabled and slotOf(id) or nil,
            targeting = d.targeting, toggle = d.toggle == true, instant = d.instant == true,
            duration = Obt.PowerCfg(id).duration or 0,
        }
    end
    return list
end

local function sendInit()
    UI.Send({
        type = 'init',
        powers = powerList(),
        ui = {
            reducedEffects = Config.UI.reducedEffects, volume = Config.UI.volume,
            showHotbar = Config.UI.showHotbar and Config.Hotbar.enabled, showTray = Config.UI.showTray,
            accent = Config.UI.accent, menuKey = Config.Menu.key,
        },
        devMode = Config.DevMode, useBlood = Config.UseBlood and not Config.DevMode,
    })
end

-------------------------------------------------------------------------------
-- HUD state (tray + hotbar + wheel cooldown sweeps)
-------------------------------------------------------------------------------
local function buildState()
    local now = GetGameTimer()
    local active, cds = {}, {}
    for id, ctx in pairs(Runner.active) do
        active[#active + 1] = {
            id = id, label = ctx.def.label, icon = ctx.def.icon,
            remaining = ctx.endsAt and math.max(0, ctx.endsAt - now) or nil,
            duration = ctx.duration > 0 and math.floor(ctx.duration * 1000) or nil,
            toggle = ctx.def.toggle == true,
        }
    end
    table.sort(active, function(a, b) return a.id < b.id end)
    for id, untilMs in pairs(Runner.cdUntil) do
        if untilMs > now then
            cds[id] = { left = untilMs - now, total = math.floor(Obt.Cooldown(id) * 1000) }
        else
            Runner.cdUntil[id] = nil      -- over: forget it, so "nothing going on" is cheap to see
        end
    end
    return { type = 'state', active = active, cooldowns = cds, busy = Runner.busy }
end

local lastStateJson
local function pushState(force)
    local st = buildState()
    local js = ('%d|%s|%s'):format(#st.active, tostring(st.busy), tostring(next(st.cooldowns) ~= nil))
    -- send every tick while something is running; otherwise only on change
    if force or #st.active > 0 or next(st.cooldowns) ~= nil or js ~= lastStateJson then
        lastStateJson = js
        UI.Send(st)
    end
end

-- (the thread that calls pushState regularly is further down, with the wheel)

-------------------------------------------------------------------------------
-- Radial wheel
-------------------------------------------------------------------------------
local function closeMenu()
    if not menuOpen then return end
    menuOpen = false
    SetNuiFocus(false, false)
    UI.Send({ type = 'menu', open = false })
end

local function openMenu()
    if menuOpen or IsPauseMenuActive() then return end
    if IsEntityDead(PlayerPedId()) then
        UI.Toast('You cannot call the darkness while dead.', 'warn')
        return
    end
    if Targeting.active then Targeting.Cancel() return end
    menuOpen = true
    if blockWeaponKeys then blockWeaponKeys() end
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    local st = buildState()
    UI.Send({ type = 'menu', open = true, state = st })
end

RegisterCommand(Config.Menu.command, function()
    if menuOpen then closeMenu() else openMenu() end
end, false)
RegisterKeyMapping(Config.Menu.command, 'Obtenebration: power wheel', 'keyboard', Config.Menu.key)

RegisterNUICallback('activate', function(data, cb)
    cb({})
    local id = type(data) == 'table' and data.id
    closeMenu()
    if type(id) ~= 'string' or not Runner.defs[id] then return end
    CreateThread(function()
        Wait(60) -- let NUI focus release so the first targeting frame sees game input
        Runner.Activate(id)
    end)
end)

RegisterNUICallback('close', function(_, cb)
    cb({})
    closeMenu()
end)

-- Stop a single active power from the tray (right-click in the wheel)
RegisterNUICallback('stop', function(data, cb)
    cb({})
    local id = type(data) == 'table' and data.id
    if type(id) == 'string' and Runner.active[id] then Runner.Stop(id, 'toggle') end
end)

-- One slow thread for everything the HUD needs to keep an eye on: four times a second.
-- While no power is active, none is recovering and nothing is being aimed, the state is not
-- even built: changes are pushed at once by the obt:stateChanged event.
AddEventHandler('obt:stateChanged', function()
    pushState(true)
    if blockWeaponKeys then blockWeaponKeys() end
end)

CreateThread(function()
    local wasPaused, wasQuiet = false, false
    while true do
        Wait(250)
        local quiet = next(Runner.active) == nil and next(Runner.cdUntil) == nil and not Runner.busy
        if not (quiet and wasQuiet) then pushState(false) end     -- (one last push as things go quiet)
        wasQuiet = quiet
        local paused = IsPauseMenuActive()
        if paused ~= wasPaused then
            wasPaused = paused
            UI.Send({ type = 'visible', show = not paused })
        end
        if menuOpen and IsEntityDead(PlayerPedId()) then closeMenu() end   -- death closes the wheel
    end
end)

-------------------------------------------------------------------------------
-- Hotbar: keys 1-9 (rebindable in Settings > Key Bindings > FiveM)
-------------------------------------------------------------------------------
local WEAPON_SLOT_CONTROLS = { 157, 158, 160, 164, 165, 159, 161, 162, 163 }

if Config.Hotbar.enabled then
    for i = 1, 9 do
        local cmd = 'obt_slot' .. i
        RegisterCommand(cmd, function()
            if menuOpen or IsPauseMenuActive() or IsNuiFocused() then return end
            local id = Config.Hotbar.slots[i]
            if id and Runner.defs[id] then
                if blockWeaponKeys then blockWeaponKeys() end   -- before anything else: this key also picks a weapon
                Runner.Activate(id)
            end
        end, false)
        RegisterKeyMapping(cmd, ('Obtenebration: hotbar slot %d'):format(i), 'keyboard', tostring(i))
    end

    -- Keys 1-9 also pick weapons. Stopping that means switching those controls off again every
    -- frame, so it is only done for players who actually use their powers: from the first power
    -- (or the first time the wheel opens) until `blockMinutes` after the last one. A player who
    -- never touches Obtenebration never runs this loop. blockWeaponKeys = 'always' keeps it on.
    local mode = Config.Hotbar.blockWeaponKeys
    if mode then
        local controls = {}
        for i = 1, 9 do
            if Config.Hotbar.slots[i] then controls[#controls + 1] = WEAPON_SLOT_CONTROLS[i] end
        end
        local n = #controls
        local blockUntil, blocking = 0, false
        blockWeaponKeys = function()
            if n == 0 then return end
            blockUntil = GetGameTimer() + math.floor((tonumber(Config.Hotbar.blockMinutes) or 10) * 60000)
            if blocking then return end
            blocking = true
            for i = 1, n do DisableControlAction(0, controls[i], true) end     -- this very frame, too
            CreateThread(function()
                local frames = 0
                while true do
                    for i = 1, n do DisableControlAction(0, controls[i], true) end
                    frames = frames + 1
                    if frames >= 120 then           -- look at the clock every couple of seconds only
                        frames = 0
                        -- (never while a power is still running, however long it lasts)
                        if mode ~= 'always' and GetGameTimer() > blockUntil and next(Runner.active) == nil then break end
                    end
                    Wait(0)
                end
                blocking = false
            end)
        end
        if mode == 'always' then blockWeaponKeys() end
    end
end

-------------------------------------------------------------------------------
-- Always-available emergency stop
-------------------------------------------------------------------------------
-- /obt_smoke: look at, or change, what the drawn smoke may cost – for this player, until they leave.
--   /obt_smoke                 show the numbers
--   /obt_smoke off | on        no smoke at all / smoke again
--   /obt_smoke 400             at most 400 triangles per frame (never above Config.Draw.maxTriangles)
--   /obt_smoke detail 1        never more than detail level 1 (0..3)
--   /obt_smoke plain|textured  plain strips / our textures
--   /obt_smoke cull off|on     also draw smoke that is off screen / leave it out (the default)
RegisterCommand('obt_smoke', function(_, args)
    local a, b = tostring(args[1] or ''):lower(), args[2]
    local set = {}
    if a == 'off' then set.on = false
    elseif a == 'on' then set.on = true
    elseif a == 'plain' then set.textured = false
    elseif a == 'textured' then set.textured = true
    elseif a == 'cull' then set.cull = tostring(b):lower() ~= 'off'
    elseif a == 'detail' and tonumber(b) then set.detail = tonumber(b)
    elseif tonumber(a) then set.maxTriangles = tonumber(a) end
    local st = Draw.Tune(set)
    local msg = not st.on and 'Smoke OFF'
        or ('Smoke: %d of at most %d triangles a frame (peak so far %d) · detail %d · %s%s'):format(
            st.tris, st.max, st.peak, st.detail, st.textured and 'textured' or 'plain strips',
            st.cull and '' or ' · drawing off-screen smoke too')
    UI.Toast(msg, 'info')
    Obt.Log('info', msg)
end, false)

RegisterCommand('obt_stop', function()
    Runner.StopAll('command')
    Act.ReleaseAll()
    Remote.StopAll()
    Screen.ResetAll()
    Mods.Reset()
    UI.Struggle(false)
    UI.Prompt(nil)
    UI.Reticle(false)
    if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(200) end
    if GetRenderingCam() ~= -1 then RenderScriptCams(false, false, 0, true, false) end
    ClearFocus()
    UI.Toast('All Obtenebration effects stopped.', 'info')
end, false)

-------------------------------------------------------------------------------
-- Server handshake: permissions and blood
-------------------------------------------------------------------------------
RegisterNetEvent('obt:perms', function(p)
    if type(p) ~= 'table' then return end
    perms.dev = p.dev == true
    perms.devMode = p.devMode == true
    UI.Send({ type = 'perms', dev = perms.dev })
end)

RegisterNetEvent('obt:blood', function(cur, max)
    Runner.blood = cur
    if Config.UseBlood and not Config.DevMode then UI.Blood(cur, max) end
end)

local function hello()
    sendInit()
    TriggerServerEvent('obt:hello')
end

AddEventHandler('obt:uiReady', hello)
CreateThread(function()
    -- powers register as their files load; wait one tick so all are in before the first init
    Wait(500)
    hello()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    if menuOpen then SetNuiFocus(false, false) end
end)

-------------------------------------------------------------------------------
-- Exports (optional integration; nothing requires them)
-------------------------------------------------------------------------------
exports('Activate', function(id) return Runner.Activate(id) end)
exports('Stop', function(id) Runner.Stop(id, 'export') end)
exports('StopAll', function() Runner.StopAll('export') end)
exports('IsActive', function(id) return Runner.active[id] ~= nil end)
exports('GetActive', function()
    local out = {}
    for id in pairs(Runner.active) do out[#out + 1] = id end
    return out
end)
