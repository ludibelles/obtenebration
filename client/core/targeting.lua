-- client/core/targeting.lua
-- Client-side target gathering, so powers never need typed arguments.
--
-- Targeting.Run(spec) blocks (call it from a thread) and returns a result table or nil:
--   spec.mode  = 'point'   ground/aim point within range (Shroud of Night, Arms, Shadowstep)
--              | 'ped'     a ped/player under or near the crosshair (Fear of the Dark, Shadow Mark)
--              | 'pointOrPed'  either: returns .ped when a ped is under the crosshair
--   spec.range, spec.label, spec.auto (self-test: pick automatically, no prompt)
--   spec.cam   optional scripted camera handle to aim from instead of the gameplay camera
--   spec.origin optional vector3: range is measured from here instead of the player
-- Result: { coords = vector3, ped = entity|nil }

Targeting = { active = false }

local K = Config.Keys

local function rotToDir(rot)
    local z, x = math.rad(rot.z), math.rad(rot.x)
    local c = math.abs(math.cos(x))
    return vector3(-math.sin(z) * c, math.cos(z) * c, math.sin(x))
end
Targeting.RotToDir = rotToDir

---Ignore list: our own ped, our vehicle and anything a power flagged as ours (Shadow Twin).
Targeting.ignore = {}

local function isIgnored(ent)
    if ent == PlayerPedId() then return true end
    return Targeting.ignore[ent] == true
end

---Raycast from a camera position/rotation. Returns hit, endCoords, entity.
function Targeting.Ray(camPos, camRot, length, flags, ignoreEnt)
    local dir = rotToDir(camRot)
    local to = camPos + dir * length
    local h = StartExpensiveSynchronousShapeTestLosProbe(camPos.x, camPos.y, camPos.z, to.x, to.y, to.z, flags or -1, ignoreEnt or PlayerPedId(), 7)
    local _, hit, endCoords, _, ent = GetShapeTestResult(h)
    return hit == 1 or hit == true, endCoords, ent, dir
end

---Best ped within `coneDeg` of the camera ray, in range, with line of sight.
function Targeting.PedInCone(camPos, dir, range, coneDeg, origin)
    local me = PlayerPedId()
    local best, bestCos = nil, math.cos(math.rad(coneDeg))
    local pool = GetGamePool('CPed')
    local ox, oy, oz, r2 = origin.x, origin.y, origin.z, range * range
    local cx, cy, cz = camPos.x, camPos.y, camPos.z
    for i = 1, #pool do
        local ped = pool[i]
        if ped ~= me and Targeting.ignore[ped] ~= true then
            -- one call per ped (where is it?); everything else is asked only about a ped that is
            -- in range AND nearer the crosshair than the best so far
            local c = GetEntityCoords(ped)
            local px, py, pz = c.x, c.y, c.z + 0.3
            local dx, dy, dz = px - ox, py - oy, pz - oz
            if dx * dx + dy * dy + dz * dz <= r2 then
                local vx, vy, vz = px - cx, py - cy, pz - cz
                local l = math.sqrt(vx * vx + vy * vy + vz * vz)
                if l > 0.5 then
                    local cosA = (vx * dir.x + vy * dir.y + vz * dir.z) / l
                    if cosA > bestCos and not IsPedDeadOrDying(ped, true) and HasEntityClearLosToEntity(me, ped, 17) then
                        best, bestCos = ped, cosA
                    end
                end
            end
        end
    end
    return best
end

---Nearest valid ped to a point (self-test auto mode).
function Targeting.NearestPed(origin, range)
    local best, bd = nil, range
    for _, ped in ipairs(GetGamePool('CPed')) do
        if not isIgnored(ped) and not IsPedDeadOrDying(ped, true) then
            local d = #(GetEntityCoords(ped) - origin)
            if d < bd then best, bd = ped, d end
        end
    end
    return best
end

local function clampToRange(origin, p, range)
    local flat = vector3(p.x - origin.x, p.y - origin.y, 0.0)
    local d = #flat
    if d > range then
        p = vector3(origin.x + flat.x / d * range, origin.y + flat.y / d * range, p.z)
        p = Act.GroundAt(p)
    end
    return p
end

---Evaluate the current aim. Returns coords, ped.
local function evaluate(spec, origin)
    local camPos, camRot
    if spec.cam then
        camPos, camRot = GetCamCoord(spec.cam), GetCamRot(spec.cam, 2)
    else
        camPos, camRot = GetGameplayCamCoord(), GetGameplayCamRot(2)
    end
    local length = spec.range + #(camPos - origin) + 5.0
    local wantPed = spec.mode ~= 'point'
    local flags = wantPed and (1 + 2 + 4 + 8 + 16) or (1 + 16)
    local hit, endCoords, ent, dir = Targeting.Ray(camPos, camRot, length, flags, PlayerPedId())

    local ped
    if wantPed then
        if hit and ent and ent ~= 0 and IsEntityAPed(ent) and not isIgnored(ent) and not IsPedDeadOrDying(ent, true)
           and #(GetEntityCoords(ent) - origin) <= spec.range then
            ped = ent
        else
            ped = Targeting.PedInCone(camPos, dir, spec.range, Config.Targeting.pedConeDeg, origin)
        end
    end

    local p
    if hit then
        p = endCoords
    else
        p = camPos + dir * length
        p = Act.GroundAt(p)
    end
    p = clampToRange(origin, p, spec.range)
    return p, ped
end

-- the reticle's colours at their different strengths, made once
local TC = Config.Draw.target
local COL_120, COL_28 = { TC[1], TC[2], TC[3], 120 }, { TC[1], TC[2], TC[3], 28 }
local COL_90, COL_35 = { TC[1], TC[2], TC[3], 90 }, { TC[1], TC[2], TC[3], 35 }
local UP_SMALL = vector3(0.0, 0.0, 0.02)

local function drawPreview(spec, origin, p, ped, t)
    local col = TC
    if spec.mode == 'ped' or (spec.mode == 'pointOrPed' and ped) then
        if ped then
            -- lock-on highlight drawn with world markers only. The ped itself is never touched
            -- (no entity draw-outline natives: they are unstable on peds/players and are banned here).
            local pp = GetEntityCoords(ped)
            local feet = pp - vector3(0.0, 0.0, 0.95)
            Draw.Chevron(pp + vector3(0.0, 0.0, 1.35 + math.sin(t * 6.0) * 0.08), 0.45, col)
            Draw.Ring(feet, 0.75, col, t * 90.0)
            Draw.Ring(feet + UP_SMALL, 0.55 + math.sin(t * 5.0) * 0.05, COL_120, -t * 120.0)
            Draw.Cylinder(feet, 0.62, 2.1, COL_28)
        end
    end
    if spec.mode ~= 'ped' and not ped then
        local pulse = 0.85 + math.sin(t * 5.0) * 0.12
        Draw.Ring(p + vector3(0.0, 0.0, 0.03), (spec.previewRadius or 0.9) * pulse, col, t * 60.0)
        Draw.Cylinder(p, 0.06, 2.2, COL_90)
    end
    -- faint range ring around the origin
    Draw.Ring(origin - vector3(0.0, 0.0, 0.95), spec.range, COL_35)
end

local AIM_CONTROLS = { 24, 25, 38, 44, 140, 141, 142, 143, 194, 200, 257, 263, 264 }
local function disableDuringTargeting()
    for i = 1, #AIM_CONTROLS do DisableControlAction(0, AIM_CONTROLS[i], true) end
end

---Blocking target selection. Returns result or nil when cancelled/no target.
function Targeting.Run(spec)
    local origin = spec.origin or GetEntityCoords(PlayerPedId())

    if spec.auto then
        -- self-test: no prompt, pick sensible targets automatically
        local ped = (spec.mode ~= 'point') and Targeting.NearestPed(origin, spec.range) or nil
        if spec.mode == 'ped' and not ped then return nil, 'no_target' end
        local fwd = GetEntityForwardVector(PlayerPedId())
        local p = ped and GetEntityCoords(ped) or Act.GroundAt(origin + fwd * math.min(spec.range, spec.autoDistance or 8.0))
        if spec.mode == 'pointOrPed' and not spec.autoPreferPed then ped = nil end
        return { coords = p, ped = ped }
    end

    Targeting.active = true
    Targeting.cancelRequested = false
    local keys = { { 'E', 'Confirm' }, { 'LMB', 'Confirm' }, { 'Backspace', 'Cancel' } }
    UI.Prompt({ title = spec.label or 'Obtenebration', text = spec.text or (spec.mode == 'ped' and 'Look at a target' or 'Select a point'), keys = keys })
    UI.Reticle(true)
    Sfx.Cue('select')

    local deadline = GetGameTimer() + Config.Targeting.timeout * 1000
    local result, reason
    local lastPed
    -- What is under the crosshair is worked out `scanMs` apart (a ray into the world, and for
    -- powers that take a person a look at every ped nearby): about 16 times a second. The marker
    -- is drawn and the keys are read every frame, from the latest answer.
    local scanMs = tonumber(Config.Targeting.scanMs) or 60
    local scanAt, p, ped = 0, nil, nil
    while true do
        local now = GetGameTimer()
        local t = now / 1000.0
        local me = PlayerPedId()
        if spec.origin == nil then origin = GetEntityCoords(me) end
        disableDuringTargeting()
        if now >= scanAt or not p then
            scanAt = now + scanMs
            p, ped = evaluate(spec, origin)
        elseif ped and not DoesEntityExist(ped) then
            ped = nil                              -- gone since the last look
        end

        if ped ~= lastPed then
            if ped then Sfx.Cue('hover') end
            UI.Reticle(true, ped and 'lock' or nil)   -- crosshair shows the lock, not the ped
            lastPed = ped
            if spec.mode == 'ped' then
                UI.Prompt({ title = spec.label, text = ped and 'Target locked' or 'Look at a target', keys = keys, tone = ped and 'ok' or 'normal' })
            end
        end
        drawPreview(spec, origin, p, ped, t)

        if IsDisabledControlJustPressed(0, K.confirm) or IsDisabledControlJustPressed(0, K.confirm2) then
            if spec.mode == 'ped' and not ped then
                Sfx.Play('deny')
                UI.Toast('No target under your crosshair.', 'warn')
            else
                result = { coords = p, ped = ped }
                break
            end
        end
        if IsDisabledControlJustPressed(0, K.cancel) or IsDisabledControlJustPressed(0, K.cancel2) or Targeting.cancelRequested then
            reason = 'cancelled'
            break
        end
        if now > deadline then reason = 'timeout' break end
        if IsEntityDead(me) then reason = 'dead' break end
        Wait(0)
    end

    UI.Prompt(nil)
    UI.Reticle(false)
    Targeting.active = false
    -- swallow the confirm/cancel press so it does not also trigger a game action this frame
    CreateThread(function()
        for _ = 1, 10 do
            DisableControlAction(0, K.confirm, true)
            DisableControlAction(0, K.confirm2, true)
            DisableControlAction(0, 200, true)
            Wait(0)
        end
    end)
    if result then Sfx.Play('confirm') end
    return result, reason
end

function Targeting.Cancel()
    if Targeting.active then Targeting.cancelRequested = true end
end
