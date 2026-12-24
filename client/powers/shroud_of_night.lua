-- client/powers/shroud_of_night.lua
-- •• Shroud of Night – a cloud of absolute darkness at the aimed point. It stays where it is cast.
--
--   Anyone inside   sees nothing at all: the screen is black until they get out, and a prompt
--                   tells them why. NPCs inside cannot aim, and mortals panic and run.
--   Anyone outside  sees a solid black cloud. Nothing inside it can be made out.
--   The caster      sees the same cloud as a faint ghost and looks straight through it, from
--                   outside and from inside. The caster is never blinded.
--
-- The cloud is a ball of black (the game's sphere marker) with smoke round its foot. With
-- Config.Draw.mode = 'ribbons' it is built from drawn columns and discs of smoke instead.
--
-- Visible in 10s: cast it on the test dummy (/obt_tp). You see a faint dark cloud with the dummy
-- still visible inside; a second player sees a black mass, and goes blind when they walk in.

local cos, sin, sqrt, pi = math.cos, math.sin, math.sqrt, math.pi

-- Columns of smoke: { distance from the centre (share of the radius), how many }
local RINGS  = { { 0.0, 1 }, { 0.42, 6 }, { 0.82, 11 } }
-- Discs of darkness stacked toward the viewer (share of the radius), so that people standing in
-- the near half of the cloud are hidden as well as those in the middle.
local LAYERS = { 0.0, 0.45, 0.8 }
-- Particle mode: smoke emitters round the foot of the dome.
local RIM = 6

---Draw the cloud for this viewer.
---@param opacity number 1.0 = nothing shows through, 0.1 = a faint ghost
---@param ghost boolean the caster's see-through version (one thin layer instead of a solid mass)
local function drawCloud(center, radius, t, opacity, ghost)
    if opacity <= 0.004 then return end
    local gz = center.z - 0.5

    if Draw.Mode() ~= 'ribbons' then
        -- Particle smoke cannot be made solid, so the dark itself is the game's sphere marker:
        -- one ball of black, exactly the size of the blind zone. Solid for everyone else, a
        -- faint ghost for the caster. Smoke round its foot hides the hard edge.
        Draw.Dome(center, radius, opacity)
        if not ghost then
            for i = 1, RIM do
                local ang = (i / RIM) * pi * 2.0
                Draw.Wisp(vector3(center.x + cos(ang) * radius * 0.92, center.y + sin(ang) * radius * 0.92, gz), t, {
                    height = radius * 0.5, width = radius * 0.45, grow = 0.3,
                })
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
        for _, f in ipairs(LAYERS) do
            local off = math.min(radius * f, math.max(0.0, d - 0.8))   -- never behind the camera
            local chord = sqrt(1.0 - f * f)
            Draw.Puff(mid + dir * off, radius * 3.0 * chord, radius * 2.2 * chord, opacity)
        end
    end

    -- its billowing outline: tall columns standing close together, highest in the middle
    local a = ghost and opacity * 0.5 or opacity
    local j = 0
    for _, ring in ipairs(RINGS) do
        local f, count = ring[1], ring[2]
        for i = 1, count do
            j = j + 1
            local ang = (i / count) * pi * 2.0 + f * 2.0 + sin(t * 0.2 + j) * 0.08
            local d = radius * f
            Draw.Wisp(vector3(center.x + cos(ang) * d, center.y + sin(ang) * d, gz), t, {
                height = radius * (0.5 + 0.8 * sqrt(1.0 - f * f)) * (1.0 + 0.14 * sin(j * 2.4)),
                width = radius * 0.68, grow = 0.3, spread = radius * 0.1, fade = 0.75,
                phase = j * 1.3, alpha = a, seg = 12, tex = 'smoke', halo = (not ghost) and f > 0.8,
            })
        end
    end
end

-- The edge on the ground, for the caster only.
local function drawRing(center, radius, t)
    local c = Config.Draw.accent
    Draw.Ring(center - vector3(0.0, 0.0, 0.47), radius, { c[1], c[2], c[3], 60 }, t * 10.0)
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
            drawCloud(st.center, cfg.radius, t, cfg.casterOpacity, true)
        elseif not insideEffect(ctx.key, st, st.center, cfg.radius, cfg) then
            drawCloud(st.center, cfg.radius, t, cfg.outsideOpacity, false)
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
                drawCloud(st.center, st.radius, r:elapsed(), cfg.outsideOpacity, false)
            end
        end,
        stop = function(r) leaveEffect(r.key, r.store) end,
    },
})
