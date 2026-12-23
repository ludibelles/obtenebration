-- client/powers/shroud_of_night.lua
-- •• Shroud of Night – a cloud of absolute darkness at the aimed point. It stays where it is cast.
--
--   The caster     sees straight through it: only a faint ring and thin wisps mark its edge,
--                  and walking into it changes nothing for them.
--   Anyone inside  sees nothing at all: the screen goes completely black until they get out.
--                  NPCs inside cannot aim, and mortals panic and run.
--   Anyone outside sees a mound of thick black smoke where the cloud stands.
--
-- Visible in 10s: cast it on the test dummy (/obt_tp). You see the outline and the dummy inside;
-- a second player who walks in goes blind.

local cos, sin, sqrt, pi = math.cos, math.sin, math.sqrt, math.pi

-- The edge, as the caster sees it.
local function drawOutline(center, radius, t)
    local g = center - vector3(0.0, 0.0, 0.47)
    local a = Config.Draw.accent
    Draw.Ring(g, radius, { a[1], a[2], a[3], 55 }, t * 10.0)
    local n = 12
    for i = 1, n do
        local ang = (i / n) * pi * 2.0
        Draw.Wisp(vector3(center.x + cos(ang) * radius, center.y + sin(ang) * radius, g.z), t, {
            height = radius * 0.5, width = 0.28, spread = 0.5, phase = i * 1.7, alpha = 0.36, seg = 8,
        })
    end
end

-- The cloud, as everyone else sees it from outside: tall columns of smoke standing close
-- together, highest in the middle. { distance from the centre (share of the radius), columns }
local RINGS = { { 0.0, 1 }, { 0.42, 6 }, { 0.82, 11 } }

local function drawCloud(center, radius, t, opacity)
    if opacity <= 0.01 then return drawOutline(center, radius, t) end
    local gz = center.z - 0.5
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
                phase = j * 1.3, alpha = opacity, seg = 12, tex = 'smoke', halo = f > 0.8,
            })
        end
    end
end

-- Smoke particles at the heart and the edge of the cloud (not for the caster).
local function spawnFx(owner, center, radius)
    Fx.AtCoord(owner, 'cloud', center, 1.6)
    for i = 0, 3 do
        local a = i * pi / 2
        local p = Act.GroundAt(center + vector3(cos(a) * radius * 0.8, sin(a) * radius * 0.8, 0.0))
        Fx.AtCoord(owner, 'mist', p, 1.2)
    end
end

-- Complete darkness for this player while they stand inside. Returns true while inside.
local function insideEffect(owner, store, center, radius, cfg)
    local inside = #(GetEntityCoords(PlayerPedId()) - center) <= radius
    if inside == store.inside then return inside end
    store.inside = inside
    if inside then
        Screen.Tc(owner, cfg.timecycle, 1.0, 0.4, 30)
        Screen.Dark(owner, cfg.darkness)
        Sfx.Cue('drone_on')
        UI.Toast('Darkness swallows everything. You cannot see.', 'warn')
    else
        Screen.TcOff(owner)
        Screen.DarkOff(owner)
        Sfx.Cue('drone_off')
    end
    return inside
end

local function leaveEffect(owner, store)
    store.inside = false
    Screen.TcOff(owner)
    Screen.DarkOff(owner)
end

RegisterPower({
    id = 'ShroudOfNight', label = 'Shroud of Night', dots = 2, icon = 'shroud',
    description = 'Conjure a cloud of darkness where you aim. You see through it; everyone else inside is blind, and mortals panic.',
    targeting = 'ground', previewRadius = 7.0,

    onStart = function(ctx)
        local cfg = ctx.cfg
        ctx.store.center = ctx.target.coords + vector3(0.0, 0.0, 0.5)
        ctx.store.nextBlind = 0
        ctx:burst('blast', ctx.store.center, 0.7, 'impact')
        if not cfg.casterSees then spawnFx(ctx.key, ctx.store.center, cfg.radius) end
        ctx:relay('start', { c = Obt.T3(ctx.store.center), r = cfg.radius })
        ctx:hint({ 'The Shroud stays where you cast it', cfg.casterSees and 'You see through it – others inside are blind' or 'Everyone inside is blind' })
        ctx:on(function() leaveEffect(ctx.key, ctx.store) end)
    end,

    onTick = function(ctx)
        local cfg, st = ctx.cfg, ctx.store
        local t = ctx:elapsed()

        if cfg.casterSees then
            drawOutline(st.center, cfg.radius, t)
        elseif not insideEffect(ctx.key, st, st.center, cfg.radius, cfg) then
            drawCloud(st.center, cfg.radius, t, cfg.outsideOpacity)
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
            r.store.radius = Obt.Clamp(tonumber(data.r) or 7.0, 1.0, 30.0)
            if r.store.center then spawnFx(r.key, r.store.center, r.store.radius) end
        end,
        tick = function(r)
            local st = r.store
            if not st.center then return end
            local cfg = Obt.PowerCfg('ShroudOfNight')
            -- inside: nothing to draw, the screen is black
            if not insideEffect(r.key, st, st.center, st.radius, cfg) then
                drawCloud(st.center, st.radius, r:elapsed(), cfg.outsideOpacity)
            end
        end,
        stop = function(r) leaveEffect(r.key, r.store) end,
    },
})
