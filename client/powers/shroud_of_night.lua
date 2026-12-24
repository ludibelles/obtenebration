-- client/powers/shroud_of_night.lua
-- •• Shroud of Night – a cloud of absolute darkness at the aimed point. It stays where it is cast.
--
--   Anyone inside   sees nothing at all: the screen is black until they get out, and a prompt
--                   tells them why. NPCs inside cannot aim, and mortals panic and run.
--   Anyone outside  sees a solid black cloud. Nothing inside it can be made out.
--   The caster      sees the same cloud as a faint ghost and looks straight through it, from
--                   outside and from inside. The caster is never blinded.
--
-- The cloud is drawn as a mass of columns of smoke with a solid heart (Config look = 'smoke'),
-- or, cheaper, as one ball of black with smoke round its foot (look = 'dome').
--
-- Visible in 10s: cast it on the test dummy (/obt_tp). You see a faint dark cloud with the dummy
-- still visible inside; a second player sees a black mass, and goes blind when they walk in.

local cos, sin, sqrt, pi = math.cos, math.sin, math.sqrt, math.pi

-- Columns of smoke: { distance from the centre (share of the radius), how many }
local RINGS  = { { 0.0, 1 }, { 0.42, 6 }, { 0.82, 11 } }
-- Discs of darkness stacked toward the viewer (share of the radius), so that people standing in
-- the near half of the cloud are hidden as well as those in the middle.
local LAYERS = { 0.0, 0.45, 0.8 }
-- The 'dome' look: columns of smoke round the foot of the ball.
local RIM = 6
-- One column's settings, refilled for each column (nothing is kept between calls).
local COL  = { grow = 0.3, fade = 0.75, seg = 8, tex = 'smoke' }
local FOOT = { grow = 0.3, seg = 6, tex = 'smoke' }

---Draw the cloud for this viewer.
---@param opacity number 1.0 = nothing shows through, 0.1 = a faint ghost
---@param ghost boolean the caster's see-through version (one thin layer instead of a solid mass)
---@param look string|nil 'dome' = the cheap ball; anything else = columns of smoke
local function drawCloud(center, radius, t, opacity, ghost, look)
    if opacity <= 0.004 then return end
    local gz = center.z - 0.5

    if look == 'dome' then
        -- one ball of black, exactly the size of the blind zone: solid for everyone else, a
        -- faint ghost for the caster. Smoke round its foot hides the hard edge.
        Draw.Dome(center, radius, opacity)
        if not ghost then
            FOOT.height, FOOT.width = radius * 0.5, radius * 0.45
            for i = 1, RIM do
                local ang = (i / RIM) * pi * 2.0
                FOOT.phase = i * 1.3
                Draw.Wisp(vector3(center.x + cos(ang) * radius * 0.92, center.y + sin(ang) * radius * 0.92, gz), t, FOOT)
            end
        end
        return
    end

    local mid = vector3(center.x, center.y, gz + radius * 0.5)

    -- the heart of the cloud
    if ghost then
        Draw.Puff(mid, radius * 3.0, radius * 2.2, opacity * 0.6)
    else
        local v = Draw.CamTo(mid)
        local d = #v
        local dir = d > 0.01 and v / d or vector3(0.0, 1.0, 0.0)
        for i = 1, #LAYERS do
            local f = LAYERS[i]
            local off = math.min(radius * f, math.max(0.0, d - 0.8))   -- never behind the camera
            local chord = sqrt(1.0 - f * f)
            Draw.Puff(mid + dir * off, radius * 3.0 * chord, radius * 2.2 * chord, opacity)
        end
    end

    -- its billowing outline: tall columns standing close together, highest in the middle
    COL.width, COL.spread, COL.alpha = radius * 0.68, radius * 0.1, ghost and opacity * 0.5 or opacity
    local j = 0
    for r = 1, #RINGS do
        local f, count = RINGS[r][1], RINGS[r][2]
        local tall = radius * (0.5 + 0.8 * sqrt(1.0 - f * f))
        COL.halo = (not ghost) and f > 0.8
        for i = 1, count do
            j = j + 1
            local ang = (i / count) * pi * 2.0 + f * 2.0 + sin(t * 0.2 + j) * 0.08
            local d = radius * f
            COL.height, COL.phase = tall * (1.0 + 0.14 * sin(j * 2.4)), j * 1.3
            Draw.Wisp(vector3(center.x + cos(ang) * d, center.y + sin(ang) * d, gz), t, COL)
        end
    end
end

-- The edge on the ground, for the caster only.
local RING_COL = { Config.Draw.accent[1], Config.Draw.accent[2], Config.Draw.accent[3], 60 }
local function drawRing(center, radius, t)
    Draw.Ring(center - vector3(0.0, 0.0, 0.47), radius, RING_COL, t * 10.0)
end

-- Smoke particles at the heart and the edge of the cloud (not for the caster: they would hide it).
local function spawnFx(owner, center, radius)
    Fx.AtCoord(owner, 'cloud', center, 1.6)
    for i = 0, 3 do
        local a = i * pi / 2
        local p = Act.GroundAt(center + vector3(cos(a) * radius * 0.8, sin(a) * radius * 0.8, 0.0))
        Fx.AtCoord(owner, 'mist', p, 1.2)
    end
end

local PROMPT = {
    title = 'Shroud of Night',
    text = 'You stand in absolute darkness and cannot see. Walk out of the cloud to see again.',
    tone = 'warn',
}

-- Complete darkness for this player while they stand inside. Returns true while inside.
local function insideEffect(owner, store, center, radius, cfg)
    local inside = #(GetEntityCoords(PlayerPedId()) - center) <= radius
    if inside ~= store.inside then
        store.inside = inside
        if inside then
            Screen.Tc(owner, cfg.timecycle, 1.0, 0.4, 30)
            Screen.Dark(owner, cfg.darkness)
            Sfx.Cue('drone_on')
            store.promptAt = 0
        else
            Screen.TcOff(owner)
            Screen.DarkOff(owner)
            Sfx.Cue('drone_off')
            if store.prompted then UI.Prompt(nil) end
            store.prompted = false
        end
    end
    -- the prompt is re-sent now and then: something else (targeting) may have replaced it
    if inside and cfg.prompt and not Targeting.active and GetGameTimer() >= (store.promptAt or 0) then
        store.promptAt = GetGameTimer() + 2000
        store.prompted = true
        UI.Prompt(PROMPT)
    end
    return inside
end

local function leaveEffect(owner, store)
    store.inside = false
    Screen.TcOff(owner)
    Screen.DarkOff(owner)
    if store.prompted then UI.Prompt(nil) end
    store.prompted = false
end

RegisterPower({
    id = 'ShroudOfNight', label = 'Shroud of Night', dots = 2, icon = 'shroud',
    description = 'Conjure a cloud of absolute darkness where you aim. Everyone inside is blind and no one can see in – except you.',
    targeting = 'ground', previewRadius = 7.0,

    onStart = function(ctx)
        local cfg = ctx.cfg
        ctx.store.center = ctx.target.coords + vector3(0.0, 0.0, 0.5)
        ctx.store.nextBlind = 0
        ctx:burst('blast', ctx.store.center, 0.7, 'impact')
        if not cfg.casterSees then spawnFx(ctx.key, ctx.store.center, cfg.radius) end
        ctx:relay('start', { c = Obt.T3(ctx.store.center), r = cfg.radius })
        ctx:hint({ 'The Shroud stays where you cast it',
                   cfg.casterSees and 'Only you can see into it – everyone else inside is blind' or 'Everyone inside is blind' })
        ctx:on(function() leaveEffect(ctx.key, ctx.store) end)
    end,

    onTick = function(ctx)
        local cfg, st = ctx.cfg, ctx.store
        local t = ctx:elapsed()

        if cfg.casterSees then
            drawRing(st.center, cfg.radius, t)
            drawCloud(st.center, cfg.radius, t, cfg.casterOpacity, true, cfg.look)
        elseif not insideEffect(ctx.key, st, st.center, cfg.radius, cfg) then
            drawCloud(st.center, cfg.radius, t, cfg.outsideOpacity, false, cfg.look)
        end

        local now = GetGameTimer()
        if now > st.nextBlind then
            st.nextBlind = now + 1500
            for _, ped in ipairs(Act.PedsNear(st.center, cfg.radius, true)) do
                ctx:act(ped, 'blind', { dur = 2.0, acc = cfg.npcAccuracy })
                -- V20: mortals engulfed by the Shroud panic and flee
                if cfg.npcsFlee and not IsPedAPlayer(ped) then
                    ctx:act(ped, 'flee', { ms = 6000 })
                    st.fled = (st.fled or 0) + 1
                end
            end
        end
    end,

    verify = function(ctx)
        if not ctx.store.center then return false, 'no centre' end
        return true, ('shroud standing at the target, %d NPC(s) sent running'):format(ctx.store.fled or 0)
    end,

    -- what other players see
    remote = {
        start = function(r, data)
            r.store.center = Obt.V3(data.c)
            r.store.radius = Obt.Num(data.r, 1.0, 30.0, 7.0)
            if r.store.center then spawnFx(r.key, r.store.center, r.store.radius) end
        end,
        tick = function(r)
            local st = r.store
            if not st.center then return end
            local cfg = Obt.PowerCfg('ShroudOfNight')
            -- inside: nothing to draw, the screen is black
            if not insideEffect(r.key, st, st.center, st.radius, cfg) then
                drawCloud(st.center, st.radius, r:elapsed(), cfg.outsideOpacity, false, cfg.look)
            end
        end,
        stop = function(r) leaveEffect(r.key, r.store) end,
    },
})
