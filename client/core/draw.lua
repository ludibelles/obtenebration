-- client/core/draw.lua
-- Procedural per-frame visuals built from DrawMarker: spheres, rings, cylinders,
-- animated tentacles and life-drain beams. Call these every frame from a tick.

Draw = {}

local SPHERE = 28      -- MarkerTypeDebugSphere
local CYL    = 1       -- MarkerTypeVerticalCylinder
local RING   = 25      -- MarkerTypeHorizontalCircleSkinny
local CHEVRON= 2       -- MarkerTypeThickChevronUp
local sphereK = Config.Draw.sphereScale or 1.0

local function marker(t, p, sx, sy, sz, c, rotZ, faceCam, rotX)
    DrawMarker(t, p.x, p.y, p.z, 0.0, 0.0, 0.0, rotX or 0.0, 0.0, rotZ or 0.0, sx, sy, sz,
        c[1], c[2], c[3], c[4], false, faceCam or false, 2, false, nil, nil, false)
end

---Sphere of `radius` metres.
function Draw.Sphere(p, radius, c)
    local s = radius * sphereK
    marker(SPHERE, p, s, s, s, c or Config.Draw.shadow)
end

---Flat ring on the ground, `radius` metres.
function Draw.Ring(p, radius, c, rotZ)
    local d = radius * 2.0
    marker(RING, p, d, d, 1.0, c or Config.Draw.accent, rotZ)
end

---Vertical cylinder (wall) of `radius` and `height`, base at p.
function Draw.Cylinder(p, radius, height, c)
    local d = radius * 2.0
    marker(CYL, p, d, d, height, c or Config.Draw.shadowSoft)
end

function Draw.Chevron(p, size, c)
    -- type 2 points up by default; rotate 180 degrees on X so it points down at the target
    marker(CHEVRON, p, size, size, size, c or Config.Draw.target, 0.0, false, 180.0)
end

local function bezier(a, b, ctrl, t)
    local u = 1.0 - t
    return a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t)
end

---Animated tentacle from `base` to `tip`.
---@param o table|nil { seg=16, r0=0.22, r1=0.05, sway=0.35, phase=0, lift=1.0, color=, accentEvery=4 }
function Draw.Tentacle(base, tip, timeSec, o)
    o = o or {}
    local seg   = o.seg or 16
    local r0    = o.r0 or 0.22
    local r1    = o.r1 or 0.05
    local sway  = o.sway or 0.35
    local phase = o.phase or 0.0
    local col   = o.color or Config.Draw.shadow
    local acc   = Config.Draw.accent

    local mid  = (base + tip) * 0.5
    local span = #(tip - base)
    local ctrl = mid + vector3(0.0, 0.0, (o.lift or 1.0) * math.max(0.4, span * 0.35))
    -- lateral axis for the sine wobble
    local dir = tip - base
    local side = vector3(-dir.y, dir.x, 0.0)
    local sl = #side
    if sl < 0.001 then side = vector3(1.0, 0.0, 0.0) else side = side / sl end

    for i = 0, seg do
        local t = i / seg
        local p = bezier(base, tip, ctrl, t)
        local w = math.sin(timeSec * 3.2 + phase + t * 5.0) * sway * math.sin(t * math.pi)
        p = p + side * w + vector3(0.0, 0.0, math.cos(timeSec * 2.1 + phase + t * 4.0) * sway * 0.4 * t)
        local r = r0 + (r1 - r0) * t
        if o.accentEvery and i % o.accentEvery == 0 and i > 0 then
            Draw.Sphere(p, r * 1.15, acc)
        end
        Draw.Sphere(p, r, col)
    end
end

---Flowing beam of shadow from `from` to `to` (particles travel toward `to`).
function Draw.Beam(from, to, timeSec, o)
    o = o or {}
    local n     = o.count or 18
    local speed = o.speed or 0.9
    local col   = o.color or Config.Draw.shadow
    local acc   = Config.Draw.accent
    local dir   = to - from
    local len   = #dir
    if len < 0.05 then return end
    local side = vector3(-dir.y, dir.x, 0.0)
    local sl = #side
    side = sl > 0.001 and side / sl or vector3(1.0, 0.0, 0.0)
    for i = 0, n - 1 do
        local f = ((i / n) + timeSec * speed) % 1.0
        local p = from + dir * f
        local wob = math.sin(timeSec * 6.0 + i * 1.7) * 0.18 * math.sin(f * math.pi)
        p = p + side * wob + vector3(0.0, 0.0, math.cos(timeSec * 5.0 + i) * 0.12 * math.sin(f * math.pi))
        local r = 0.07 + 0.09 * math.sin(f * math.pi)
        Draw.Sphere(p, r, (i % 3 == 0) and acc or col)
    end
    DrawLine(from.x, from.y, from.z, to.x, to.y, to.z, acc[1], acc[2], acc[3], 120)
end

---Simple 3D text (used for test dummies and debug).
function Draw.Text3D(p, text, scale)
    local onScreen, x, y = World3dToScreen2d(p.x, p.y, p.z)
    if not onScreen then return end
    SetTextScale(0.0, scale or 0.32)
    SetTextFont(4)
    SetTextCentre(true)
    SetTextOutline()
    SetTextColour(235, 225, 255, 230)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

---Bone world position for a ped (boneId = SKEL_* id).
function Draw.Bone(ped, boneId)
    return GetPedBoneCoords(ped, boneId, 0.0, 0.0, 0.0)
end

-- Common ped bone ids
Bones = {
    root   = 0,     pelvis = 11816, spine = 24817, spine3 = 24818, neck = 39317, head = 31086,
    lHand  = 18905, rHand  = 57005, lFoot = 14201, rFoot  = 52301,
    lForearm = 61163, rForearm = 28252, lCalf = 63931, rCalf = 36864,
}
