-- client/powers/shroud_of_night.lua
-- •• Shroud of Night – a sphere of absolute darkness at the aimed point.
-- From outside: a black, smoking sphere. Inside (you or anyone): the world goes pitch dark with
-- a slow sway; NPCs inside can't aim. Hold [G] to drift the shroud toward your crosshair.

local SHELLS = { 1.0, 0.86, 0.7 }  -- nested spheres give the volume depth

local function drawShroud(center, radius, t)
    local c = Config.Draw.shadow
    for i, k in ipairs(SHELLS) do
        local pulse = 1.0 + math.sin(t * 1.3 + i) * 0.015
        Draw.Sphere(center, radius * k * pulse, { c[1], c[2], c[3], math.min(255, 120 + i * 40) })
    end
end

-- edge/central particles; recreated when the shroud moves
local function spawnFx(owner, list, center, radius)
    for _, h in ipairs(list) do Fx.Stop(h) end
    for i = #list, 1, -1 do list[i] = nil end
    list[#list + 1] = Fx.AtCoord(owner, 'cloud', center, 1.6)
    for i = 0, 3 do
        local a = i * math.pi / 2
        local p = Act.GroundAt(center + vector3(math.cos(a) * radius * 0.8, math.sin(a) * radius * 0.8, 0.0))
        list[#list + 1] = Fx.AtCoord(owner, 'mist', p, 1.2)
    end
end

-- darkness for the local player while inside (used by caster and remote viewers)
local function insideEffect(owner, store, center, radius, cfg)
    local inside = #(GetEntityCoords(PlayerPedId()) - center) <= radius
    if inside == store.inside then return end
    store.inside = inside
    if inside then
        Screen.Tc(owner, cfg.timecycle, cfg.darkness, 0.5, 30)
        Screen.Vignette(owner, 0.55)
        Screen.Shake('DRUNK_SHAKE', 0.25)
        Sfx.Cue('drone_on')
    else
        Screen.TcOff(owner)
        Screen.VignetteOff(owner)
        Screen.StopShake()
        Sfx.Cue('drone_off')
    end
end

local function leaveEffect(owner, store)
    if store.inside then Screen.StopShake() end
    store.inside = false
    Screen.TcOff(owner)
    Screen.VignetteOff(owner)
end

RegisterPower({
    id = 'ShroudOfNight', label = 'Shroud of Night', dots = 2, icon = 'shroud',
    description = 'Conjure a cloud of tar-thick darkness. Inside, nobody can see or aim and mortals panic. Hold G to move it.',
    targeting = 'ground', previewRadius = 7.0,

    onStart = function(ctx)
        local cfg = ctx.cfg
        ctx.store.center = ctx.target.coords + vector3(0.0, 0.0, 0.5)
        ctx.store.fx = {}
        ctx.store.lastFxAt = ctx.store.center
        spawnFx(ctx.key, ctx.store.fx, ctx.store.center, cfg.radius)
        ctx:burst('blast', ctx.store.center, 0.7, 'impact')
        ctx:relay('start', { c = Obt.T3(ctx.store.center), r = cfg.radius })
        ctx:hint({ '[G] hold – drift the shroud toward your crosshair' })
        ctx:on(function() leaveEffect(ctx.key, ctx.store) end)
        ctx.store.nextBlind, ctx.store.nextRelay = 0, 0
    end,

    onTick = function(ctx, dt)
        local cfg, st = ctx.cfg, ctx.store
        local t = ctx:elapsed()

        -- move toward the crosshair while G is held
        if IsControlPressed(0, Config.Keys.move) or IsDisabledControlPressed(0, Config.Keys.move) then
            local hit, p = Targeting.Ray(GetGameplayCamCoord(), GetGameplayCamRot(2), cfg.range + 20.0, 1 + 16, ctx.ped)
            if hit and p then
                local goal = p + vector3(0.0, 0.0, 0.5)
                local d = goal - st.center
                local l = #d
                if l > 0.1 then
                    local step = math.min(l, cfg.moveSpeed * dt)
                    local nc = st.center + d / l * step
                    if #(nc - GetEntityCoords(ctx.ped)) <= cfg.range then st.center = nc end
                end
            end
            local now = GetGameTimer()
            if now > st.nextRelay then
                st.nextRelay = now + 250
                ctx:relay('move', { c = Obt.T3(st.center) })
            end
        end
        if #(st.center - st.lastFxAt) > 1.0 then
            st.lastFxAt = st.center
            spawnFx(ctx.key, st.fx, st.center, cfg.radius)
        end

        drawShroud(st.center, cfg.radius, t)
        if cfg.casterImmune then leaveEffect(ctx.key, st) else insideEffect(ctx.key, st, st.center, cfg.radius, cfg) end

        local now = GetGameTimer()
        if now > st.nextBlind then
            st.nextBlind = now + 1500
            for _, ped in ipairs(Act.PedsNear(st.center, cfg.radius, true)) do
                ctx:act(ped, 'blind', { dur = 2.0, acc = cfg.npcAccuracy })
                -- V20: mortals engulfed by the Shroud panic and flee
                if cfg.npcsFlee and not IsPedAPlayer(ped) then ctx:act(ped, 'flee', { ms = 6000 }) end
            end
        end
    end,

    verify = function(ctx)
        if not ctx.store.center then return false, 'no centre' end
        return Fx.Has(ctx.key), 'shroud sphere drawn at target, particles ' .. Fx.Count(ctx.key)
    end,

    -- what other players see
    remote = {
        start = function(r, data)
            r.store.center = Obt.V3(data.c)
            r.store.radius = tonumber(data.r) or 7.0
            r.store.fx = {}
            r.store.lastFxAt = r.store.center
            if r.store.center then spawnFx(r.key, r.store.fx, r.store.center, r.store.radius) end
        end,
        move = function(r, data)
            local c = Obt.V3(data.c)
            if c then r.store.center = c end
        end,
        tick = function(r)
            local st = r.store
            if not st.center then return end
            if #(st.center - st.lastFxAt) > 1.0 then
                st.lastFxAt = st.center
                spawnFx(r.key, st.fx, st.center, st.radius)
            end
            drawShroud(st.center, st.radius, r:elapsed())
            insideEffect(r.key, st, st.center, st.radius, Obt.PowerCfg('ShroudOfNight'))
        end,
        stop = function(r) leaveEffect(r.key, r.store) end,
    },
})
