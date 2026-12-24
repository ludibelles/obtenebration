-- client/powers/arms_of_abyss.lua
-- ••• Arms of the Abyss – shadow tentacles erupt from the ground a few metres ahead of you,
-- sway while hunting, then lash out and constrict anyone within reach (NPCs and players).
-- Grabbed peds are pinned, writhe and take damage; grabbed players mash SPACE to break free.
-- [X] releases everyone.
-- Each arm is ONE continuous strand of black smoke (Draw.Tentacle), rising out of a pool of
-- pitch with thin wisps curling round its foot. An arm that takes someone does not just touch
-- them: depending on a roll it holds on at the chest, coils round the torso, or winds from the
-- knees to the neck so that most of the body is hidden (Config: wrapChance, cocoonChance).
-- Visible in 10s: six tall swaying arms of smoke at the anchor; spawn a dummy with /obt_tp and
-- watch one reach out and wind round it.

local function sid() return GetPlayerServerId(PlayerId()) end

local function bases(anchor, n, spread)
    local out = {}
    for i = 1, n do
        local a = (i / n) * math.pi * 2.0
        out[i] = anchor + vector3(math.cos(a) * spread, math.sin(a) * spread, 0.0)
    end
    return out
end

local function idleTip(base, i, t, length)
    return base + vector3(math.sin(t * 0.9 + i) * 0.9, math.cos(t * 0.7 + i * 1.3) * 0.9,
        length * (0.85 + math.sin(t * 1.4 + i) * 0.12))
end

-- How an arm holds its victim. 0 = at the chest, 1 = coiled round the torso, 2 = wound from the
-- knees to the neck. Returns where the arm ends and, for 1 and 2, the body it winds round.
local function grip(ped, style, girth)
    local chest = GetPedBoneCoords(ped, Bones.spine, 0.0, 0.0, 0.0)
    local cfg = Obt.PowerCfg('ArmsOfAbyss')
    if style == 1 then
        return chest, {
            foot = GetPedBoneCoords(ped, Bones.pelvis, 0.0, 0.0, 0.0),
            top = GetPedBoneCoords(ped, Bones.neck, 0.0, 0.0, 0.0),
            radius = 0.30, turns = Obt.Num(cfg.coilTurns, 1.0, 5.0, 2.5), girth = 0.10 * girth,
        }
    elseif style == 2 then
        local knees = (GetPedBoneCoords(ped, Bones.lCalf, 0.0, 0.0, 0.0) + GetPedBoneCoords(ped, Bones.rCalf, 0.0, 0.0, 0.0)) * 0.5
        return chest, {
            foot = knees,
            top = GetPedBoneCoords(ped, Bones.neck, 0.0, 0.0, 0.0),
            radius = 0.33, turns = Obt.Num(cfg.cocoonTurns, 1.0, 5.0, 5.0), girth = 0.13 * girth,
        }
    end
    return chest, nil
end

-- grabs[i] = { ped = entity, style = 0|1|2 } for the arms that hold someone
local function drawArms(anchor, n, length, t, grabs, girth, spread)
    local bs = bases(anchor, n, spread)
    for i = 1, n do
        local g = grabs[i]
        local tip, wrap
        if g then tip, wrap = grip(g.ped, g.style, girth) end
        if tip then
            Draw.Tentacle(bs[i], tip, t, {
                seg = 20, r0 = 0.26 * girth, r1 = 0.09 * girth, sway = 0.12, phase = i * 1.7, lift = 0.6, wrap = wrap,
            })
        else
            Draw.Tentacle(bs[i], idleTip(bs[i], i, t, length), t, {
                seg = 14, r0 = 0.26 * girth, r1 = 0.05 * girth, sway = 0.4, phase = i * 1.7, lift = 0.15,
            })
        end
    end
    -- thin smoke licking up round the foot of the arms
    Draw.Wisps(anchor, t, { count = n + 2, radius = spread + 0.45, height = 1.3, width = 0.3, alpha = 0.5 })
end

local function targetPoint(ped)
    return GetPedBoneCoords(ped, Bones.spine, 0.0, 0.0, 0.0)
end

local function relayTargets(ctx)
    local list = {}
    for i, g in pairs(ctx.store.grabs) do list[#list + 1] = { i = i, ref = Runner.PedRef(g.ped), w = g.style } end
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
        local pool = Draw.Pool(anchor, 2.2 + cfg.spread * 2.0, cfg.duration + 20)
        ctx:on(function() Draw.Unpool(pool) end)
        Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.25)
        ctx:relay('start', { a = Obt.T3(anchor), n = cfg.tentacles, l = cfg.length, g = cfg.thickness, s = cfg.spread })
        ctx:hint({ '[X] Release all grabbed', ('%d arms seize anyone within %d m'):format(cfg.tentacles, math.floor(cfg.reach)) })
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
                    -- how much of the victim this arm covers
                    local roll = math.random()
                    local style = roll < cfg.cocoonChance and 2 or (roll < cfg.wrapChance and 1 or 0)
                    st.grabs[free] = { ped = victim, tag = tag, untilMs = now + cfg.grabSeconds * 1000, style = style }
                    taken[victim] = true
                    ctx:act(victim, 'grab', { dur = cfg.grabSeconds, dps = cfg.dps, tag = tag, taps = cfg.struggleTaps })
                    ctx:burst('hit', targetPoint(victim), 0.8, 'lash')
                    st.grabbedEver = true
                    relayTargets(ctx)
                end
            end
        end

        local held = {}
        for i, g in pairs(st.grabs) do
            if DoesEntityExist(g.ped) then held[i] = g end
        end
        drawArms(st.anchor, cfg.tentacles, cfg.length, t, held, cfg.thickness, cfg.spread)
    end,

    onEvent = function(ctx, name, victimSid, tag)
        if name ~= 'freed' then return end
        for i, g in pairs(ctx.store.grabs) do
            if g.tag == tag then
                ctx.store.grabs[i] = nil
                ctx.store.cool[g.ped] = GetGameTimer() + ctx.cfg.regrabDelay * 1000
                if DoesEntityExist(g.ped) then ctx:burst('burst', targetPoint(g.ped), 0.7) end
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
        -- everything that arrives here came over the network: clamp it before it is used
        start = function(r, data)
            r.store.anchor = Obt.V3(data.a)
            r.store.n = math.floor(Obt.Num(data.n, 1, 12, 6))
            r.store.l = Obt.Num(data.l, 1.0, 10.0, 4.6)
            r.store.g = Obt.Num(data.g, 0.5, 3.0, 1.0)
            r.store.s = Obt.Num(data.s, 0.2, 3.0, 0.9)
            r.store.targets = {}
            if r.store.anchor then
                Fx.AtCoord(r.key, 'mist', r.store.anchor, 1.3)
                r.store.pool = Draw.Pool(r.store.anchor, 2.2 + r.store.s * 2.0, Obt.Num(data.life, 1, 120, 25) + 20)
            end
        end,
        stop = function(r) Draw.Unpool(r.store.pool) end,
        targets = function(r, data)
            r.store.targets = {}
            local list = type(data.list) == 'table' and data.list or {}
            for k = 1, math.min(#list, 12) do
                local e = list[k]
                local i = type(e) == 'table' and math.floor(Obt.Num(e.i, 1, 12, 0)) or 0
                if i > 0 then r.store.targets[i] = { ref = e.ref, style = math.floor(Obt.Num(e.w, 0, 2, 0)) } end
            end
        end,
        tick = function(r)
            if not r.store.anchor then return end
            local held = {}
            for i, e in pairs(r.store.targets) do
                local ped = Runner.RefPed(e.ref)
                if ped ~= 0 and DoesEntityExist(ped) and IsEntityAPed(ped) then held[i] = { ped = ped, style = e.style } end
            end
            drawArms(r.store.anchor, r.store.n, r.store.l, r:elapsed(), held, r.store.g, r.store.s)
        end,
    },
})
