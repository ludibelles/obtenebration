-- client/core/draw.lua
-- The smoke, and a few other per-frame visuals. Call these every frame from a tick.
--
--   Smoke    Tentacles, wisps and clouds are drawn by this script: strips of soft-edged quads
--            along a curve, turned to face the camera and painted with textures/*.png
--            (DrawTexturedPoly). No sphere markers, no beads: a tentacle is one unbroken strand.
--   Marks    A pool of pitch on the ground (a game decal, tinted black).
--   Markers  Flat rings / chevrons as aiming aids for the caster; the optional dome of the Shroud.
--
-- Nothing here touches a ped, player or vehicle: it only draws.
--
-- WHAT IT COSTS, AND HOW THAT IS KEPT DOWN
-- Every triangle is one request to the game, every frame, so this file is frugal on purpose:
--   * smoke that is not on screen is not drawn at all (Config.Draw.cull);
--   * each layer uses as few triangles as its look needs. The frayed body keeps every point of
--     the curve. The soft violet edge and the thin winding strands have no sharp features, so
--     they use every second point. The dense spine is part of the body's picture (limb.png);
--   * tentacles far from the camera leave out their strands, very far ones half their points;
--   * a hard cap (Config.Draw.maxTriangles) holds for all powers together, and a detail level
--     chosen each frame gives up the fine layers first when a scene asks for more:
--       3  edge + body + winding strands
--       2  edge + body + one strand
--       1  edge + body (no edge round a coil)
--       0  edge + body, with half the points along the limb (wisps: no edge)

Draw = {}

local CFG = Config.Draw
local sin, cos, sqrt, floor, min, max, pi = math.sin, math.cos, math.sqrt, math.floor, math.min, math.max, math.pi

-------------------------------------------------------------------------------
-- Frame state: the camera, the triangle budget and the detail level
-------------------------------------------------------------------------------
-- The game keeps what scripts ask it to draw in a store of fixed size that ALL resources share.
-- How big it is, is not documented, so there is a hard cap here: past it, nothing more is drawn
-- this frame. The detail level is chosen from what the frame before would have cost at each
-- level, so a busy scene thins out evenly instead of losing whole tentacles at the cap.
local cam = { frame = -1, x = 0.0, y = 0.0, z = 0.0, fx = 0.0, fy = 1.0, fz = 0.0, cos2 = -1.0 }
local tris = 0        -- triangles drawn so far this frame
local lastTris = 0    -- total of the frame before (for /obt_debug)
local peakTris = 0    -- most in any one frame since the last Draw.Stats(true)
local hidden, lastHidden = 0, 0   -- pieces of smoke left out because they were off screen
local CEILING  = floor(Obt.Num(CFG.maxTriangles, 0, 6000, 900))   -- the server's cap; /obt_smoke cannot go above it
local MAX_TRIS = CEILING
local TOP      = CFG.detail or 3          -- the most detail ever used
local SIGHT    = CFG.sight or 160.0
local NEAR     = CFG.detailRange or 35.0
-- false = no smoke at all (the two older spellings of that switch are still understood)
local ON       = CFG.enabled ~= false and CFG.ribbons ~= false and CFG.mode ~= 'off'
local CULL     = CFG.cull ~= false        -- leave out smoke that is off screen
local TEXTURED = CFG.textured ~= false    -- false = plain strips, no textures of our own
local detail   = 3                        -- detail level of the frame being drawn
-- what this frame's smoke would cost, in triangles, at each detail level
local need0, need1, need2, need3 = 0, 0, 0, 0

local function frame()
    local f = GetFrameCount()
    if cam.frame == f then return end
    local resumed = f - cam.frame > 1     -- nothing was drawn last frame: there is nothing to go by
    cam.frame = f
    local p = GetFinalRenderedCamCoord()
    cam.x, cam.y, cam.z = p.x, p.y, p.z
    if CULL then
        -- which way the camera looks, and how wide: half the picture's height in degrees, widened
        -- to cover the corners of even a very wide screen, plus a margin
        local rot = GetFinalRenderedCamRot(2)
        local rz, rx = rot.z * 0.017453292, rot.x * 0.017453292
        local c = cos(rx)
        if c < 0.0 then c = -c end
        cam.fx, cam.fy, cam.fz = -sin(rz) * c, cos(rz) * c, sin(rx)
        local fov = GetFinalRenderedCamFov()
        if fov and fov > 1.0 and fov < 120.0 then
            local half = math.atan(math.tan(fov * 0.008726646) * 3.7) + 0.14
            cam.cos2 = half < 1.5 and cos(half) ^ 2 or -1.0
        else
            cam.cos2 = -1.0               -- unknown: draw everything
        end
    end
    if tris > peakTris then peakTris = tris end
    lastTris, tris = tris, 0
    lastHidden, hidden = hidden, 0
    local d = 0
    if resumed or need3 <= MAX_TRIS then d = 3      -- (first frame of a cast: full detail, the cap still holds)
    elseif need2 <= MAX_TRIS then d = 2
    elseif need1 <= MAX_TRIS then d = 1 end
    detail = d < TOP and d or TOP
    need0, need1, need2, need3 = 0, 0, 0, 0
end

---Metres from the camera to `p`.
local function away(p)
    local dx, dy, dz = p.x - cam.x, p.y - cam.y, p.z - cam.z
    return sqrt(dx * dx + dy * dy + dz * dz)
end

---Can the point be on screen? Anything within `near` metres of the camera counts as seen
---(a wide strip next to the camera reaches into the picture although its middle does not).
local function seen(x, y, z, near)
    if cam.cos2 < 0.0 then return true end
    local dx, dy, dz = x - cam.x, y - cam.y, z - cam.z
    local d2 = dx * dx + dy * dy + dz * dz
    if d2 < near * near then return true end
    local along = dx * cam.fx + dy * cam.fy + dz * cam.fz
    return along > 0.0 and along * along > d2 * cam.cos2
end

---Triangles of a strip of `seg` segments drawn with every second point.
local function half(seg) return seg + seg % 2 end

-------------------------------------------------------------------------------
-- Textures (made once, shortly after the resource starts, from the PNGs in textures/)
-------------------------------------------------------------------------------
-- They are NOT made at the moment of the first cast: that would put the making of a texture,
-- its first use and a burst of new draw requests into the same instant. Until they are ready
-- (and when they cannot be made at all) smoke is drawn as plain, thinner strips.
local txd = false     -- false = none (yet), string = dictionary name
local txdAt = 0       -- game time from which `txd` may be used
local prepared = false

local function textures()
    if not TEXTURED or not txd then return false end
    if txdAt ~= 0 then
        if GetGameTimer() < txdAt then return false end
        txdAt = 0
    end
    return txd
end

---Make the smoke textures. Called once by the thread below; safe to call again.
function Draw.Prepare()
    if prepared or CFG.textured == false then return end
    prepared = true
    -- a fresh name every time: a dictionary from before a restart may still be alive
    local name = ('obt_smoke_%d'):format(GetGameTimer())
    local handle = CreateRuntimeTxd(name)
    if not handle or handle == 0 then
        Obt.Log('warn', 'smoke textures could not be created – drawing plain strips instead')
        return
    end
    for _, tex in ipairs({ 'smoke', 'limb', 'wisp', 'puff' }) do
        local h = CreateRuntimeTextureFromImage(handle, tex, ('textures/%s.png'):format(tex))
        if not h or h == 0 then
            -- never draw with a dictionary that lacks one of its pictures
            Obt.Log('warn', 'textures/%s.png could not be loaded – drawing plain strips instead', tex)
            return
        end
    end
    txd = name
    txdAt = GetGameTimer() + 500      -- a few frames between making a texture and drawing with it
    Obt.Log('debug', 'smoke textures ready (%s)', name)
end

CreateThread(function()
    Wait(CFG.textureDelay or 2000)
    Draw.Prepare()
end)

-------------------------------------------------------------------------------
-- The ribbon: one strip of quads through `n` points
-------------------------------------------------------------------------------
-- pts[i]  vector3      wid[i]  width in metres      alp[i]  alpha 0..255
-- Each point gets a side vector at right angles to both the curve and the line of sight, so
-- the strip always faces the camera. Neighbouring quads share their edge: no gaps, no joints.
--
-- `flat` = { from = index, x, y, z } (optional): from that point on the strip is not turned
-- toward the camera but laid flat, its width along the given direction. A coil round a body is
-- drawn this way – a band lying on the body like a bandage – because a camera-facing strip
-- would turn edge-on, and tear, wherever the coil runs toward or away from the viewer.
--
-- `stride` = 2 (optional): only every second point is used, up to point `strideTo` (which is
-- always kept, like the last point): half the triangles. For layers without sharp features
-- (the soft edge, the thin strands) and for everything at the lowest detail level.
-- All points must be filled in all the same: a point's direction is read from its neighbours.
local function ribbon(pts, n, wid, alp, tex, col, wMul, aMul, flat, stride, strideTo)
    local t = textures()
    if not t then wMul, aMul = wMul * 0.55, aMul * 0.5 end   -- plain strips have hard edges: thinner, fainter
    local r, g, b = col[1], col[2], col[3]
    local cx, cy, cz = cam.x, cam.y, cam.z
    local plx, ply, plz, prx, pry, prz = 0.0, 0.0, 0.0, 0.0, 0.0, 0.0
    local kx, ky, kz = 0.0, 0.0, 1.0          -- unit side vector (kept when a point has none of its own)
    local fFrom = flat and flat.from or n + 1
    local fx, fy, fz, fSigned = 0.0, 0.0, 0.0, false
    local inv = 1.0 / (n - 1)
    stride = stride or 1
    strideTo = strideTo or n
    local prev = 1                            -- the point drawn before this one
    for i = 1, n do
      if stride == 1 or i >= strideTo or (i - 1) % stride == 0 then
        local p = pts[i]
        local a, c = pts[i > 1 and i - 1 or 1], pts[i < n and i + 1 or n]
        local ux, uy, uz = c.x - a.x, c.y - a.y, c.z - a.z
        local vx, vy, vz = cx - p.x, cy - p.y, cz - p.z
        local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
        local len2 = nx * nx + ny * ny + nz * nz
        local uv = (ux * ux + uy * uy + uz * uz) * (vx * vx + vy * vy + vz * vz)
        if len2 > 1e-10 and uv > 1e-10 then
            local len = sqrt(len2)
            local jx, jy, jz = nx / len, ny / len, nz / len
            local rel = len2 / uv                -- 1 = seen from the side, 0 = running straight at the camera
            if i == 1 then
                kx, ky, kz = jx, jy, jz
            else
                -- Seen nearly end-on, the side direction swings wildly from point to point and
                -- the strip would fan out into spikes. Which way "side" points does not matter
                -- (the strip runs from -side to +side), so first take the half that agrees with
                -- the point before; then lean on that point, the more so the more end-on the
                -- curve runs, and never turn more than a little at once.
                local d = kx * jx + ky * jy + kz * jz
                if d < 0.0 then jx, jy, jz, d = -jx, -jy, -jz, -d end
                local w = rel < 0.25 and rel * 4.0 or 1.0
                if d < 0.866 and w > 0.5 then w = 0.5 end
                if w >= 1.0 then
                    kx, ky, kz = jx, jy, jz
                else
                    local bx, by, bz = kx + (jx - kx) * w, ky + (jy - ky) * w, kz + (jz - kz) * w
                    local bl = sqrt(bx * bx + by * by + bz * bz)
                    if bl > 1e-4 then kx, ky, kz = bx / bl, by / bl, bz / bl end
                end
            end
        end
        local sx, sy, sz = kx, ky, kz
        if i >= fFrom then
            if not fSigned then
                -- point the band's width the way the limb arrives, so the two join without a fold
                fSigned = true
                fx, fy, fz = flat.x, flat.y, flat.z
                if kx * fx + ky * fy + kz * fz < 0.0 then fx, fy, fz = -fx, -fy, -fz end
            end
            -- ease from camera-facing to flat over three points
            local m = (i - fFrom + 1) / 3.0
            if m >= 1.0 then
                sx, sy, sz = fx, fy, fz
            else
                sx, sy, sz = kx + (fx - kx) * m, ky + (fy - ky) * m, kz + (fz - kz) * m
                local l = sqrt(sx * sx + sy * sy + sz * sz)
                if l > 1e-4 then sx, sy, sz = sx / l, sy / l, sz / l else sx, sy, sz = fx, fy, fz end
            end
        end
        local h = wid[i] * wMul * 0.5
        local lx, ly, lz = p.x - sx * h, p.y - sy * h, p.z - sz * h
        local rx, ry, rz = p.x + sx * h, p.y + sy * h, p.z + sz * h
        if i > 1 then
            local al = min(255, floor((alp[prev] + alp[i]) * 0.5 * aMul))
            if al > 2 then
                if tris + 2 > MAX_TRIS then return end
                tris = tris + 2
                local ax, ay, az, bx, by, bz = lx, ly, lz, rx, ry, rz              -- this point: left, right
                local dx, dy, dz, ex, ey, ez = plx, ply, plz, prx, pry, prz        -- previous point: left, right
                -- Only the front of a triangle is drawn. A camera-facing quad has its front toward
                -- the camera by construction; a flat band, or a strip seen end-on, may not: check,
                -- and wind the quad the other way round if it shows its back.
                local e1x, e1y, e1z = dx - ax, dy - ay, dz - az
                local e2x, e2y, e2z = ex - ax, ey - ay, ez - az
                local facing = (e1y * e2z - e1z * e2y) * (cx - ax) + (e1z * e2x - e1x * e2z) * (cy - ay)
                    + (e1x * e2y - e1y * e2x) * (cz - az)
                if facing < 0.0 then
                    ax, ay, az, bx, by, bz = bx, by, bz, ax, ay, az
                    dx, dy, dz, ex, ey, ez = ex, ey, ez, dx, dy, dz
                end
                if t then
                    -- u runs across the strip, v along it
                    local v0, v1 = (prev - 1) * inv, (i - 1) * inv
                    DrawTexturedPoly(ax, ay, az, dx, dy, dz, ex, ey, ez, r, g, b, al,
                        t, tex, 0.0, v1, 1.0, 0.0, v0, 1.0, 1.0, v0, 1.0)
                    DrawTexturedPoly(bx, by, bz, ax, ay, az, ex, ey, ez, r, g, b, al,
                        t, tex, 1.0, v1, 1.0, 0.0, v1, 1.0, 1.0, v0, 1.0)
                else
                    DrawPoly(ax, ay, az, dx, dy, dz, ex, ey, ez, r, g, b, al)
                    DrawPoly(bx, by, bz, ax, ay, az, ex, ey, ez, r, g, b, al)
                end
            end
        end
        plx, ply, plz, prx, pry, prz = lx, ly, lz, rx, ry, rz
        prev = i
      end
    end
end

-- scratch buffers, reused every call
local P, W, A, AB = {}, {}, {}, {}
local Q, W2, WH = {}, {}, {}
local FLAT = { from = 0, x = 0.0, y = 0.0, z = 1.0 }
local NONE = {}

local function bezier(a, b, ctrl, t)
    local u = 1.0 - t
    return a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t)
end

local function cross(a, b)
    return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

local MAX_SPAN  = 80.0   -- a "limb" longer than this is bad data (a bone that was not there), not a limb
local COIL_STEP = 8      -- strip segments per turn of a coil

-------------------------------------------------------------------------------
-- Tentacle: one piece of smoke from `base` to `tip`
-------------------------------------------------------------------------------
---The curve, its sway and its reach are those of a living limb; what is drawn is a single
---strand of thick smoke with a soft violet edge and thinner strands winding round it.
---
---With `wrap`, the same strand does not stop at the victim: it winds round their body, from
---`wrap.foot` to `wrap.top` (two points on the body, e.g. knees and neck). It is still one
---piece, so the smoke flows from the root, along the limb and round the body without a seam.
---@param o table|nil { seg=14, r0=0.22, r1=0.05 (radius at root / tip, metres), sway=0.35,
---                     phase=0, lift=1.0, color={r,g,b,a}, strands=Config.Draw.strands,
---                     wrap = { foot=vector3, top=vector3, radius=0.32, turns=2.0, girth=r1 } }
function Draw.Tentacle(base, tip, timeSec, o)
    o = o or NONE
    -- never hand the renderer a broken position (NaN, or a bone read from a ped that is gone)
    if not ON or not (Obt.SaneV3(base) and Obt.SaneV3(tip)) then return end
    frame()
    local far = away(base)
    if far > SIGHT then return end

    local seg   = min(o.seg or 14, 40)
    local r0    = o.r0 or 0.22
    local r1    = o.r1 or 0.05
    local sway  = o.sway or 0.35
    local phase = o.phase or 0.0
    local col   = o.color or CFG.smoke
    local thick = CFG.thickness or 3.6

    -- a coil round a body, if asked for and the body is really there
    local wrap = o.wrap
    local axis, ax, ay, th0, wseg
    if wrap then
        axis = (Obt.SaneV3(wrap.foot) and Obt.SaneV3(wrap.top)) and (wrap.top - wrap.foot) or nil
        local al = axis and #axis or 0.0
        if al < 0.25 or al > 3.5 then
            wrap = nil
        else
            -- two directions at right angles to the body, whichever way it is lying
            ax = cross(axis, vector3(0.0, 0.0, 1.0))
            local l = #ax
            if l < 0.05 * al then
                ax = cross(axis, vector3(1.0, 0.0, 0.0))
                l = #ax
            end
            ax = ax / l
            ay = cross(axis, ax) / al
            -- the coil starts on the side the limb comes from
            local d = base - wrap.foot
            th0 = math.atan(d.x * ay.x + d.y * ay.y + d.z * ay.z, d.x * ax.x + d.y * ax.y + d.z * ax.z)
            wseg = min(floor((wrap.turns or 2.0) * COIL_STEP + 0.5), 40)
            tip = wrap.foot + (ax * cos(th0) + ay * sin(th0)) * (wrap.radius or 0.32)
        end
    end

    local span = #(tip - base)
    if span > MAX_SPAN then return end
    local mid  = (base + tip) * 0.5
    local ctrl = mid + vector3(0.0, 0.0, (o.lift or 1.0) * max(0.4, span * 0.35))

    -- off screen (root, tip and the top of the arc all out of the picture): draw nothing
    if CULL then
        local reach = 4.0 + r0 * thick * 2.0
        if not (seen(base.x, base.y, base.z, reach) or seen(tip.x, tip.y, tip.z, reach)
                or seen(ctrl.x, ctrl.y, ctrl.z, reach)) then
            hidden = hidden + 1
            return
        end
    end

    -- what this tentacle may cost: far away it leaves out its strands, very far half its points
    local own = far >= NEAR * 2.0 and 0 or (far >= NEAR and 1 or 3)
    local strands = o.strands or CFG.strands or 2
    do
        local hs, ws = half(seg), wrap and wseg * 2 or 0
        local c0 = hs + hs + ws
        local c1 = own >= 1 and hs + seg * 2 + ws or c0
        local c2 = own >= 2 and c1 + ws + (strands > 0 and hs or 0) or c1
        local c3 = own >= 3 and c1 + ws + strands * hs or c2
        need0, need1, need2, need3 = need0 + c0, need1 + c1, need2 + c2, need3 + c3
    end
    local level = detail < own and detail or own

    -- sideways axis for the sway
    local dir = tip - base
    local side = vector3(-dir.y, dir.x, 0.0)
    local sl = #side
    if sl < 0.001 then side = vector3(1.0, 0.0, 0.0) else side = side / sl end

    local girth = wrap and (wrap.girth or r1) or r1
    local nArm = seg + 1
    for i = 0, seg do
        local t = i / seg
        local p = bezier(base, tip, ctrl, t)
        local w = sin(timeSec * 3.2 + phase + t * 5.0) * sway * sin(t * pi)
        -- a free tip bobs; a tip that goes on into a coil must arrive exactly where the coil starts
        local bob = cos(timeSec * 2.1 + phase + t * 4.0) * sway * 0.4 * (wrap and sin(t * pi) or t)
        P[i + 1] = p + side * w + vector3(0.0, 0.0, bob)
        -- swells travel from root to tip, so the smoke seems to flow along the limb
        local swell = 1.0 + 0.16 * sin(t * 9.0 - timeSec * 3.6 + phase)
        local width = (r0 + (girth - r0) * t) * thick * swell
        W[i + 1] = width
        WH[i + 1] = width * 2.1
        -- a free tip thins out (the body less than its edge: its spine is part of its picture)
        A[i + 1]  = wrap and 255.0 or 255.0 * (1.0 - 0.45 * t * t)
        AB[i + 1] = wrap and 255.0 or 255.0 * (1.0 - 0.35 * t * t)
    end

    local n = nArm
    local flat
    if wrap then
        local turns, radius = wrap.turns or 2.0, wrap.radius or 0.32
        local foot = wrap.foot
        for j = 1, wseg do
            local k = j / wseg
            local th = th0 + k * turns * 2.0 * pi
            -- the coil tightens and eases, like something squeezing
            local r = radius * (1.0 + 0.07 * sin(timeSec * 4.0 + k * 6.0 + phase))
            P[nArm + j] = foot + axis * k + (ax * cos(th) + ay * sin(th)) * r
            local width = girth * thick * (1.0 - 0.35 * k * k) * (1.0 + 0.10 * sin(k * 11.0 - timeSec * 3.0 + phase))
            W[nArm + j] = width
            WH[nArm + j] = width * 1.4       -- a closer edge round the coil
            A[nArm + j]  = 255.0 * (1.0 - 0.30 * k * k * k)
            AB[nArm + j] = 255.0 * (1.0 - 0.22 * k * k * k)
        end
        n = nArm + wseg
        -- the coil lies flat on the body, its width along the body
        local al = #axis
        flat = FLAT
        flat.from, flat.x, flat.y, flat.z = nArm, axis.x / al, axis.y / al, axis.z / al
    end

    -- The soft violet edge: every second point along the limb, every point round a coil.
    -- (Below level 2 it stops where the coil begins.)
    local halo = CFG.halo
    ribbon(P, level >= 2 and n or nArm, WH, A, 'wisp', halo, 1.0, (halo[4] or 110) / 255, flat, 2, nArm)
    -- The frayed body with its dense spine: every point (half of them at level 0).
    -- limb.png holds the opacity of the shipped colour (235); another alpha scales it.
    ribbon(P, n, W, AB, 'limb', col, 1.0, (col[4] or 235) / 235, flat, level == 0 and 2 or 1, nArm)
    if level < 2 then return end

    -- thin strands winding round the limb itself (not round the coil: that is busy enough)
    if level == 2 and strands > 1 then strands = 1 end
    for s = 1, strands do
        local spin = (s % 2 == 1) and 2.4 or -1.9
        for i = 1, nArm do
            local t = (i - 1) / seg
            local ang = timeSec * spin + phase * s + t * 7.0
            local off = W[i] * 0.36
            Q[i] = P[i] + side * (cos(ang) * off) + vector3(0.0, 0.0, sin(ang) * off)
            W2[i] = W[i] * 0.5
        end
        ribbon(Q, nArm, W2, A, 'wisp', col, 1.0, 0.4, nil, 2, nArm)
    end
end

-------------------------------------------------------------------------------
-- Wisp: one long strand of smoke that curls as it rises
-------------------------------------------------------------------------------
---@param o table|nil { height=2.5, width=0.3 (at the foot), grow=0.9 (how much wider at the top),
---                     spread=0.45 (how far it drifts sideways), fade=1.0 (0 = as dark at the top
---                     as at the foot), alpha=0..1, phase, seg=8, tex='wisp'|'smoke', color,
---                     lean=vector3 (added at the top), halo=bool }
local function wisp(base, timeSec, o)
    local far = away(base)
    if far > SIGHT then return end
    local seg    = min(o.seg or 8, 40)
    local height = o.height or 2.5
    local width  = o.width or 0.3
    local grow   = o.grow or 0.9
    local lean   = o.lean
    if CULL then
        local reach = 3.0 + width * (1.0 + grow) * 2.0
        local tx, ty, tz = base.x, base.y, base.z + height
        if lean then tx, ty, tz = tx + lean.x, ty + lean.y, tz + lean.z end
        if not (seen(base.x, base.y, base.z, reach) or seen(tx, ty, tz, reach)
                or seen((base.x + tx) * 0.5, (base.y + ty) * 0.5, (base.z + tz) * 0.5, reach)) then
            hidden = hidden + 1
            return
        end
    end
    do
        local c0 = half(seg)
        local c1 = far >= NEAR * 2.0 and c0 or seg * 2 + (o.halo and c0 or 0)
        need0, need1, need2, need3 = need0 + c0, need1 + c1, need2 + c1, need3 + c1
    end
    local level = far >= NEAR * 2.0 and 0 or detail
    local spread = o.spread or 0.45
    local fade   = o.fade or 1.0
    local phase  = o.phase or 0.0
    local col    = o.color or CFG.smoke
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
    if o.halo and level > 0 then
        -- the soft edge: every second point (lowest detail: no edge at all)
        local halo = CFG.halo
        ribbon(P, n, W, A, 'wisp', halo, 1.9, a * (halo[4] or 110) / 255, nil, 2, n)
    end
    ribbon(P, n, W, A, o.tex or 'wisp', col, 1.0, a * (col[4] or 235) / 255, nil, level == 0 and 2 or 1, n)
end

function Draw.Wisp(base, timeSec, o)
    if not ON or not Obt.SaneV3(base) then return end
    frame()
    wisp(base, timeSec, o or NONE)
end

-- one table for every wisp of a ring, refilled each time (nothing is kept between calls)
local WO = {}

---A handful of wisps rising from around `center` (ground smoke, the foot of the tentacles).
---@param o table|nil { count=5, radius=0.8, height=1.4, width=0.25, alpha=0.6, phase, seg=6 }
function Draw.Wisps(center, timeSec, o)
    o = o or NONE
    if not ON or not Obt.SaneV3(center) then return end
    local count = min(o.count or 5, 40)
    local radius = o.radius or 0.8
    local height, ph = o.height or 1.4, o.phase or 0.0
    WO.width, WO.spread, WO.alpha, WO.seg = o.width or 0.25, height * 0.22, o.alpha or 0.6, o.seg or 6
    WO.grow, WO.tex, WO.halo = o.grow, o.tex, o.halo
    frame()
    for i = 1, count do
        local a = (i / count) * pi * 2.0 + ph
        local d = radius * (0.55 + 0.45 * sin(i * 12.9898))
        WO.height = height * (0.75 + 0.25 * sin(timeSec * 0.8 + i * 2.0))
        WO.phase = i * 1.9 + ph
        wisp(vector3(center.x + cos(a) * d, center.y + sin(a) * d, center.z), timeSec, WO)
    end
end

-------------------------------------------------------------------------------
-- Puff: a round cloud that always faces the camera
-------------------------------------------------------------------------------
---One soft-edged disc of darkness, `width` x `height` metres, centred on `center`.
---At alpha 1.0 nothing shows through its middle. Two triangles, whatever its size.
---@param alpha number 0..1
function Draw.Puff(center, width, height, alpha, col)
    if not ON or not Obt.SaneV3(center) or alpha <= 0.004 then return end
    frame()
    if away(center) > SIGHT + width then return end
    if CULL and not seen(center.x, center.y, center.z, 2.0 + max(width, height)) then
        hidden = hidden + 1
        return
    end
    need0, need1, need2, need3 = need0 + 2, need1 + 2, need2 + 2, need3 + 2
    local t = textures()
    if not t then return end                -- no texture: the columns of smoke still stand
    if tris + 2 > MAX_TRIS then return end
    col = col or CFG.smoke
    local vx, vy, vz = cam.x - center.x, cam.y - center.y, cam.z - center.z
    -- right = up x view, upward = view x right (the same handedness the ribbons use)
    local rx, ry = -vy, vx
    local rl = sqrt(rx * rx + ry * ry)
    if rl < 1e-4 then rx, ry, rl = 1.0, 0.0, 1.0 end
    rx, ry = rx / rl, ry / rl
    local ux, uy, uz = -vz * ry, vz * rx, vx * ry - vy * rx
    local ul = sqrt(ux * ux + uy * uy + uz * uz)
    if ul < 1e-4 then ux, uy, uz, ul = 0.0, 0.0, 1.0, 1.0 end
    local hw, hh = width * 0.5, height * 0.5 / ul
    rx, ry = rx * hw, ry * hw
    ux, uy, uz = ux * hh, uy * hh, uz * hh
    local cx, cy, cz = center.x, center.y, center.z
    local al = min(255, floor(255 * alpha))
    local r, g, b = col[1], col[2], col[3]
    tris = tris + 2
    -- top-left, bottom-left, bottom-right / top-right, top-left, bottom-right
    DrawTexturedPoly(cx - rx + ux, cy - ry + uy, cz + uz, cx - rx - ux, cy - ry - uy, cz - uz, cx + rx - ux, cy + ry - uy, cz - uz,
        r, g, b, al, t, 'puff', 0.0, 1.0, 1.0, 0.0, 0.0, 1.0, 1.0, 0.0, 1.0)
    DrawTexturedPoly(cx + rx + ux, cy + ry + uy, cz + uz, cx - rx + ux, cy - ry + uy, cz + uz, cx + rx - ux, cy + ry - uy, cz - uz,
        r, g, b, al, t, 'puff', 1.0, 1.0, 1.0, 0.0, 1.0, 1.0, 1.0, 0.0, 1.0)
end

---A ball of darkness: the game's own sphere marker, `radius` metres, centred on `center`.
---One request per frame whatever its size (the Shroud of Night's cheap look, see its config).
---At alpha 1.0 nothing shows through it from outside; from inside it is not there at all.
---@param alpha number 0..1
function Draw.Dome(center, radius, alpha, col)
    if not ON or not Obt.SaneV3(center) or alpha <= 0.004 then return end
    col = col or CFG.smoke
    radius = Obt.Num(radius, 0.5, 60.0, 7.0)
    DrawMarker(28, center.x, center.y, center.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, radius, radius, radius,
        col[1], col[2], col[3], min(255, floor(255 * alpha)), false, false, 2, false, nil, nil, false)
end

---Metres from the camera to `p` this frame (powers use it to place layers toward the viewer).
function Draw.CamTo(p)
    frame()
    return vector3(cam.x - p.x, cam.y - p.y, cam.z - p.z)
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

---Debug: what the smoke costs. Triangles in the last full frame, the cap, the detail level,
---the most in any one frame so far, pieces left out because they were off screen, whether the
---textures are in use, and the pools of pitch.
---@param reset boolean|nil true = start counting the peak afresh
function Draw.Stats(reset)
    -- nothing drawn for a while: the counters are stale, report zero
    local idle = GetFrameCount() - cam.frame > 2
    local peak = max(peakTris, tris)
    if reset then peakTris = 0 end
    return { on = ON, tris = idle and 0 or max(tris, lastTris), max = MAX_TRIS, detail = detail, peak = peak,
             hidden = idle and 0 or max(hidden, lastHidden), cull = CULL,
             textured = (textures() and true) or false, pools = #pools }
end

---Change the smoke settings while the game runs (the /obt_smoke command; nothing is saved).
---The cap can be lowered, and raised again up to Config.Draw.maxTriangles – never beyond it:
---the cap is what keeps the game safe, and only the server's config may move it.
---@param o table { on = bool, textured = bool, cull = bool, maxTriangles = n, detail = 0..3 }
function Draw.Tune(o)
    if o.on ~= nil then ON = o.on == true end
    if o.textured ~= nil then TEXTURED = o.textured == true end
    if o.cull ~= nil then
        CULL = o.cull == true
        cam.cos2 = -1.0
    end
    if o.maxTriangles then
        MAX_TRIS = floor(Obt.Num(o.maxTriangles, 0, CEILING, MAX_TRIS))
    end
    if o.detail then TOP = floor(Obt.Num(o.detail, 0, 3, TOP)) end
    return Draw.Stats()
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
