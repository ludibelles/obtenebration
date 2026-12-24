-- client/dev.lua
-- Developer tools. Available to everyone while Config.DevMode = true; otherwise only to players
-- with the ACE in Config.Access.devAce (the server tells us via obt:perms).
--
--   /obt_all          self-test: fire every power in turn, check its effect and its cleanup
--   /obt_fx [asset effect | slot]   test particle candidates 3 m in front of you
--   /obt_debug        toggle the debug overlay (active powers, handles, entities, errors)
--   /obt_trace        toggle crash tracing: every power step and ped action is printed to F8 and
--                     so to FiveM's log file; after a crash the last TRACE lines say what ran
--   /obt_dots [obtenebration] [fortitude]   show or set your own dots (Armor of the Abyss)
--   /obt_tp [clear]   spawn a stand-still test dummy 5 m ahead (max Config.Dev.maxDummies)
--   /obt_stop         (always available, client/main.lua) stop and reset everything

local dummies = {}
local selfTestRunning = false
local debugOn = false

local function canDev()
    if Config.DevMode or (Obt.Perms and Obt.Perms.dev) then return true end
    UI.Toast('Developer commands are disabled (Config.DevMode = false).', 'warn')
    return false
end

local function chat(color, msg)
    print('[obtenebration] ' .. msg)
    TriggerEvent('chat:addMessage', { color = color, args = { 'Obtenebration', msg } })
end

local function ahead(dist)
    local ped = PlayerPedId()
    return Act.GroundAt(GetEntityCoords(ped) + GetEntityForwardVector(ped) * dist)
end

-------------------------------------------------------------------------------
-- Test dummies
-------------------------------------------------------------------------------
local function aliveDummies()
    local out = {}
    for i = #dummies, 1, -1 do
        local d = dummies[i]
        if DoesEntityExist(d) then out[#out + 1] = d else table.remove(dummies, i) end
    end
    return out
end

local function deleteDummy(d)
    if DoesEntityExist(d) then
        SetEntityAsMissionEntity(d, true, true)
        DeleteEntity(d)
    end
end

local function clearDummies()
    for _, d in ipairs(dummies) do deleteDummy(d) end
    dummies = {}
end

local function prepDummy(d, at)
    local cfg = Config.Dev
    FreezeEntityPosition(d, false)
    ClearPedTasksImmediately(d)
    if at then SetEntityCoords(d, at.x, at.y, at.z, false, false, false, false) end
    SetEntityHeading(d, GetEntityHeading(PlayerPedId()) + 180.0)
    SetEntityMaxHealth(d, cfg.dummyHealth)
    SetEntityHealth(d, cfg.dummyHealth)
end

-- HP label above each dummy: a thread only while a dummy stands
local labels = false
local function ensureLabels()
    if labels then return end
    labels = true
    CreateThread(function()
        while true do
            local list = aliveDummies()
            if #list == 0 then break end
            for _, d in ipairs(list) do
                local p = GetEntityCoords(d) + vector3(0.0, 0.0, 1.15)
                local hp = GetEntityHealth(d)
                Draw.Text3D(p, ('~p~TEST DUMMY~s~  HP %d%s'):format(hp,
                    IsEntityPositionFrozen(d) and '  ~r~[held]' or ''), 0.32)
            end
            Wait(0)
        end
        labels = false
    end)
end

local function spawnDummy()
    local cfg = Config.Dev
    local alive = aliveDummies()
    if #alive >= cfg.maxDummies then
        deleteDummy(alive[#alive])   -- oldest is last in the reversed list
        alive = aliveDummies()
    end
    local h = GetHashKey(cfg.dummyModel)
    if not IsModelInCdimage(h) then
        UI.Toast('Dummy model ' .. cfg.dummyModel .. ' does not exist.', 'error')
        return nil
    end
    RequestModel(h)
    local t = GetGameTimer() + 3000
    while not HasModelLoaded(h) and GetGameTimer() < t do Wait(50) end
    if not HasModelLoaded(h) then
        UI.Toast('Dummy model failed to load.', 'error')
        return nil
    end
    local at = ahead(5.0)
    local d = CreatePed(4, h, at.x, at.y, at.z, GetEntityHeading(PlayerPedId()) + 180.0, true, false)
    SetModelAsNoLongerNeeded(h)
    if d == 0 then return nil end
    SetEntityAsMissionEntity(d, true, true)
    SetPedDefaultComponentVariation(d)
    SetBlockingOfNonTemporaryEvents(d, true)
    SetPedFleeAttributes(d, 0, false)
    SetPedCanRagdollFromPlayerImpact(d, true)
    SetPedDiesWhenInjured(d, false)
    SetPedKeepTask(d, true)
    TaskStandStill(d, -1)
    if NetworkGetEntityIsNetworked(d) then Entity(d).state:set('obtDummy', true, true) end
    prepDummy(d, nil)
    dummies[#dummies + 1] = d
    ensureLabels()
    return d
end

RegisterCommand('obt_tp', function(_, args)
    if not canDev() then return end
    if args[1] == 'clear' then
        clearDummies()
        UI.Toast('Test dummies removed.', 'info')
        return
    end
    CreateThread(function()
        local d = spawnDummy()
        if d then UI.Toast('Test dummy spawned 5 m ahead.', 'success') end
    end)
end, false)

-------------------------------------------------------------------------------
-- Self-test
-------------------------------------------------------------------------------
local function leakChecks(ctx)
    local issues = {}
    local ped = PlayerPedId()
    if ctx then
        if Fx.Count(ctx.key) > 0 then issues[#issues + 1] = 'particles left: ' .. Fx.Count(ctx.key) end
        if Mods.Has(ctx.key) then issues[#issues + 1] = 'modifiers not popped' end
        for _, e in ipairs(ctx.entities) do
            if DoesEntityExist(e) then issues[#issues + 1] = 'entity not deleted' break end
        end
    end
    if next(Runner.active) == nil then
        if GetEntityAlpha(ped) < 255 then issues[#issues + 1] = 'alpha ' .. GetEntityAlpha(ped) end
        if GetRenderingCam() ~= -1 then issues[#issues + 1] = 'script camera still rendering' end
        if IsEntityPositionFrozen(ped) then issues[#issues + 1] = 'player still frozen' end
        if GetPlayerInvincible(PlayerId()) then issues[#issues + 1] = 'player still invincible' end
        if not IsEntityVisible(ped) then issues[#issues + 1] = 'player invisible' end
        if IsScreenFadedOut() then issues[#issues + 1] = 'screen faded out' end
    end
    return issues
end

local function selfTest()
    if selfTestRunning then
        UI.Toast('Self-test already running.', 'warn')
        return
    end
    selfTestRunning = true
    Runner.StopAll('selftest')
    Wait(800)

    local ped = PlayerPedId()
    local home, heading = GetEntityCoords(ped), GetEntityHeading(ped)
    local dummy = aliveDummies()[1] or spawnDummy()
    local ids = {}
    for _, id in ipairs(Runner.order) do ids[#ids + 1] = id end
    local results, pass = {}, 0
    chat({ 180, 120, 255 }, ('Self-test: %d powers, %.1fs each. Do not touch the controls.'):format(#ids, Config.Dev.selfTestHold))
    UI.Send({ type = 'selftest', phase = 'begin', total = #ids })

    for i, id in ipairs(ids) do
        local def = Runner.defs[id]
        ped = PlayerPedId()
        if IsEntityDead(ped) then
            results[#results + 1] = { id = id, label = def.label, ok = false, msg = 'player died – test aborted' }
            break
        end
        -- reset the stage: player home, dummy in front, full health
        if IsPedInAnyVehicle(ped, false) then ClearPedTasksImmediately(ped) end
        SetEntityCoordsNoOffset(ped, home.x, home.y, home.z, false, false, false)
        SetEntityHeading(ped, heading)
        SetGameplayCamRelativeHeading(0.0)
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
        if not dummy or not DoesEntityExist(dummy) or IsPedDeadOrDying(dummy, true) then
            if dummy then deleteDummy(dummy) end
            dummy = spawnDummy()
        end
        if dummy then prepDummy(dummy, ahead(5.0)) end
        Wait(300)

        UI.Send({ type = 'selftest', phase = 'run', index = i, total = #ids, id = id, label = def.label })
        local res = Runner.Activate(id, { auto = true, await = true }) or {}
        local ok, msg = res.ok == true, res.reason or '?'
        local ctx = res.ctx
        if ok then
            if def.instant then Wait(400) else Wait(math.floor(Config.Dev.selfTestHold * 1000)) end
            if def.verify and ctx then
                local vok, v1, v2 = pcall(def.verify, ctx)
                if not vok then ok, msg = false, 'verify error: ' .. tostring(v1)
                else ok, msg = v1 == true, tostring(v2 or (v1 and 'ok' or 'check failed')) end
            else
                msg = 'started'
            end
            if Runner.active[id] then Runner.Stop(id, 'selftest') end
            Wait(900) -- camera blends and timecycle fades
            local leaks = leakChecks(ctx)
            if #leaks > 0 then
                ok = false
                msg = msg .. ' | CLEANUP: ' .. table.concat(leaks, ', ')
            end
        else
            msg = 'did not start: ' .. msg
        end
        if ok then pass = pass + 1 end
        results[#results + 1] = { id = id, label = def.label, ok = ok, msg = msg }
        chat(ok and { 120, 230, 140 } or { 255, 90, 90 }, ('%s %s – %s'):format(ok and 'PASS' or 'FAIL', def.label, msg))
        UI.Send({ type = 'selftest', phase = 'result', index = i, total = #ids, id = id, label = def.label, ok = ok, msg = msg })
        Runner.lastResult[id] = { ok = ok, msg = msg }
    end

    -- restore
    ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then ClearPedTasksImmediately(ped) end
    SetEntityCoordsNoOffset(ped, home.x, home.y, home.z, false, false, false)
    SetEntityHeading(ped, heading)
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    if dummy and DoesEntityExist(dummy) then prepDummy(dummy, ahead(5.0)) end

    chat({ 180, 120, 255 }, ('Self-test finished: %d/%d passed.'):format(pass, #results))
    UI.Send({ type = 'selftest', phase = 'end', pass = pass, total = #results, results = results })
    selfTestRunning = false
end

RegisterCommand('obt_all', function()
    if not canDev() then return end
    CreateThread(function()
        local ok, err = pcall(selfTest)
        if not ok then
            selfTestRunning = false
            chat({ 255, 90, 90 }, 'Self-test crashed: ' .. tostring(err))
        end
    end)
end, false)

-------------------------------------------------------------------------------
-- Particle tester
-------------------------------------------------------------------------------
RegisterCommand('obt_fx', function(_, args)
    if not canDev() then return end
    CreateThread(function()
        local at = ahead(3.0) + vector3(0.0, 0.0, 0.8)
        if args[1] and args[2] then
            local looped = args[3] ~= 'once'
            local ok, msg = Fx.TestPair(args[1], args[2], at, looped, 4000)
            chat(ok and { 120, 230, 140 } or { 255, 90, 90 }, ('%s/%s: %s'):format(args[1], args[2], msg))
            return
        end
        local only = args[1]
        local slots = {}
        for name in pairs(Config.FX.slots) do
            if not only or only == name then slots[#slots + 1] = name end
        end
        table.sort(slots)
        if #slots == 0 then chat({ 255, 90, 90 }, 'Unknown slot ' .. tostring(only)) return end
        chat({ 180, 120, 255 }, 'Testing ' .. #slots .. ' particle slot(s) 3 m ahead…')
        local okN, total = 0, 0
        for _, name in ipairs(slots) do
            local s = Config.FX.slots[name]
            for _, c in ipairs(s.list) do
                local ok, msg = Fx.TestPair(c[1], c[2], at, s.looped, 1400, c.streamed)
                if c.streamed and not ok then
                    -- optional: only there while another resource streams it
                    chat({ 170, 170, 180 }, ('[%s] SKIP %s/%s – optional, not streamed on this server'):format(name, c[1], c[2]))
                else
                    total = total + 1
                    if ok then okN = okN + 1 end
                    chat(ok and { 120, 230, 140 } or { 255, 90, 90 }, ('[%s] %s %s/%s – %s'):format(name, ok and 'OK' or 'FAIL', c[1], c[2], msg))
                    Wait(1500)
                end
            end
        end
        chat({ 180, 120, 255 }, ('Particle test done: %d/%d candidates work.'):format(okN, total))
    end)
end, false)

-------------------------------------------------------------------------------
-- Debug overlay (rendered by the NUI, top-left, small)
-------------------------------------------------------------------------------
local function countPool(pool)
    return #GetGamePool(pool)
end

RegisterCommand('obt_trace', function()
    if not canDev() then return end
    Obt.tracing = not Obt.tracing
    UI.Toast(Obt.tracing and 'Tracing ON – every step is printed to F8 and the FiveM log.' or 'Tracing off.', 'info')
    Obt.Log('info', 'tracing %s', Obt.tracing and 'on' or 'off')
end, false)

RegisterCommand('obt_dots', function(_, args)
    if not canDev() then return end
    local obt, fort = tonumber(args[1]), tonumber(args[2])
    CreateThread(function()
        if obt then
            TriggerServerEvent('obt:dots', obt, fort or Obt.Dots('Fortitude'))
            Wait(500)   -- the server answers through the state bag
        end
        local o, f = Obt.Dots('Obtenebration'), Obt.Dots('Fortitude')
        local cfg = Obt.PowerCfg('ArmorOfTheAbyss')
        local less = math.min(cfg.maxReduction, (o + f) * cfg.reductionPerDot)
        UI.Toast(('Obtenebration %d, Fortitude %d – Armor of the Abyss: %d%% less damage'):format(o, f, math.floor(less * 100 + 0.5)), 'info')
    end)
end, false)

RegisterCommand('obt_debug', function()
    if not canDev() then return end
    debugOn = not debugOn
    if not debugOn then UI.Send({ type = 'debug', show = false }) return end
    CreateThread(function()
        while debugOn do
            local lines = {}
            local now = GetGameTimer()
            local act = {}
            for id, ctx in pairs(Runner.active) do
                act[#act + 1] = ('%s (%s, fx %d, ents %d, cams %d)'):format(id,
                    ctx.endsAt and (('%.1fs'):format((ctx.endsAt - now) / 1000)) or '∞',
                    Fx.Count(ctx.key), #ctx.entities, #ctx.cams)
            end
            lines[#lines + 1] = 'Active: ' .. (#act > 0 and table.concat(act, ' · ') or 'none')
            local st = Fx.Stats()
            lines[#lines + 1] = ('Particles: %d looped / %d owners / %d fallbacks'):format(st.looped, st.owners, st.fallbacks)
            lines[#lines + 1] = 'Resolved: ' .. (#st.resolved > 0 and table.concat(st.resolved, ', ') or '—')
            local ds = Draw.Stats()
            if not ds.on then
                lines[#lines + 1] = ('Smoke: OFF · pools %d'):format(ds.pools)
            else
                lines[#lines + 1] = ('Smoke: %d / %d triangles (peak %d) · detail %d · %d off screen · %s · pools %d'):format(
                    ds.tris, ds.max, ds.peak, ds.detail, ds.hidden, ds.textured and 'textured' or 'plain strips', ds.pools)
            end
            lines[#lines + 1] = ('Holds %d · Remote visuals %d · Dummies %d · Peds %d · Vehicles %d'):format(
                Act.HoldCount(), Remote.Count(), #aliveDummies(), countPool('CPed'), countPool('CVehicle'))
            lines[#lines + 1] = ('Cam %s · TC idx %d · alpha %d · frozen %s · invincible %s'):format(
                tostring(GetRenderingCam()), GetTimecycleModifierIndex(), GetEntityAlpha(PlayerPedId()),
                tostring(IsEntityPositionFrozen(PlayerPedId())), tostring(GetPlayerInvincible(PlayerId())))
            if Runner.busy then lines[#lines + 1] = 'Busy: ' .. Runner.busy end
            for i = 1, math.min(5, #Runner.errors) do lines[#lines + 1] = 'ERR ' .. Runner.errors[i] end
            UI.Send({ type = 'debug', show = true, lines = lines })
            Wait(250)
        end
    end)
end, false)

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    clearDummies()
end)
