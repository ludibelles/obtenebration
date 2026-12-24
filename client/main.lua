-- client/main.lua
-- Entry point: radial power wheel (F6 / /obt), hotbar keys 1-9, HUD state (active powers,
-- durations, cooldowns, blood), server handshake and exports.

local menuOpen = false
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
        end
    end
    return { type = 'state', active = active, cooldowns = cds, busy = Runner.busy }
end

local lastStateJson
local function pushState(force)
    local st = buildState()
    local js = json.encode({ st.active and #st.active, st.busy, next(st.cooldowns) ~= nil })
    -- send every tick while something is running; otherwise only on change
    if force or #st.active > 0 or next(st.cooldowns) ~= nil or js ~= lastStateJson then
        lastStateJson = js
        UI.Send(st)
    end
end

AddEventHandler('obt:stateChanged', function() pushState(true) end)

CreateThread(function()
    local wasPaused = false
    while true do
        Wait(250)
        pushState(false)
        local paused = IsPauseMenuActive()
        if paused ~= wasPaused then
            wasPaused = paused
            UI.Send({ type = 'visible', show = not paused })
        end
    end
end)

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

-- Death closes the wheel
CreateThread(function()
    while true do
        Wait(500)
        if menuOpen and IsEntityDead(PlayerPedId()) then closeMenu() end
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
            if id and Runner.defs[id] then Runner.Activate(id) end
        end, false)
        RegisterKeyMapping(cmd, ('Obtenebration: hotbar slot %d'):format(i), 'keyboard', tostring(i))
    end

    if Config.Hotbar.blockWeaponKeys then
        CreateThread(function()
            while true do
                for _, c in ipairs(WEAPON_SLOT_CONTROLS) do DisableControlAction(0, c, true) end
                Wait(0)
            end
        end)
    end
end

-------------------------------------------------------------------------------
-- Always-available emergency stop
-------------------------------------------------------------------------------
-- /obt_smoke: look at, or change, how the smoke is made – for this player, until they leave.
--   /obt_smoke                 show the numbers
--   /obt_smoke off | on        no smoke at all / smoke again
--   /obt_smoke particles       the game's own smoke (the default)
--   /obt_smoke ribbons         smoke drawn by this script (see Config.Draw.mode before using it)
--   /obt_smoke emitters 20     particle mode: at most 20 emitters at once
--   /obt_smoke 400             ribbon mode: at most 400 triangles per frame
--   /obt_smoke detail 1        ribbon mode: never more than detail level 1 (0..3)
--   /obt_smoke plain|textured  ribbon mode: plain strips / our textures
RegisterCommand('obt_smoke', function(_, args)
    local a, b = tostring(args[1] or ''):lower(), args[2]
    local set = {}
    if a == 'off' then set.on = false
    elseif a == 'on' then set.on = true
    elseif a == 'particles' or a == 'ribbons' then set.mode, set.on = a, true
    elseif a == 'plain' then set.textured = false
    elseif a == 'textured' then set.textured = true
    elseif a == 'emitters' and tonumber(b) then set.maxEmitters = tonumber(b)
    elseif a == 'detail' and tonumber(b) then set.detail = tonumber(b)
    elseif tonumber(a) then set.maxTriangles = tonumber(a) end
    local st = Draw.Tune(set)
    local msg
    if not st.on then
        msg = 'Smoke OFF'
    elseif st.mode == 'particles' then
        msg = ('Smoke: game particles · %d of %d emitters'):format(st.emitters, st.maxEmitters)
    else
        msg = ('Smoke: drawn ribbons · up to %d triangles a frame (peak so far %d) · detail %d · %s'):format(
            st.max, st.peak, st.detail, st.textured and 'textured' or 'plain strips')
    end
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
