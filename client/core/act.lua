-- client/core/act.lua
-- Actions on peds/vehicles: damage, blast, freeze (Oubliette), grab (Arms), pull, flee, blind.
--
-- Act.Apply(ent, action, params) is called by the CASTER. It runs the action locally when this
-- machine may modify the entity (our own ped, a non-networked ped, or a networked ped we own);
-- otherwise it asks the server, which forwards it to the owning client (a player's own client
-- for player victims, the network owner for NPCs). Act.Exec runs on that machine.
--
-- Every hold (freeze/grab) carries a duration and is also timed out locally by the victim,
-- so a lost "release" message can never leave anyone frozen.

Act = {}

local holds   = {}   -- key "ped:tag" -> hold
local blinded = {}   -- ped -> { acc, untilMs }
local mySid   = function() return GetPlayerServerId(PlayerId()) end

local ANIM = {
    cower  = { 'amb@code_human_cower@male@base', 'base' },
    writhe = { 'combat@damage@rb_writhe', 'rb_writhe_loop' },
}

local function loadDict(dict)
    if HasAnimDictLoaded(dict) then return true end
    RequestAnimDict(dict)
    local t = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > t then return false end
        Wait(0)
    end
    return true
end

---Play an animation without blocking the caller (loads the dict in a thread).
---flag: 1 = loop, 48/49 = upper body (+loop), 0 = once
function Act.Anim(ped, dict, clip, flag, durationMs, blendIn)
    CreateThread(function()
        if loadDict(dict) and DoesEntityExist(ped) then
            TaskPlayAnim(ped, dict, clip, blendIn or 4.0, -4.0, durationMs or -1, flag or 0, 0.0, false, false, false)
        end
    end)
end
Act.LoadDict = loadDict

local function playLoop(ped, a)
    CreateThread(function()
        if loadDict(a[1]) and DoesEntityExist(ped) then
            TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, 1, 0.0, false, false, false)
        end
    end)
end

local function groundAt(c)
    RequestCollisionAtCoord(c.x, c.y, c.z)
    local found, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 2.0, false)
    if found then return vector3(c.x, c.y, gz) end
    return c
end
Act.GroundAt = groundAt

-------------------------------------------------------------------------------
-- Caster-side routing
-------------------------------------------------------------------------------
---Can this machine modify `ent` directly?
function Act.IsLocal(ent)
    if ent == PlayerPedId() then return true end
    if IsEntityAPed(ent) and IsPedAPlayer(ent) then return false end
    return (not NetworkGetEntityIsNetworked(ent)) or NetworkHasControlOfEntity(ent)
end

function Act.Apply(ent, action, params)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return end
    params = params or {}
    if Act.IsLocal(ent) then
        Act.Exec(ent, action, params, mySid())
        return
    end
    if IsEntityAPed(ent) and IsPedAPlayer(ent) then
        local ply = NetworkGetPlayerIndexFromPed(ent)
        TriggerServerEvent('obt:act', { sid = GetPlayerServerId(ply) }, action, params)
    else
        TriggerServerEvent('obt:act', { net = NetworkGetNetworkIdFromEntity(ent) }, action, params)
    end
end

-------------------------------------------------------------------------------
-- Holds (freeze / grab) – one thread while any exist
-------------------------------------------------------------------------------
local holdThread = false

local function pedHasOtherHold(ped, exceptKey)
    for key, h in pairs(holds) do
        if key ~= exceptKey and h.ped == ped then return true end
    end
    return false
end

local function endHold(key, why)
    local h = holds[key]
    if not h then return end
    holds[key] = nil
    local ped = h.ped
    if DoesEntityExist(ped) and not pedHasOtherHold(ped, key) then
        FreezeEntityPosition(ped, false)
        if h.anim then StopAnimTask(ped, h.anim[1], h.anim[2], 2.0) end
        if h.self then ClearPedTasks(ped) end
    end
    if h.self then
        Screen.ReleaseOwner('victim:' .. h.tag)
        Sfx.StopOwner('victim:' .. h.tag)
        UI.Struggle(false)
        UI.Prompt(nil)
        if why == 'freed' then
            UI.Toast('You tore free of the shadows.', 'success')
            Fx.Burst('burst', GetEntityCoords(ped), 0.8)
        elseif why ~= 'dead' then
            UI.Toast('The darkness releases you.', 'info')
        end
    end
end

local function ensureHoldThread()
    if holdThread then return end
    holdThread = true
    CreateThread(function()
        while next(holds) ~= nil do
            local now = GetGameTimer()
            local me = PlayerPedId()
            for key, h in pairs(holds) do
                local ped = h.ped
                if not DoesEntityExist(ped) or IsPedDeadOrDying(ped, true) then
                    endHold(key, 'dead')
                elseif now >= h.untilMs then
                    endHold(key, 'timeout')
                else
                    -- damage over time, once per second
                    if h.dps > 0 and now >= h.nextDmg then
                        h.nextDmg = now + 1000
                        ApplyDamageToPed(ped, math.floor(h.dps), false)
                    end
                    if h.self and ped == me then
                        -- victim controls: frozen, can't attack; struggle on grabs
                        for _, c in ipairs({ 21, 22, 24, 25, 30, 31, 44, 140, 141, 142, 143, 257, 263 }) do
                            DisableControlAction(0, c, true)
                        end
                        if h.kind == 'grab' then
                            if IsDisabledControlJustPressed(0, Config.Keys.struggle) then
                                h.done = h.done + 1
                                Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.06)
                            end
                            UI.Struggle(true, h.done / h.taps, 'Mash [SPACE] to break free')
                            if h.done >= h.taps then
                                TriggerServerEvent('obt:freed', h.from, h.tag)
                                endHold(key, 'freed')
                            end
                        end
                    end
                end
            end
            Wait(0)
        end
        holdThread = false
    end)
end

local function startHold(ped, kind, p, fromSid)
    local key = tostring(ped) .. ':' .. p.tag
    local isSelf = (ped == PlayerPedId())
    local h = holds[key] or {}
    h.ped, h.kind, h.tag, h.from, h.self = ped, kind, p.tag, fromSid, isSelf
    h.untilMs = GetGameTimer() + math.floor((p.dur or 5) * 1000)
    h.dps = p.dps or 0
    h.nextDmg = GetGameTimer() + 1000
    h.taps = p.taps or 12
    h.done = h.done or 0
    holds[key] = h

    if IsPedInAnyVehicle(ped, false) then TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 16) end
    FreezeEntityPosition(ped, true)
    h.anim = (kind == 'grab') and ANIM.writhe or ANIM.cower
    if isSelf then
        ClearPedTasksImmediately(ped)
        if kind == 'grab' then
            UI.Toast('Tentacles have you! Mash [SPACE] to break free.', 'error')
        else
            UI.Toast('You are sealed in an Oubliette – there is no air.', 'error')
            Screen.Tc('victim:' .. p.tag, p.tc or 'fp_vig_black', 1.0, 0.4, 50)
            Screen.Vignette('victim:' .. p.tag, 0.85, '#000000')
            Sfx.Loop('victim:' .. p.tag, 'heartbeat')
            UI.Prompt({ title = 'Oubliette', text = 'Suffocating in the dark…', tone = 'warn' })
        end
    else
        SetBlockingOfNonTemporaryEvents(ped, true)
    end
    playLoop(ped, h.anim)
    ensureHoldThread()
end

-------------------------------------------------------------------------------
-- Executor (runs on the machine that owns `ped`)
-------------------------------------------------------------------------------
local EXEC = {}

EXEC.damage = function(ped, p)
    if (p.amt or 0) > 0 then ApplyDamageToPed(ped, math.floor(p.amt), false) end
    if (p.ragdoll or 0) > 0 and IsEntityAPed(ped) then
        SetPedToRagdoll(ped, math.floor(p.ragdoll), math.floor(p.ragdoll), 0, false, false, false)
    end
    if ped == PlayerPedId() then
        Screen.Flash('#1a0010', 160)
        Sfx.Play('hit')
    end
end

EXEC.blast = function(ped, p)
    local from = Obt.V3(p.from) or GetEntityCoords(ped)
    local dir = GetEntityCoords(ped) - from
    local l = #dir
    dir = l > 0.01 and dir / l or vector3(0.0, 1.0, 0.0)
    local f = p.force or 10.0
    if (p.amt or 0) > 0 then ApplyDamageToPed(ped, math.floor(p.amt), false) end
    SetPedToRagdoll(ped, 2500, 3500, 0, false, false, false)
    ApplyForceToEntity(ped, 1, dir.x * f, dir.y * f, f * 0.45, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
    if ped == PlayerPedId() then
        Screen.Shake('MEDIUM_EXPLOSION_SHAKE', 0.6)
        Screen.Flash('#000000', 350)
        Sfx.Play('impact')
    end
end

EXEC.vblast = function(veh, p)
    if not IsEntityAVehicle(veh) then return end
    local from = Obt.V3(p.from) or GetEntityCoords(veh)
    local dir = GetEntityCoords(veh) - from
    local l = #dir
    dir = l > 0.01 and dir / l or vector3(0.0, 1.0, 0.0)
    local amt = p.amt or 0.0
    SetVehicleEngineHealth(veh, math.max(-100.0, GetVehicleEngineHealth(veh) - amt))
    SetVehicleBodyHealth(veh, math.max(0.0, GetVehicleBodyHealth(veh) - amt))
    for w = 0, 7 do SmashVehicleWindow(veh, w) end
    local f = (p.force or 10.0) * 0.6
    ApplyForceToEntity(veh, 1, dir.x * f, dir.y * f, f * 0.6, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
end

EXEC.freeze = function(ped, p, from) startHold(ped, 'freeze', p, from) end
EXEC.grab   = function(ped, p, from) startHold(ped, 'grab', p, from) end

EXEC.release = function(ped, p)
    for key, h in pairs(holds) do
        if h.ped == ped and (p.tag == '' or h.tag == p.tag) then endHold(key, 'released') end
    end
end

EXEC.pull = function(ped, p)
    local to = Obt.V3(p.to)
    if not to then return end
    to = groundAt(to)
    local from = GetEntityCoords(ped)
    Fx.Burst('burst', from, 1.0)
    if IsPedInAnyVehicle(ped, false) then TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 16) Wait(0) end
    SetEntityCoords(ped, to.x, to.y, to.z, false, false, false, false)
    Fx.Burst('appear', to, 1.0)
    if ped == PlayerPedId() then
        Screen.Postfx(Config.Screen.teleportPostfx, 0)
        Sfx.Play('teleport')
        UI.Toast('Something dragged you through the shadows!', 'warn')
    else
        SetPedToRagdoll(ped, 800, 1200, 0, false, false, false)
    end
end

EXEC.flee = function(ped, p, from)
    if ped == PlayerPedId() or IsPedAPlayer(ped) then return end
    if pedHasOtherHold(ped, nil) then return end                 -- pinned peds can't run
    if Entity(ped).state.obtDummy then return end                -- /obt_tp test dummies stand still
    local casterPed = GetPlayerPed(GetPlayerFromServerId(from))
    if casterPed == 0 then return end
    TaskSmartFleePed(ped, casterPed, 60.0, math.floor(p.ms or 6000), false, false)
end

EXEC.blind = function(ped, p)
    local dur = math.floor((p.dur or 2) * 1000)
    if ped == PlayerPedId() then
        Screen.Vignette('victim:blind', 0.75, '#000000')
        SetTimeout(dur, function() Screen.VignetteOff('victim:blind') end)
        return
    end
    if IsPedAPlayer(ped) then return end
    local b = blinded[ped]
    if not b then
        b = { acc = GetPedAccuracy(ped) }
        blinded[ped] = b
    end
    b.untilMs = GetGameTimer() + dur
    SetPedAccuracy(ped, math.floor(p.acc or 5))
end

-- Fear of the Dark: frightening shapes writhe in the shadows around the victim.
-- NPCs run in terror; a player's own screen darkens, sways and fills with shapes.
local terrorUntil = 0
EXEC.terror = function(ped, p, from)
    local dur = math.floor((p.dur or 8) * 1000)
    if ped ~= PlayerPedId() then
        if IsPedAPlayer(ped) then return end
        EXEC.flee(ped, { ms = dur }, from)
        EXEC.blind(ped, { dur = p.dur or 8, acc = 5 })
        return
    end
    local fresh = GetGameTimer() > terrorUntil
    terrorUntil = GetGameTimer() + dur
    if not fresh then return end
    local owner = 'victim:terror'
    Screen.Vignette(owner, 0.75, '#000000')
    Screen.Shake('DRUNK_SHAKE', 0.6)
    Sfx.Loop(owner, 'heartbeat')
    Sfx.Cue('drone_on')
    UI.Toast('Shapes writhe in the shadows around you…', 'error')
    CreateThread(function()
        local seeds = {}
        for i = 1, 5 do seeds[i] = { a = math.random() * math.pi * 2, d = 2.5 + math.random() * 2.5, ph = math.random() * 6 } end
        while GetGameTimer() < terrorUntil and not IsEntityDead(PlayerPedId()) do
            local me = GetEntityCoords(PlayerPedId())
            local t = GetGameTimer() / 1000.0
            for i, sd in ipairs(seeds) do
                local a = sd.a + math.sin(t * 0.3 + i) * 0.4
                local base = vector3(me.x + math.cos(a) * sd.d, me.y + math.sin(a) * sd.d, me.z - 0.95)
                local tip = base + vector3(math.sin(t + sd.ph) * 0.4, math.cos(t * 0.8 + sd.ph) * 0.4, 1.8 + math.sin(t * 1.3 + sd.ph) * 0.4)
                Draw.Tentacle(base, tip, t, { seg = 10, r0 = 0.2, r1 = 0.06, sway = 0.3, phase = sd.ph, lift = 0.4 })
            end
            Wait(0)
        end
        Screen.ReleaseOwner(owner)
        Sfx.StopOwner(owner)
        Sfx.Cue('drone_off')
        Screen.StopShake()
    end)
end

function Act.Exec(ent, action, params, fromSid)
    local fn = EXEC[action]
    if not fn or not ent or ent == 0 or not DoesEntityExist(ent) then return end
    local ok, err = pcall(fn, ent, params or {}, fromSid)
    if not ok then Obt.Log('error', 'action %s failed: %s', action, tostring(err)) end
end

-- Restore NPC accuracy after blinding.
CreateThread(function()
    while true do
        Wait(500)
        local now = GetGameTimer()
        for ped, b in pairs(blinded) do
            if not DoesEntityExist(ped) then
                blinded[ped] = nil
            elseif now >= b.untilMs then
                SetPedAccuracy(ped, b.acc)
                blinded[ped] = nil
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- From the server: an action targets our own ped or an NPC we own
-------------------------------------------------------------------------------
RegisterNetEvent('obt:act', function(net, action, params, fromSid)
    local ent
    if net then
        ent = NetworkGetEntityFromNetworkId(net)
        if not ent or ent == 0 or not DoesEntityExist(ent) then return end
    else
        ent = PlayerPedId()
    end
    Act.Exec(ent, action, params, fromSid)
end)

---Release every hold and blinding (resource stop / emergency).
function Act.ReleaseAll()
    for key in pairs(holds) do endHold(key, 'reset') end
    for ped, b in pairs(blinded) do
        if DoesEntityExist(ped) then SetPedAccuracy(ped, b.acc) end
    end
    blinded = {}
end

---Debug: number of active holds.
function Act.HoldCount()
    local n = 0
    for _ in pairs(holds) do n = n + 1 end
    return n
end

AddEventHandler('onResourceStop', function(res)
    if res == Obt.Resource then Act.ReleaseAll() end
end)

-------------------------------------------------------------------------------
-- Queries shared by the powers
-------------------------------------------------------------------------------
---Living peds within `radius` of `center` (the local player and power-spawned entities excluded).
---@param includePlayers boolean include other players' peds (default true)
function Act.PedsNear(center, radius, includePlayers)
    local out, me = {}, PlayerPedId()
    for _, ped in ipairs(GetGamePool('CPed')) do
        if ped ~= me and not Targeting.ignore[ped] and not IsPedDeadOrDying(ped, true)
           and (includePlayers ~= false or not IsPedAPlayer(ped))
           and #(GetEntityCoords(ped) - center) <= radius then
            out[#out + 1] = ped
        end
    end
    return out
end

---Vehicles within `radius` of `center` (power-spawned entities excluded).
function Act.VehiclesNear(center, radius)
    local out = {}
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if not Targeting.ignore[veh] and #(GetEntityCoords(veh) - center) <= radius then
            out[#out + 1] = veh
        end
    end
    return out
end
