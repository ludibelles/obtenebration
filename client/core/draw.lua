-- client/core/draw.lua
-- Procedural per-frame visuals. Call these every frame from a tick.
--
--   Smoke   Every shadow in this resource is drawn as ONE continuous ribbon of smoke: a strip
--           of soft-edged quads laid along a curve and turned to face the camera, painted with
--           our own textures (textures/smoke.png, textures/wisp.png). A tentacle is one piece
--           from root to tip; a wisp is one long strand that curls as it rises. Nothing is
--           built from separate balls.
--           The technique (camera-facing textured strips, DrawTexturedPoly) is the one the
--           werewolf-spellcraft resource uses for its pillars and beams, so both look alike.
--   Marks   A pool of pitch on the ground (a game decal, tinted black).
--   Markers Flat rings / chevrons, used only as aiming aids for the caster.
--
-- Nothing here is ever attached to, or changes, a ped, player or vehicle.

Draw = {}

local CFG = Config.Draw
local sin, cos, sqrt, floor, min, max, pi = math.sin, math.cos, math.sqrt, math.floor, math.min, math.max, math.pi

-------------------------------------------------------------------------------
-- Frame state: camera position and a triangle budget, refreshed once per frame
-------------------------------------------------------------------------------
local cam = { frame = -1, x = 0.0, y = 0.0, z = 0.0 }
local tris = 0        -- triangles drawn so far this frame
local lastTris = 0    -- total of the frame before (for /obt_debug)
local MAX_TRIS = CFG.maxTriangles or 3000
local SIGHT    = CFG.sight or 160.0

local function frame()
    local f = GetFrameCount()
    if cam.frame == f then return end
    cam.frame = f
    local p = GetFinalRenderedCamCoord()
    cam.x, cam.y, cam.z = p.x, p.y, p.z
    lastTris = tris
    tris = 0
end

---Metres from the camera to `p`.
local function away(p)
    local dx, dy, dz = p.x - cam.x, p.y - cam.y, p.z - cam.z
    return sqrt(dx * dx + dy * dy + dz * dz)
end

-------------------------------------------------------------------------------
-- Textures (made once, from the PNGs shipped in textures/)
-------------------------------------------------------------------------------
local txd   -- nil = not tried yet, false = could not be made, string = dictionary name

local function textures()
    if txd ~= nil then return txd end
    txd = false
    -- a fresh name every time: a dictionary from before a restart may still be alive
    local name = ('obt_smoke_%d'):format(GetGameTimer())
    local handle = CreateRuntimeTxd(name)
    if handle and handle ~= 0 then
        CreateRuntimeTextureFromImage(handle, 'smoke', 'textures/smoke.png')
        CreateRuntimeTextureFromImage(handle, 'wisp', 'textures/wisp.png')
        txd = name
    else
        Obt.Log('warn', 'smoke textures could not be created – drawing plain strips instead')
    end
    return txd
end

-------------------------------------------------------------------------------
-- The ribbon: one strip of quads through `n` points
-------------------------------------------------------------------------------
-- pts[i]  vector3      wid[i]  width in metres      alp[i]  alpha 0..255
-- Each point gets a side vector at right angles to both the curve and the line of sight, so
-- the strip always faces the camera. Neighbouring quads share their edge: no gaps, no joints.
local function ribbon(pts, n, wid, alp, tex, col, wMul, aMul)
    local t = textures()
    if not t then wMul, aMul = wMul * 0.55, aMul * 0.5 end   -- plain strips have hard edges: thinner, fainter
    local r, g, b = col[1], col[2], col[3]
    local cx, cy, cz = cam.x, cam.y, cam.z
    local plx, ply, plz, prx, pry, prz = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
    local sx, sy, sz = 0.0, 0.0, 0.0
    local inv = 1.0 / (n - 1)
    for i = 1, n do
        local p = pts[i]
        local a, c = pts[i > 1 and i - 1 or 1], pts[i < n and i + 1 or n]
        local ux, uy, uz = c.x - a.x, c.y - a.y, c.z - a.z
        local vx, vy, vz = cx - p.x, cy - p.y, cz - p.z
        local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        local len = sqrt(nx * nx + ny * ny + nz * nz)
        if len > 1e-5 then
            local h = wid[i] * wMul * 0.5 / len
            sx, sy, sz = nx * h, ny * h, nz * h
        end
        local lx, ly, lz = p.x - sx, p.y - sy, p.z - sz
        local rx, ry, rz = p.x + sx, p.y + sy, p.z + sz
        if i > 1 then
            local al = min(255, floor((alp[i - 1] + alp[i]) * 0.5 * aMul))
            if al > 2 then
                if tris + 2 > MAX_TRIS then return end
                tris = tris + 2
                if t then
                    -- u runs across the strip, v along it
                    local v0, v1 = (i - 2) * inv, (i - 1) * inv
                    DrawTexturedPoly(lx, ly, lz, plx, ply, plz, prx, pry, prz, r, g, b, al,
                        t, tex, 0.0, v1, 1.0, 0.0, v0, 1.0, 1.0, v0, 1.0)
                    DrawTexturedPoly(rx, ry, rz, lx, ly, lz, prx, pry, prz, r, g, b, al,
                        t, tex, 1.0, v1, 1.0, 0.0, v1, 1.0, 1.0, v0, 1.0)
                else
                    DrawPoly(lx, ly, lz, plx, ply, plz, prx, pry, prz, r, g, b, al)
                    DrawPoly(rx, ry, rz, lx, ly, lz, prx, pry, prz, r, g, b, al)
                end
            end
        end
        plx, ply, plz, prx, pry, prz = lx, ly, lz, rx, ry, rz
    end
end

-- scratch buffers, reused every call
local P, W, A = {}, {}, {}
local Q, W2 = {}, {}

local function bezier(a, b, ctrl, t)
    local u = 1.0 - t
    return a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t)
end

-------------------------------------------------------------------------------
-- Tentacle: one piece of smoke from `base` to `tip`
-------------------------------------------------------------------------------
---The curve, its sway and its reach are those of a living limb; what is drawn is a single
---strand of thick smoke with a soft violet edge and thinner strands winding round it.
---@param o table|nil { seg=14, r0=0.22, r1=0.05 (radius at root / tip, metres), sway=0.35,
---                     phase=0, lift=1.0, color={r,g,b,a}, strands=Config.Draw.strands }
function Draw.Tentacle(base, tip, timeSec, o)
    o = o or {}
    frame()
    local far = away(base)
    if far > SIGHT then return end

    local seg   = o.seg or 14
    local r0    = o.r0 or 0.22
    local r1    = o.r1 or 0.05
    local sway  = o.sway or 0.35
    local phase = o.phase or 0.0
    local col   = o.color or CFG.smoke
    local thick = CFG.thickness or 3.6

    local mid  = (base + tip) * 0.5
    local span = #(tip - base)
    local ctrl = mid + vector3(0.0, 0.0, (o.lift or 1.0) * max(0.4, span * 0.35))
    -- sideways axis for the sway
    local dir = tip - base
    local side = vector3(-dir.y, dir.x, 0.0)
    local sl = #side
    if sl < 0.001 then side = vector3(1.0, 0.0, 0.0) else side = side / sl end

    local n = seg + 1
    for i = 0, seg do
        local t = i / seg
        local p = bezier(base, tip, ctrl, t)
        local w = sin(timeSec * 3.2 + phase + t * 5.0) * sway * sin(t * pi)
        P[i + 1] = p + side * w + vector3(0.0, 0.0, cos(timeSec * 2.1 + phase + t * 4.0) * sway * 0.4 * t)
        -- swells travel from root to tip, so the smoke seems to flow along the limb
        local swell = 1.0 + 0.16 * sin(t * 9.0 - timeSec * 3.6 + phase)
        W[i + 1] = (r0 + (r1 - r0) * t) * thick * swell
        A[i + 1] = 255.0 * (1.0 - 0.45 * t * t)              -- thins toward the tip
    end

    -- three passes over the same curve: a wide violet edge, the frayed body, a dense spine
    local halo = CFG.halo
    ribbon(P, n, W, A, 'wisp', halo, 2.1, (halo[4] or 110) / 255)
    ribbon(P, n, W, A, 'smoke', col, 1.0, (col[4] or 235) / 255)
    ribbon(P, n, W, A, 'wisp', col, 0.6, 0.85)

    -- thin strands winding round the body (skipped far away)
    local strands = o.strands or CFG.strands or 2
    if far < 60.0 then
        for s = 1, strands do
            local spin = (s % 2 == 1) and 2.4 or -1.9
            for i = 1, n do
                local t = (i - 1) / seg
                local ang = timeSec * spin + phase * s + t * 7.0
                local off = W[i] * 0.36
                Q[i] = P[i] + side * (cos(ang) * off) + vector3(0.0, 0.0, sin(ang) * off)
                W2[i] = W[i] * 0.5
            end
            ribbon(Q, n, W2, A, 'wisp', col, 1.0, 0.4)
        end
    end
end

-------------------------------------------------------------------------------
-- Wisp: one long strand of smoke that curls as it rises
-------------------------------------------------------------------------------
---@param o table|nil { height=2.5, width=0.3 (at the foot), grow=0.9 (how much wider at the top),
---                     spread=0.45 (how far it drifts sideways), fade=1.0 (0 = as dark at the top
---                     as at the foot), alpha=0..1, phase, seg=8, tex='wisp'|'smoke', color,
---                     lean=vector3 (added at the top), halo=bool }
function Draw.Wisp(base, timeSec, o)
    o = o or {}
    frame()
    if away(base) > SIGHT then return end
    local seg    = o.seg or 8
    local height = o.height or 2.5
    local width  = o.width or 0.3
    local grow   = o.grow or 0.9
    local spread = o.spread or 0.45
    local fade   = o.fade or 1.0
    local phase  = o.phase or 0.0
    local col    = o.color or CFG.smoke
    local lean   = o.lean
    local n = seg + 1
    for i = 0, seg do
        local k = i / seg
        local drift = spread * k * sqrt(k)
        local x = base.x + sin(timeSec * 0.9 + phase + k * 3.1) * drift
        local y = base.y + cos(timeSec * 0.63 + phase * 1.7 + k * 2.3) * drift
        if lean then x, y = x + lean.x * k, y + lean.y * k end
        P[i + 1] = vector3(x, y, base.z + height * k + (lean and lean.z * k or 0.0))
        local swell = 1.0 + 0.2 * sin(k * 7.0 - timeSec * 2.6 + phase)
        W[i + 1] = width * (1.0 + grow * k) * swell
        A[i + 1] = 255.0 * (1.0 - fade * k)
    end
    local a = o.alpha or 0.8
    if o.halo then
        local halo = CFG.halo
        ribbon(P, n, W, A, 'wisp', halo, 1.9, a * (halo[4] or 110) / 255)
    end
    ribbon(P, n, W, A, o.tex or 'wisp', col, 1.0, a * (col[4] or 235) / 255)
end

---A handful of wisps rising from around `center` (ground smoke, the foot of the tentacles).
---@param o table|nil { count=5, radius=0.8, height=1.4, width=0.25, alpha=0.6, phase }
function Draw.Wisps(center, timeSec, o)
    o = o or {}
    local count = o.count or 5
    local radius = o.radius or 0.8
    for i = 1, count do
        local a = (i / count) * pi * 2.0 + (o.phase or 0.0)
        local d = radius * (0.55 + 0.45 * sin(i * 12.9898))
        Draw.Wisp(vector3(center.x + cos(a) * d, center.y + sin(a) * d, center.z), timeSec, {
            height = (o.height or 1.4) * (0.75 + 0.25 * sin(timeSec * 0.8 + i * 2.0)),
            width = o.width or 0.25, spread = (o.height or 1.4) * 0.22, phase = i * 1.9 + (o.phase or 0.0),
            alpha = o.alpha or 0.6, seg = o.seg or 6, grow = o.grow, tex = o.tex, halo = o.halo,
        })
    end
end

-------------------------------------------------------------------------------
-- Pool of pitch: the game's own splash decal, tinted black
-------------------------------------------------------------------------------
local POOL_DECALS = { 1010, 1110 }
local pools = {}   -- { h, gone }

---Lay a black pool on the ground under `pos`. It fades by itself after `seconds`.
---@return number|nil decal handle (pass to Draw.Unpool to take it away early)
function Draw.Pool(pos, size, seconds)
    if CFG.pools == false or not pos then return nil end
    local now = GetGameTimer()
    for i = #pools, 1, -1 do
        if pools[i].gone <= now then table.remove(pools, i) end
    end
    while #pools >= (CFG.maxPools or 12) do
        RemoveDecal(table.remove(pools, 1).h)
    end
    local found, gz = GetGroundZFor_3dCoord(pos.x, pos.y, pos.z + 1.0, false)
    local z = found and gz or pos.z
    seconds = Obt.Clamp(seconds or 30, 1, 180)
    size = Obt.Clamp(size or 2.0, 0.3, 12.0)
    local a = math.random() * pi * 2.0
    local c = CFG.pitch or { 20, 16, 26 }
    local h = AddDecal(POOL_DECALS[math.random(1, #POOL_DECALS)], pos.x, pos.y, z, 0.0, 0.0, -1.0, cos(a), sin(a), 0.0,
        size, size, c[1] / 255, c[2] / 255, c[3] / 255, 1.0, seconds + 0.0, false, false, false)
    if not h or h == 0 then return nil end
    pools[#pools + 1] = { h = h, gone = now + seconds * 1000 }
    return h
end

function Draw.Unpool(h)
    if not h then return end
    for i = #pools, 1, -1 do
        if pools[i].h == h then table.remove(pools, i) end
    end
    RemoveDecal(h)
end

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    for _, p in ipairs(pools) do RemoveDecal(p.h) end
    pools = {}
end)

-------------------------------------------------------------------------------
-- Markers: aiming aids, seen by the caster only
-------------------------------------------------------------------------------
local CYL     = 1       -- MarkerTypeVerticalCylinder
local RING    = 25      -- MarkerTypeHorizontalCircleSkinny
local CHEVRON = 2       -- MarkerTypeThickChevronUp

local function marker(t, p, sx, sy, sz, c, rotZ, faceCam, rotX)
    DrawMarker(t, p.x, p.y, p.z, 0.0, 0.0, 0.0, rotX or 0.0, 0.0, rotZ or 0.0, sx, sy, sz,
        c[1], c[2], c[3], c[4], false, faceCam or false, 2, false, nil, nil, false)
end

---Flat ring on the ground, `radius` metres.
function Draw.Ring(p, radius, c, rotZ)
    local d = radius * 2.0
    marker(RING, p, d, d, 1.0, c or CFG.accent, rotZ)
end

---Thin vertical cylinder of `radius` and `height`, base at p.
function Draw.Cylinder(p, radius, height, c)
    local d = radius * 2.0
    marker(CYL, p, d, d, height, c or CFG.target)
end

function Draw.Chevron(p, size, c)
    -- type 2 points up by default; rotate 180 degrees on X so it points down at the target
    marker(CHEVRON, p, size, size, size, c or CFG.target, 0.0, false, 180.0)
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

---Debug: smoke triangles drawn in the last full frame, the cap, whether the textures were
---made, and how many pools of pitch are down.
function Draw.Stats()
    -- nothing drawn for a while: the counter is stale, report zero
    local idle = GetFrameCount() - cam.frame > 2
    return { tris = idle and 0 or max(tris, lastTris), max = MAX_TRIS, textured = txd and true or false, pools = #pools }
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
