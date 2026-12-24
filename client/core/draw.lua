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
-- Frame state: camera position, the triangle budget and the detail level
-------------------------------------------------------------------------------
-- Every triangle of smoke is one request to the game, and the game keeps what scripts ask it
-- to draw in a store of fixed size that ALL resources on the server share. How big that store
-- is, is not documented anywhere, so this file is frugal on purpose:
--   * a hard cap (Config.Draw.maxTriangles): past it, nothing more is drawn this frame;
--   * a detail level 0..3, chosen each frame from what the frame before asked for, so that a
--     busy scene gives up its fine strands first instead of losing whole tentacles at the cap.
--       3  edge + body + dense spine + winding strands      (5 strips per tentacle)
--       2  edge + body + one strand                         (3 strips)
--       1  edge + body                                      (2 strips)
--       0  edge + body with half the points; a coil round a body keeps only its body strip
local cam = { frame = -1, x = 0.0, y = 0.0, z = 0.0 }
local tris = 0        -- triangles drawn so far this frame
local lastTris = 0    -- total of the frame before (for /obt_debug)
local peakTris = 0    -- most in any one frame since the last Draw.Stats(true)
local MAX_TRIS = CFG.maxTriangles or 900
local TOP      = CFG.detail or 3          -- the most detail ever used
local SIGHT    = CFG.sight or 160.0
local ON       = CFG.ribbons ~= false     -- false = no smoke is drawn at all (crash test)
local TEXTURED = CFG.textured ~= false    -- false = plain strips, no textures of our own
local detail   = 1                        -- detail level of the frame being drawn
-- what this frame asks for, in strip segments at full detail (the next frame's level is chosen from it)
local dLimb, dCoil, dWisp, dPuff = 0, 0, 0, 0

---Triangles the frame before would have cost at `level`.
local function cost(level)
    local strands = CFG.strands or 2
    local limb = level >= 3 and 3 + strands or level == 2 and 2 + min(strands, 1) or level == 1 and 2 or 1
    local coil = level >= 3 and 3 or level >= 1 and 2 or 1
    local wisp = level >= 1 and 1 or 0.5
    return 2 * (dLimb * limb + dCoil * coil + dWisp * wisp + dPuff)
end

local function frame()
    local f = GetFrameCount()
    if cam.frame == f then return end
    local resumed = f - cam.frame > 1     -- nothing was drawn last frame: there is nothing to go by
    cam.frame = f
    local p = GetFinalRenderedCamCoord()
    cam.x, cam.y, cam.z = p.x, p.y, p.z
    if tris > peakTris then peakTris = tris end
    lastTris = tris
    tris = 0
    detail = min(3, TOP)
    if not resumed then                   -- (first frame of a cast: full detail, the cap still holds)
        detail = 0
        for level = min(3, TOP), 1, -1 do
            if cost(level) <= MAX_TRIS then detail = level break end
        end
    end
    dLimb, dCoil, dWisp, dPuff = 0, 0, 0, 0
end

---Metres from the camera to `p`.
local function away(p)
    local dx, dy, dz = p.x - cam.x, p.y - cam.y, p.z - cam.z
    return sqrt(dx * dx + dy * dy + dz * dz)
end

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
    for _, tex in ipairs({ 'smoke', 'wisp', 'puff' }) do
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
-- always kept, like the last point): half the triangles, for the lowest detail level.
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
local P, W, A = {}, {}, {}
local Q, W2, WH = {}, {}, {}
local FLAT = { from = 0, x = 0.0, y = 0.0, z = 1.0 }

local function bezier(a, b, ctrl, t)
    local u = 1.0 - t
    return a * (u * u) + ctrl * (2.0 * u * t) + b * (t * t)
end

-------------------------------------------------------------------------------
-- Tentacle: one piece of smoke from `base` to `tip`
-------------------------------------------------------------------------------
local function cross(a, b)
    return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
end

local MAX_SPAN  = 80.0   -- a "limb" longer than this is bad data (a bone that was not there), not a limb
local COIL_STEP = 8      -- strip segments per turn of a coil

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
    o = o or {}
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
    -- sideways axis for the sway
    local dir = tip - base
    local side = vector3(-dir.y, dir.x, 0.0)
    local sl = #side
    if sl < 0.001 then side = vector3(1.0, 0.0, 0.0) else side = side / sl end

    local girth = wrap and (wrap.girth or r1) or r1
    local nArm = seg + 1
    dLimb = dLimb + seg
    if wrap then dCoil = dCoil + wseg end
    for i = 0, seg do
        local t = i / seg
        local p = bezier(base, tip, ctrl, t)
        local w = sin(timeSec * 3.2 + phase + t * 5.0) * sway * sin(t * pi)
        -- a free tip bobs; a tip that goes on into a coil must arrive exactly where the coil starts
        local bob = cos(timeSec * 2.1 + phase + t * 4.0) * sway * 0.4 * (wrap and sin(t * pi) or t)
        P[i + 1] = p + side * w + vector3(0.0, 0.0, bob)
        -- swells travel from root to tip, so the smoke seems to flow along the limb
        local swell = 1.0 + 0.16 * sin(t * 9.0 - timeSec * 3.6 + phase)
        W[i + 1] = (r0 + (girth - r0) * t) * thick * swell
        A[i + 1] = wrap and 255.0 or 255.0 * (1.0 - 0.45 * t * t)   -- a free tip thins out
    end

    local n = nArm
    if wrap then
        local turns, radius = wrap.turns or 2.0, wrap.radius or 0.32
        local foot = wrap.foot
        for j = 1, wseg do
            local k = j / wseg
            local th = th0 + k * turns * 2.0 * pi
            -- the coil tightens and eases, like something squeezing
            local r = radius * (1.0 + 0.07 * sin(timeSec * 4.0 + k * 6.0 + phase))
            P[nArm + j] = foot + axis * k + (ax * cos(th) + ay * sin(th)) * r
            W[nArm + j] = girth * thick * (1.0 - 0.35 * k * k) * (1.0 + 0.10 * sin(k * 11.0 - timeSec * 3.0 + phase))
            A[nArm + j] = 255.0 * (1.0 - 0.3 * k * k * k)
        end
        n = nArm + wseg
    end

    -- the coil lies flat on the body, its width along the body
    local flat
    if wrap then
        local al = #axis
        flat = FLAT
        flat.from, flat.x, flat.y, flat.z = nArm, axis.x / al, axis.y / al, axis.z / al
    end

    -- Up to five strips over the same curve, as many as this frame's detail level allows:
    -- a wide violet edge, the frayed body, a dense spine and thin winding strands.
    local level = detail
    if level > 1 and far >= (CFG.detailRange or 35.0) then level = 1 end   -- far away: edge and body only
    local stride = level == 0 and 2 or 1
    local halo = CFG.halo
    for i = 1, n do WH[i] = W[i] * (i > nArm and 1.4 or 2.1) end   -- a closer edge round the coil
    -- (at level 0 the edge stops where the coil begins)
    ribbon(P, level == 0 and nArm or n, WH, A, 'wisp', halo, 1.0, (halo[4] or 110) / 255, flat, stride, nArm)
    ribbon(P, n, W, A, 'smoke', col, 1.0, (col[4] or 235) / 255, flat, stride, nArm)
    if level < 2 then return end
    if level >= 3 then ribbon(P, n, W, A, 'wisp', col, 0.6, 0.85, flat) end

    -- thin strands winding round the limb itself (not round the coil: that is busy enough)
    local strands = o.strands or CFG.strands or 2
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
        ribbon(Q, nArm, W2, A, 'wisp', col, 1.0, 0.4)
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
    if not ON or not Obt.SaneV3(base) then return end
    frame()
    if away(base) > SIGHT then return end
    local seg    = min(o.seg or 8, 40)
    dWisp = dWisp + seg * (o.halo and 2 or 1)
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
    local stride = detail == 0 and 2 or 1     -- lowest detail: half the points and no edge
    if o.halo and detail > 0 then
        local halo = CFG.halo
        ribbon(P, n, W, A, 'wisp', halo, 1.9, a * (halo[4] or 110) / 255)
    end
    ribbon(P, n, W, A, o.tex or 'wisp', col, 1.0, a * (col[4] or 235) / 255, nil, stride, n)
end

---A handful of wisps rising from around `center` (ground smoke, the foot of the tentacles).
---@param o table|nil { count=5, radius=0.8, height=1.4, width=0.25, alpha=0.6, phase }
function Draw.Wisps(center, timeSec, o)
    o = o or {}
    if not ON or not Obt.SaneV3(center) then return end
    local count = min(o.count or 5, 40)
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
-- Puff: a round cloud that always faces the camera
-------------------------------------------------------------------------------
---One soft-edged disc of darkness, `width` x `height` metres, centred on `center`.
---At alpha 1.0 nothing shows through its middle. Two triangles, whatever its size.
---@param alpha number 0..1
function Draw.Puff(center, width, height, alpha, col)
    if not ON or not Obt.SaneV3(center) or alpha <= 0.004 then return end
    frame()
    if away(center) > SIGHT + width then return end
    dPuff = dPuff + 1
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

---Debug: smoke triangles drawn in the last full frame, the cap, the detail level, the most
---triangles in any one frame so far, whether the textures are in use, and the pools of pitch.
---@param reset boolean|nil true = start counting the peak afresh
function Draw.Stats(reset)
    -- nothing drawn for a while: the counter is stale, report zero
    local idle = GetFrameCount() - cam.frame > 2
    local peak = max(peakTris, tris)
    if reset then peakTris = 0 end
    return { tris = idle and 0 or max(tris, lastTris), max = MAX_TRIS, detail = detail, peak = peak, on = ON,
             textured = (textures() and true) or false, pools = #pools }
end

---Change the smoke settings while the game runs (the /obt_smoke command; nothing is saved).
---@param o table { ribbons = bool, textured = bool, maxTriangles = number, detail = 0..3 }
function Draw.Tune(o)
    if o.ribbons ~= nil then ON = o.ribbons == true end
    if o.textured ~= nil then TEXTURED = o.textured == true end
    if o.maxTriangles then MAX_TRIS = floor(Obt.Num(o.maxTriangles, 0, 6000, MAX_TRIS)) end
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
