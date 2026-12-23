-- client/powers/arms_of_abyss.lua
-- ••• Arms of the Abyss – shadow tentacles erupt from the ground a few metres ahead of you,
-- sway while hunting, then lash out and constrict anyone within reach (NPCs and players).
-- Grabbed peds are pinned, writhe and take damage; grabbed players mash SPACE to break free.
-- [X] releases everyone.
-- Each arm is ONE continuous strand of black smoke (Draw.Tentacle), rising out of a pool of
-- pitch with thin wisps curling round its foot. Visible in 10s: 4 swaying arms of smoke at the
-- anchor; spawn a dummy with /obt_tp and watch one reach out and take it.

local function sid() return GetPlayerServerId(PlayerId()) end

local function bases(anchor, n)
    local out = {}
    for i = 1, n do
        local a = (i / n) * math.pi * 2.0
        out[i] = anchor + vector3(math.cos(a) * 0.55, math.sin(a) * 0.55, 0.0)
    end
    return out
end

local function idleTip(base, i, t, length)
    return base + vector3(math.sin(t * 0.9 + i) * 0.7, math.cos(t * 0.7 + i * 1.3) * 0.7,
        length * (0.85 + math.sin(t * 1.4 + i) * 0.12))
end

local function drawArms(anchor, n, length, t, tips)
    local bs = bases(anchor, n)
    for i = 1, n do
        local tip = tips[i] or idleTip(bs[i], i, t, length)
        local grabbing = tips[i] ~= nil
        Draw.Tentacle(bs[i], tip, t, {
            seg = grabbing and 20 or 14, r0 = 0.26, r1 = grabbing and 0.09 or 0.05,
            sway = grabbing and 0.12 or 0.35, phase = i * 1.7, lift = grabbing and 0.6 or 0.15,
        })
    end
    -- thin smoke licking up round the foot of the arms
    Draw.Wisps(anchor, t, { count = 6, radius = 1.0, height = 1.1, width = 0.3, alpha = 0.5 })
end

local function targetPoint(ped)
    return GetPedBoneCoords(ped, Bones.spine, 0.0, 0.0, 0.0)
end

local function relayTargets(ctx)
    local list = {}
    for i, g in pairs(ctx.store.grabs) do list[#list + 1] = { i = i, ref = Runner.PedRef(g.ped) } end
    ctx:relay('targets', { list = list })
end

local function release(ctx, i, why)
    local g = ctx.store.grabs[i]
    if not g then return end
    ctx.store.grabs[i] = nil
    if DoesEntityExist(g.ped) then
        ctx:act(g.ped, 'release', { tag = g.tag })
        ctx.store.cool[g.ped] = GetGameTimer() + ctx.cfg.regrabDelay * 1000
    end
    if why ~= 'stop' then relayTargets(ctx) end
end

RegisterPower({
    id = 'ArmsOfAbyss', label = 'Arms of the Abyss', dots = 3, icon = 'tentacles',
    description = 'Tentacles of shadow erupt in front of you and seize anyone in reach. Press X to let go.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local fwd = GetEntityForwardVector(ped)
        local anchor = Act.GroundAt(GetEntityCoords(ped) + fwd * cfg.anchorDistance)
        ctx.store.anchor = anchor
        ctx.store.grabs = {}   -- tentacle index -> { ped, tag, untilMs }
        ctx.store.cool = {}    -- ped -> regrab time
        ctx.store.nextSeek = 0
        ctx:burst('appear', anchor, 1.1, 'land')
        ctx:fxAt('mist', anchor, 1.3)
        local pool = Draw.Pool(anchor, 3.0, cfg.duration + 20)
        ctx:on(function() Draw.Unpool(pool) end)
        Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.25)
        ctx:relay('start', { a = Obt.T3(anchor), n = cfg.tentacles, l = cfg.length })
        ctx:hint({ '[X] Release all grabbed', 'Tentacles grab anyone within ' .. math.floor(cfg.reach) .. ' m' })
        ctx:on(function()
            for i in pairs(ctx.store.grabs) do release(ctx, i, 'stop') end
        end)
    end,

    onTick = function(ctx)
        local cfg, st = ctx.cfg, ctx.store
        local t = ctx:elapsed()
        local now = GetGameTimer()

        -- expire / validate grabs
        for i, g in pairs(st.grabs) do
            if not DoesEntityExist(g.ped) or IsPedDeadOrDying(g.ped, true) or now > g.untilMs
               or #(GetEntityCoords(g.ped) - st.anchor) > cfg.reach + 4.0 then
                release(ctx, i, 'expired')
            end
        end

        -- [X] releases all
        if IsControlJustPressed(0, Config.Keys.release) or IsDisabledControlJustPressed(0, Config.Keys.release) then
            for i in pairs(st.grabs) do release(ctx, i, 'manual') end
            Sfx.Cue('deactivate')
        end

        -- hunt for new victims
        if now >= st.nextSeek then
            st.nextSeek = now + 300
            local taken = {}
            for _, g in pairs(st.grabs) do taken[g.ped] = true end
            for _, victim in ipairs(Act.PedsNear(st.anchor, cfg.reach, true)) do
                if not taken[victim] and (st.cool[victim] or 0) < now then
                    local free
                    for i = 1, cfg.tentacles do if not st.grabs[i] then free = i break end end
                    if not free then break end
                    local tag = ('ArmsOfAbyss:%d:%d'):format(free, sid())
                    st.grabs[free] = { ped = victim, tag = tag, untilMs = now + cfg.grabSeconds * 1000 }
                    taken[victim] = true
                    ctx:act(victim, 'grab', { dur = cfg.grabSeconds, dps = cfg.dps, tag = tag, taps = cfg.struggleTaps })
                    ctx:burst('hit', targetPoint(victim), 0.8, 'lash')
                    st.grabbedEver = true
                    relayTargets(ctx)
                end
            end
        end

        local tips = {}
        for i, g in pairs(st.grabs) do
            if DoesEntityExist(g.ped) then tips[i] = targetPoint(g.ped) end
        end
        drawArms(st.anchor, cfg.tentacles, cfg.length, t, tips)
    end,

    onEvent = function(ctx, name, victimSid, tag)
        if name ~= 'freed' then return end
        for i, g in pairs(ctx.store.grabs) do
            if g.tag == tag then
                ctx.store.grabs[i] = nil
                ctx.store.cool[g.ped] = GetGameTimer() + ctx.cfg.regrabDelay * 1000
                ctx:burst('burst', targetPoint(g.ped), 0.7)
                UI.Toast('Your victim tore free!', 'warn')
                relayTargets(ctx)
            end
        end
    end,

    verify = function(ctx)
        if not ctx.store.anchor then return false, 'no anchor' end
        local n = 0
        for _ in pairs(ctx.store.grabs) do n = n + 1 end
        return true, ('tentacles up at anchor; %d grabbed%s'):format(n, ctx.store.grabbedEver and '' or ' (no ped in reach)')
    end,

    remote = {
        start = function(r, data)
            r.store.anchor = Obt.V3(data.a)
            r.store.n = tonumber(data.n) or 4
            r.store.l = tonumber(data.l) or 3.2
            r.store.targets = {}
            if r.store.anchor then
                Fx.AtCoord(r.key, 'mist', r.store.anchor, 1.3)
                r.store.pool = Draw.Pool(r.store.anchor, 3.0, (tonumber(data.life) or 25) + 20)
            end
        end,
        stop = function(r) Draw.Unpool(r.store.pool) end,
        targets = function(r, data)
            r.store.targets = {}
            for _, e in ipairs(type(data.list) == 'table' and data.list or {}) do
                if tonumber(e.i) then r.store.targets[tonumber(e.i)] = e.ref end
            end
        end,
        tick = function(r)
            if not r.store.anchor then return end
            local tips = {}
            for i, ref in pairs(r.store.targets) do
                local ped = Runner.RefPed(ref)
                if ped ~= 0 and DoesEntityExist(ped) then tips[i] = targetPoint(ped) end
            end
            drawArms(r.store.anchor, r.store.n, r.store.l, r:elapsed(), tips)
        end,
    },
})
