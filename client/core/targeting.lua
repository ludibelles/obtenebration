-- client/core/targeting.lua
-- Client-side target gathering, so powers never need typed arguments.
--
-- Targeting.Run(spec) blocks (call it from a thread) and returns a result table or nil:
--   spec.mode  = 'point'   ground/aim point within range (Shroud, Shadowstep, Perspective)
--              | 'ped'     a ped/player under or near the crosshair (Darkness Within, Oubliette)
--              | 'pointOrPed'  either: returns .ped when a ped is under the crosshair
--   spec.range, spec.label, spec.auto (self-test: pick automatically, no prompt)
--   spec.cam   optional scripted camera handle to aim from (Shadow Lair)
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
    local best, bestAng = nil, coneDeg
    for _, ped in ipairs(GetGamePool('CPed')) do
        if not isIgnored(ped) and not IsPedDeadOrDying(ped, true) then
            local pp = GetEntityCoords(ped) + vector3(0.0, 0.0, 0.3)
            if #(pp - origin) <= range then
                local v = pp - camPos
                local l = #v
                if l > 0.5 then
                    local cosA = (v.x * dir.x + v.y * dir.y + v.z * dir.z) / l
                    local ang = math.deg(math.acos(Obt.Clamp(cosA, -1.0, 1.0)))
                    if ang < bestAng and HasEntityClearLosToEntity(me, ped, 17) then
                        best, bestAng = ped, ang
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

local function drawPreview(spec, origin, p, ped, t)
    local col = Config.Draw.target
    if spec.mode == 'ped' or (spec.mode == 'pointOrPed' and ped) then
        if ped then
            -- lock-on highlight drawn with world markers only. The ped itself is never touched
            -- (no entity draw-outline natives: they are unstable on peds/players and are banned here).
            local pp = GetEntityCoords(ped)
            local feet = pp - vector3(0.0, 0.0, 0.95)
            Draw.Chevron(pp + vector3(0.0, 0.0, 1.35 + math.sin(t * 6.0) * 0.08), 0.45, col)
            Draw.Ring(feet, 0.75, col, t * 90.0)
            Draw.Ring(feet + vector3(0.0, 0.0, 0.02), 0.55 + math.sin(t * 5.0) * 0.05, { col[1], col[2], col[3], 120 }, -t * 120.0)
            Draw.Cylinder(feet, 0.62, 2.1, { col[1], col[2], col[3], 28 })
        end
    end
    if spec.mode ~= 'ped' and not ped then
        local pulse = 0.85 + math.sin(t * 5.0) * 0.12
        Draw.Ring(p + vector3(0.0, 0.0, 0.03), (spec.previewRadius or 0.9) * pulse, col, t * 60.0)
        Draw.Cylinder(p, 0.06, 2.2, { col[1], col[2], col[3], 90 })
    end
    -- faint range ring around the origin
    Draw.Ring(origin - vector3(0.0, 0.0, 0.95), spec.range, { col[1], col[2], col[3], 35 })
end

local function disableDuringTargeting()
    for _, c in ipairs({ 24, 25, 38, 44, 140, 141, 142, 143, 194, 200, 257, 263, 264 }) do
        DisableControlAction(0, c, true)
    end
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
    while true do
        local t = GetGameTimer() / 1000.0
        if spec.origin == nil then origin = GetEntityCoords(PlayerPedId()) end
        disableDuringTargeting()
        local p, ped = evaluate(spec, origin)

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
        if GetGameTimer() > deadline then reason = 'timeout' break end
        if IsEntityDead(PlayerPedId()) then reason = 'dead' break end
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

-------------------------------------------------------------------------------
-- Scripted-camera helpers shared by Perspective, Lair and Watchtower
-------------------------------------------------------------------------------

---Disable gameplay controls while a scripted camera is in use, keeping look, chat,
---push-to-talk and the confirm/cancel keys readable through IsDisabledControl*.
function Targeting.CamControls()
    DisableAllControlActions(0)
    for _, c in ipairs({ 1, 2, 245, 249 }) do EnableControlAction(0, c, true) end
end

---Apply mouse/stick look to a rotation (x = pitch, z = heading). Returns the new rotation.
function Targeting.MouseLook(rot, sens, minPitch, maxPitch)
    sens = sens or 6.0
    local lx = GetDisabledControlNormal(0, 1)
    local ly = GetDisabledControlNormal(0, 2)
    local pitch = Obt.Clamp(rot.x - ly * sens, minPitch or -80.0, maxPitch or 70.0)
    local heading = (rot.z - lx * sens) % 360.0
    return vector3(pitch, 0.0, heading)
end

---Was an "exit camera" key pressed this frame?
function Targeting.ExitPressed()
    local K = Config.Keys
    return IsDisabledControlJustPressed(0, K.confirm) or IsDisabledControlJustPressed(0, K.cancel)
        or IsDisabledControlJustPressed(0, K.cancel2)
end

---Create a scripted camera, make it active and blend into it. Register it with ctx:cam()
---so the runner blends back, destroys it and clears focus on stop.
function Targeting.CreateCam(pos, rot, fov, easeMs)
    local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, rot.x, rot.y, rot.z,
        fov or 60.0, false, 2)
    SetCamActive(cam, true)
    RenderScriptCams(true, (easeMs or 600) > 0, easeMs or 600, true, false)
    SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)
    return cam
end

---Planar movement input (WASD / left stick) relative to a heading. Returns a unit-ish vector.
function Targeting.MoveInput(heading)
    local fwd = -GetDisabledControlNormal(0, 31)   -- W/S (W = negative)
    local side = GetDisabledControlNormal(0, 30)   -- A/D
    local h = math.rad(heading)
    local f = vector3(-math.sin(h), math.cos(h), 0.0)
    local r = vector3(math.cos(h), math.sin(h), 0.0)
    return f * fwd + r * side
end
