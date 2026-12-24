-- client/core/act.lua
-- Actions on peds: damage, blast, grab (Arms of the Abyss), pull, flee, blind, terror.
--
-- Act.Apply(ent, action, params) is called by the CASTER. It runs the action locally when this
-- machine may modify the entity (our own ped, a non-networked ped, or a networked ped we own);
-- otherwise it asks the server, which forwards it to the owning client (a player's own client
-- for player victims, the network owner for NPCs). Act.Exec runs on that machine.
--
-- Every hold (a grab) carries a duration and is also timed out locally by the victim,
-- so a lost "release" message can never leave anyone frozen.
--
-- Safety rules kept here, because this is where the resource touches other peds:
--   * Act.Eligible decides which peds may be touched at all (Config.Peds).
--   * No position, force or size reaches a native unless it is an ordinary number.
--   * A pinned ped is never ragdolled or pushed: it is let go first.
--   * Whatever a hold changes on an NPC (frozen, events blocked, animation) is put back when it
--     ends, also when the NPC changed network owner meanwhile, and a sweep catches leftovers.

Act = {}

local holds   = {}   -- key "ped:tag" -> hold
local blinded = {}   -- ped -> { acc, untilMs }
local mySid   = function() return GetPlayerServerId(PlayerId()) end

local ANIM = {
    writhe = { 'combat@damage@rb_writhe', 'rb_writhe_loop' },
}

local function loadDict(dict)
    if HasAnimDictLoaded(dict) then return true end
    RequestAnimDict(dict)
    local t = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > t then return false end
        Wait(50)        -- waiting for a file to load is not a per-frame job
    end
    return true
end

-------------------------------------------------------------------------------
-- Which peds may be touched
-------------------------------------------------------------------------------
local function isDummy(ped)
    return NetworkGetEntityIsNetworked(ped) and Entity(ped).state.obtDummy == true
end

-- Vehicles the arms do not reach into: boats (14) and trains (21), and anything that is off the
-- ground. Someone pulled out of those ends up where they cannot stand.
local NO_SEIZE_CLASS = { [14] = true, [21] = true }

-- May someone be taken out of the vehicle they sit in? Not from a boat or a train, not in mid-air.
local function seizableSeat(ped)
    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 then return true end        -- still getting in or out: as good as on foot
    return not NO_SEIZE_CLASS[GetVehicleClass(veh)] and not IsEntityInAir(veh)
end

---Does Arms of the Abyss catch vehicles (Config.Powers.ArmsOfAbyss.vehicles)?
function Act.SeizesVehicles()
    return Obt.PowerCfg('ArmsOfAbyss').vehicles ~= false
end

---May a power touch this ped? Dead peds, and whatever Config.Peds rules out, are left alone.
---@param fromVehicle boolean|nil true = someone sitting in a vehicle that stands on the ground may be
---                                taken as well, whatever Config.Peds.inVehicles says (the grab of Arms of the Abyss)
function Act.Eligible(ped, fromVehicle)
    if not ped or ped == 0 or not DoesEntityExist(ped) or not IsEntityAPed(ped) then return false end
    if IsPedDeadOrDying(ped, true) then return false end
    local rule = Config.Peds or {}
    if IsPedInAnyVehicle(ped, true) then
        if fromVehicle then
            if not seizableSeat(ped) then return false end
        elseif rule.inVehicles == false then
            return false
        end
    end
    if IsPedAPlayer(ped) then return true end
    if rule.animals == false and not IsPedHuman(ped) then return false end
    if rule.scripted == false and IsEntityAMissionEntity(ped) and not isDummy(ped) then return false end
    return true
end

-- One line about a ped for the trace log.
local function describe(ped)
    if ped == PlayerPedId() then return 'self' end
    return ('ped %d model %d type %d net %s%s'):format(ped, GetEntityModel(ped), GetPedType(ped),
        NetworkGetEntityIsNetworked(ped) and tostring(NetworkGetNetworkIdFromEntity(ped)) or 'local',
        IsPedAPlayer(ped) and ' (player)' or '')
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

local function pedIsHeld(ped)
    for _, h in pairs(holds) do
        if h.ped == ped then return true end
    end
    return false
end

local function playLoop(ped, a)
    CreateThread(function()
        -- the hold may have ended while the animation was loading: then do nothing
        if loadDict(a[1]) and DoesEntityExist(ped) and pedIsHeld(ped) and not IsPedDeadOrDying(ped, true) then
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

-- Actions that seize, move or frighten: refused for peds Config.Peds rules out.
local GUARDED = { grab = true, blast = true, pull = true, flee = true, terror = true }

function Act.Apply(ent, action, params)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return end
    if GUARDED[action] and not Act.Eligible(ent, action == 'grab' and Act.SeizesVehicles()) then return end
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
-- Holds (grabs) – one thread while any exist
-------------------------------------------------------------------------------

local function pedHasOtherHold(ped, exceptKey)
    for key, h in pairs(holds) do
        if key ~= exceptKey and h.ped == ped then return true end
    end
    return false
end

-- Put back everything a hold changes on a ped.
local function restore(ped, isSelf)
    FreezeEntityPosition(ped, false)
    StopAnimTask(ped, ANIM.writhe[1], ANIM.writhe[2], 2.0)
    if isSelf then
        ClearPedTasks(ped)
    elseif not isDummy(ped) then
        SetBlockingOfNonTemporaryEvents(ped, false)   -- the NPC reacts to the world again
    end
end

local function endHold(key, why)
    local h = holds[key]
    if not h then return end
    holds[key] = nil
    local ped = h.ped
    Obt.Trace('hold end (%s) %s', tostring(why), DoesEntityExist(ped) and describe(ped) or 'ped gone')
    if DoesEntityExist(ped) and not pedHasOtherHold(ped, key) then
        if h.self or not NetworkGetEntityIsNetworked(ped) or NetworkHasControlOfEntity(ped) then
            restore(ped, h.self)
        else
            -- the NPC changed network owner while pinned: only its new owner can let it go
            TriggerServerEvent('obt:unhold', NetworkGetNetworkIdFromEntity(ped))
        end
    end
    if h.self then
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

-- Controls a pinned player may not use: sprint, jump, enter a vehicle, attack, aim, move, cover, melee.
local HELD_CONTROLS = { 21, 22, 23, 24, 25, 30, 31, 44, 140, 141, 142, 143, 257, 263 }

-- Only a player who is held THEMSELVES needs this every frame (their controls have to be
-- switched off again each frame). Holds on NPCs are looked at five times a second: enough for
-- damage once a second and for noticing a dead or vanished victim.
-- Every new hold starts a fresh thread (the older one ends when it wakes), so a player who is
-- seized while the loop sleeps between two looks at an NPC is pinned at once.
local holdGen = 0
local function ensureHoldThread()
    holdGen = holdGen + 1
    local mine = holdGen
    CreateThread(function()
        while mine == holdGen and next(holds) ~= nil do
            local now = GetGameTimer()
            local me = PlayerPedId()
            local everyFrame = false
            for key, h in pairs(holds) do
                local ped = h.ped
                local selfHeld = h.self and ped == me
                if selfHeld then everyFrame = true end
                if selfHeld or now >= (h.lookAt or 0) then
                    h.lookAt = now + 200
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
                        if selfHeld then
                            -- victim controls: pinned, can't attack; mash to struggle free
                            for i = 1, #HELD_CONTROLS do DisableControlAction(0, HELD_CONTROLS[i], true) end
                            if IsDisabledControlJustPressed(0, Config.Keys.struggle) then
                                h.done = h.done + 1
                                Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.06)
                            end
                            if h.shown ~= h.done then
                                -- the bar is told only when it changes, not sixty times a second
                                h.shown = h.done
                                UI.Struggle(true, h.done / h.taps, 'Mash [SPACE] to break free')
                            end
                            if h.done >= h.taps then
                                TriggerServerEvent('obt:freed', h.from, h.tag)
                                endHold(key, 'freed')
                            end
                        end
                    end
                end
            end
            Wait(everyFrame and 0 or 200)
        end
    end)
end

-- A place to stand beside `veh`: `side` is -1 (its left) or 1 (its right), `half` half its width,
-- `along` how far forward of its middle. nil when that place is a drop, or behind a wall.
local function standBeside(veh, side, half, along, from)
    local c = GetOffsetFromEntityInWorldCoords(veh, side * (half + 0.7), along, 0.0)
    local spot = groundAt(c)
    if not Obt.SaneV3(spot) or math.abs(spot.z - c.z) > 2.5 then return nil end
    -- world geometry only (1); the vehicle itself is not in the way
    local probe = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z + 0.3, spot.x, spot.y, spot.z + 0.9, 1, veh, 7)
    local _, hit = GetShapeTestResult(probe)
    if hit == 1 or hit == true then return nil end
    return spot
end

-- Someone is seized while sitting in a vehicle: the arms catch the vehicle too. It is stopped
-- where it is (by the machine that moves it), and a place is found for the victim to stand:
-- beside the vehicle, on the side they sat on if there is room, else on the other.
-- Returns that place; nil when the ped is on foot or there is no room on either side.
local function catchVehicle(ped)
    if not IsPedInAnyVehicle(ped, false) then return nil end
    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return nil end
    local model = GetEntityModel(veh)
    Obt.Trace('hold: %s is taken out of vehicle model %d', describe(ped), model)
    if not NetworkGetEntityIsNetworked(veh) or NetworkHasControlOfEntity(veh) then
        SetVehicleForwardSpeed(veh, 0.0)
        -- its driver is the one being taken: the engine dies with the grab (it starts again
        -- normally when somebody drives it)
        if GetPedInVehicleSeat(veh, -1) == ped then SetVehicleEngineOn(veh, false, true, false) end
    end
    local pos = GetEntityCoords(ped)
    local seat = GetOffsetFromEntityGivenWorldCoords(veh, pos.x, pos.y, pos.z)
    local lo, hi = GetModelDimensions(model)
    local half = 1.0
    if type(lo) == 'vector3' and type(hi) == 'vector3' then half = Obt.Num(math.max(hi.x, -lo.x), 0.3, 3.0, 1.0) end
    local side = seat.x < 0.0 and -1.0 or 1.0
    return standBeside(veh, side, half, seat.y, pos) or standBeside(veh, -side, half, seat.y, pos)
end

local function startHold(ped, p, fromSid)
    if type(p.tag) ~= 'string' or not Act.Eligible(ped, Act.SeizesVehicles()) then return end
    local key = tostring(ped) .. ':' .. p.tag
    local isSelf = (ped == PlayerPedId())
    local h = holds[key] or {}
    h.ped, h.tag, h.from, h.self = ped, p.tag, fromSid, isSelf
    h.untilMs = GetGameTimer() + math.floor(Obt.Num(p.dur, 0.5, Config.Security.maxHoldSeconds, 5) * 1000)
    h.dps = Obt.Num(p.dps, 0, 50, 0)
    h.nextDmg = GetGameTimer() + 1000
    h.taps = Obt.Num(p.taps, 1, 60, 12)
    h.done = h.done or 0
    holds[key] = h

    h.shown, h.lookAt = nil, 0
    Act.Watch()
    Obt.Trace('hold start %s', describe(ped))
    h.anim = ANIM.writhe
    -- in a vehicle: it is stopped, and the victim is set down beside it (no room there: they
    -- stay where the seat was)
    local beside = catchVehicle(ped)
    -- ClearPedTasksImmediately also takes a ped out of a vehicle seat and out of a ragdoll,
    -- so the ped is on its feet and idle before it is pinned
    ClearPedTasksImmediately(ped)
    if beside then SetEntityCoords(ped, beside.x, beside.y, beside.z, false, false, false, false) end
    FreezeEntityPosition(ped, true)
    if isSelf then
        UI.Toast('Arms of shadow have you! Mash [SPACE] to break free.', 'error')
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
    local amt = Obt.Num(p.amt, 0, Config.Security.maxDamage, 0)
    if amt > 0 then ApplyDamageToPed(ped, math.floor(amt), false) end
    local rag = Obt.Num(p.ragdoll, 0, 5000, 0)
    -- a pinned ped is not ragdolled: a frozen ragdoll is a broken ped
    if rag > 0 and not pedIsHeld(ped) and not IsPedInAnyVehicle(ped, false) then
        SetPedToRagdoll(ped, math.floor(rag), math.floor(rag), 0, false, false, false)
    end
    if ped == PlayerPedId() then
        Screen.Flash('#1a0010', 160)
        Sfx.Play('hit')
    end
end

EXEC.blast = function(ped, p)
    local amt = Obt.Num(p.amt, 0, Config.Security.maxDamage, 0)
    if amt > 0 then ApplyDamageToPed(ped, math.floor(amt), false) end
    -- the blow tears a pinned ped out of whatever holds it, so nothing frozen is ever pushed
    if pedIsHeld(ped) then
        for key, h in pairs(holds) do
            if h.ped == ped then endHold(key, 'blast') end
        end
    end
    local pos = GetEntityCoords(ped)
    local from = Obt.V3(p.from) or pos
    local dir = pos - from
    local l = #dir
    dir = (l > 0.01 and l < 500.0) and dir / l or vector3(0.0, 1.0, 0.0)
    local f = Obt.Num(p.force, 0, 40, 10)
    -- only something that is on foot, alive, loose and has a body in the world can be thrown
    if not IsPedInAnyVehicle(ped, true) and not IsEntityPositionFrozen(ped) and not IsPedDeadOrDying(ped, true)
       and DoesEntityHavePhysics(ped) and Obt.SaneV3(dir) then
        SetPedToRagdoll(ped, 2500, 3500, 0, false, false, false)
        ApplyForceToEntity(ped, 1, dir.x * f, dir.y * f, f * 0.45, 0.0, 0.0, 0.0, 0, false, true, true, false, true)
    end
    if ped == PlayerPedId() then
        Screen.Shake('MEDIUM_EXPLOSION_SHAKE', 0.6)
        Screen.Flash('#000000', 350)
        Sfx.Play('impact')
    end
end

EXEC.grab = function(ped, p, from) startHold(ped, p, from) end

EXEC.release = function(ped, p)
    local found = false
    for key, h in pairs(holds) do
        if h.ped == ped and (p.tag == '' or h.tag == p.tag) then
            endHold(key, 'released')
            found = true
        end
    end
    -- no record here: the ped was pinned by a machine that no longer owns it. Let it go anyway.
    if not found and not pedIsHeld(ped) and ped ~= PlayerPedId() and IsEntityPositionFrozen(ped)
       and IsEntityPlayingAnim(ped, ANIM.writhe[1], ANIM.writhe[2], 3) then
        restore(ped, false)
    end
end

EXEC.pull = function(ped, p)
    local to = Obt.V3(p.to)
    if not to then return end
    to = groundAt(to)
    if not Obt.SaneV3(to) then return end
    local isSelf = ped == PlayerPedId()
    if IsPedInAnyVehicle(ped, true) then
        if not isSelf then return end          -- an NPC in a vehicle stays where it is
        ClearPedTasksImmediately(ped)          -- we are taken out of the seat first
    end
    local from = GetEntityCoords(ped)
    Fx.Burst('burst', from, 1.0)
    SetEntityCoords(ped, to.x, to.y, to.z, false, false, false, false)
    Fx.Burst('appear', to, 1.0)
    if isSelf then
        Screen.Postfx(Config.Screen.teleportPostfx, 0)
        Sfx.Play('teleport')
        UI.Toast('Something dragged you through the shadows!', 'warn')
    elseif not pedIsHeld(ped) then
        SetPedToRagdoll(ped, 800, 1200, 0, false, false, false)
    end
end

EXEC.flee = function(ped, p, from)
    if ped == PlayerPedId() or IsPedAPlayer(ped) then return end
    if pedHasOtherHold(ped, nil) then return end                 -- pinned peds can't run
    if isDummy(ped) then return end                              -- /obt_tp test dummies stand still
    local ply = GetPlayerFromServerId(tonumber(from) or -1)
    local casterPed = ply ~= -1 and GetPlayerPed(ply) or 0
    if casterPed == 0 or not DoesEntityExist(casterPed) then return end
    TaskSmartFleePed(ped, casterPed, 60.0, math.floor(Obt.Num(p.ms, 500, 20000, 6000)), false, false)
end

EXEC.blind = function(ped, p)
    local dur = math.floor(Obt.Num(p.dur, 0.5, 15, 2) * 1000)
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
    SetPedAccuracy(ped, math.floor(Obt.Num(p.acc, 0, 100, 5)))
end

-- Fear of the Dark: frightening shapes writhe in the shadows around the victim.
-- NPCs run in terror; a player's own screen darkens, sways and fills with shapes.
local terrorUntil = 0
local SHAPE = { seg = 10, r0 = 0.2, r1 = 0.06, sway = 0.3, lift = 0.4 }   -- refilled for each shape
EXEC.terror = function(ped, p, from)
    local secs = Obt.Num(p.dur, 1, 20, 8)
    local dur = math.floor(secs * 1000)
    if ped ~= PlayerPedId() then
        if IsPedAPlayer(ped) then return end
        EXEC.flee(ped, { ms = dur }, from)
        EXEC.blind(ped, { dur = secs, acc = 5 })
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
                SHAPE.phase = sd.ph
                Draw.Tentacle(base, tip, t, SHAPE)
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
    if not fn or not ent or ent == 0 or not DoesEntityExist(ent) or not IsEntityAPed(ent) then return end
    if type(params) ~= 'table' then params = {} end
    Obt.Trace('act %s on %s', action, describe(ent))
    local ok, err = pcall(fn, ent, params, fromSid)
    if not ok then Obt.Log('error', 'action %s failed: %s', action, tostring(err)) end
end

-- Restore NPC accuracy after blinding, and every few seconds look for an NPC that is still
-- pinned although nothing here holds it (its owner changed, or a message was lost): let it go.
--
-- Looking through every ped costs a call or two per ped, so it is only done while a pinned NPC
-- can exist at all: for a minute after anything of this resource happened near this player
-- (a power of their own, someone else's visuals, an action or a hold arriving). Act.Watch()
-- marks that moment. The rest of the time this thread wakes every two seconds and goes back
-- to sleep.
local watchUntil = 0
function Act.Watch(ms)
    local t = GetGameTimer() + (ms or 60000)
    if t > watchUntil then watchUntil = t end
end
AddEventHandler('obt:stateChanged', function() Act.Watch() end)

CreateThread(function()
    local sweepAt = 0
    while true do
        local now = GetGameTimer()
        -- (also while a power of ours or anyone's visuals are still up, however long they last)
        local watching = now < watchUntil or (Remote and Remote.Any()) or (Runner and next(Runner.active) ~= nil) or false
        if not watching and next(blinded) == nil then
            Wait(2000)
        else
            Wait(500)
            now = GetGameTimer()
            for ped, b in pairs(blinded) do
                if not DoesEntityExist(ped) then
                    blinded[ped] = nil
                elseif now >= b.untilMs then
                    SetPedAccuracy(ped, b.acc)
                    blinded[ped] = nil
                end
            end
            if watching and now >= sweepAt then
                sweepAt = now + 4000
                local me = PlayerPedId()
                local pool = GetGamePool('CPed')
                for i = 1, #pool do
                    local ped = pool[i]
                    if ped ~= me and IsEntityPositionFrozen(ped) and not IsPedAPlayer(ped) and not pedIsHeld(ped)
                       and IsEntityPlayingAnim(ped, ANIM.writhe[1], ANIM.writhe[2], 3)
                       and (not NetworkGetEntityIsNetworked(ped) or NetworkHasControlOfEntity(ped)) then
                        Obt.Trace('sweep: freeing a leftover pinned %s', describe(ped))
                        restore(ped, false)
                    end
                end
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
    Act.Watch()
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
---Living peds within `radius` of `center` that a power may touch (see Act.Eligible). The local
---player and power-spawned entities are excluded.
---@param includePlayers boolean include other players' peds (default true)
---@param fromVehicle boolean|nil true = people sitting in vehicles count too (see Act.Eligible)
function Act.PedsNear(center, radius, includePlayers, fromVehicle)
    local out, me = {}, PlayerPedId()
    local pool = GetGamePool('CPed')
    local cx, cy, cz, r2 = center.x, center.y, center.z, radius * radius
    for i = 1, #pool do
        local ped = pool[i]
        if ped ~= me then
            -- distance first: one call per ped. The other questions (a handful of calls each)
            -- are only asked about the few that are close enough.
            local c = GetEntityCoords(ped)
            local dx, dy, dz = c.x - cx, c.y - cy, c.z - cz
            if dx * dx + dy * dy + dz * dz <= r2 and not Targeting.ignore[ped] and Act.Eligible(ped, fromVehicle)
               and (includePlayers ~= false or not IsPedAPlayer(ped)) then
                out[#out + 1] = ped
            end
        end
    end
    return out
end
