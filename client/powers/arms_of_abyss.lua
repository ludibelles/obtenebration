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

-- Where the arms rise from: a ring round the anchor. Worked out once per cast, not every frame.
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

local CFG = Obt.PowerCfg('ArmsOfAbyss')
-- The settings handed to the renderer, refilled for each arm (no new table per arm per frame).
local GRAB = { seg = 20, sway = 0.12, lift = 0.6 }
local IDLE = { seg = 14, sway = 0.4, lift = 0.15 }
local FOOT = { height = 1.3, width = 0.3, alpha = 0.5 }

-- How an arm holds its victim. 0 = at the chest, 1 = coiled round the torso, 2 = wound from the
-- knees to the neck. Returns where the arm ends and, for 1 and 2, the body it winds round.
-- g = { ped, style }; the description of the coil is kept on g and refilled each frame.
local function grip(g, girth)
    local ped, style = g.ped, g.style
    local chest = GetPedBoneCoords(ped, Bones.spine, 0.0, 0.0, 0.0)
    if style ~= 1 and style ~= 2 then return chest, nil end
    local w = g.wrap
    if not w then
        w = {}
        g.wrap = w
    end
    w.top = GetPedBoneCoords(ped, Bones.neck, 0.0, 0.0, 0.0)
    if style == 1 then
        w.foot = GetPedBoneCoords(ped, Bones.pelvis, 0.0, 0.0, 0.0)
        w.radius, w.turns, w.girth = 0.30, Obt.Num(CFG.coilTurns, 1.0, 5.0, 2.5), 0.10 * girth
    else
        w.foot = (GetPedBoneCoords(ped, Bones.lCalf, 0.0, 0.0, 0.0) + GetPedBoneCoords(ped, Bones.rCalf, 0.0, 0.0, 0.0)) * 0.5
        w.radius, w.turns, w.girth = 0.33, Obt.Num(CFG.cocoonTurns, 1.0, 5.0, 5.0), 0.13 * girth
    end
    return chest, w
end

-- bs = bases(...); grabs[i] = { ped = entity, style = 0|1|2 } for the arms that hold someone
local function drawArms(bs, anchor, n, length, t, grabs, girth, spread)
    for i = 1, n do
        local g = grabs[i]
        if g and g.ped and DoesEntityExist(g.ped) then
            local tip, wrap = grip(g, girth)
            GRAB.r0, GRAB.r1, GRAB.phase, GRAB.wrap = 0.26 * girth, 0.09 * girth, i * 1.7, wrap
            Draw.Tentacle(bs[i], tip, t, GRAB)
        else
            IDLE.r0, IDLE.r1, IDLE.phase = 0.26 * girth, 0.05 * girth, i * 1.7
            Draw.Tentacle(bs[i], idleTip(bs[i], i, t, length), t, IDLE)
        end
    end
    -- thin smoke licking up round the foot of the arms
    FOOT.count, FOOT.radius = n + 2, spread + 0.45
    Draw.Wisps(anchor, t, FOOT)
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
    description = 'Tentacles of shadow erupt in front of you and seize anyone in reach, dragging drivers out of their cars. Press X to let go.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local fwd = GetEntityForwardVector(ped)
        local anchor = Act.GroundAt(GetEntityCoords(ped) + fwd * cfg.anchorDistance)
        ctx.store.anchor = anchor
        ctx.store.bases = bases(anchor, cfg.tentacles, cfg.spread)
        ctx.store.nextCheck = 0
        ctx.store.grabs = {}   -- tentacle index -> { ped, tag, untilMs, style }
        ctx.store.cool = {}    -- ped -> regrab time
        ctx.store.nextSeek = 0
        ctx:burst('appear', anchor, 1.1, 'land')
        ctx:fxAt('mist', anchor, 1.3)
        local pool = Draw.Pool(anchor, 2.2 + cfg.spread * 2.0, cfg.duration + 20)
        ctx:on(function() Draw.Unpool(pool) end)
        Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.25)
        ctx:relay('start', { a = Obt.T3(anchor), n = cfg.tentacles, l = cfg.length, g = cfg.thickness, s = cfg.spread })
        ctx:hint({ '[X] Release all grabbed', ('%d arms seize anyone within %d m%s'):format(cfg.tentacles, math.floor(cfg.reach),
            cfg.vehicles ~= false and ', in vehicles too' or '') })
        ctx:on(function()
            for i in pairs(ctx.store.grabs) do release(ctx, i, 'stop') end
        end)
    end,

    onTick = function(ctx)
        local cfg, st = ctx.cfg, ctx.store
        local t = ctx:elapsed()
        local now = GetGameTimer()

        -- expire / validate grabs: five times a second is plenty
        if now >= st.nextCheck then
            st.nextCheck = now + 200
            for i, g in pairs(st.grabs) do
                if not DoesEntityExist(g.ped) or IsPedDeadOrDying(g.ped, true) or now > g.untilMs
                   or #(GetEntityCoords(g.ped) - st.anchor) > cfg.reach + 4.0 then
                    release(ctx, i, 'expired')
                end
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
            -- (people in passing vehicles too, unless the config says otherwise: the arms catch cars)
            for _, victim in ipairs(Act.PedsNear(st.anchor, cfg.reach, true, cfg.vehicles ~= false)) do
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
                    -- a bigger blow where an arm strikes a vehicle
                    ctx:burst('hit', targetPoint(victim), IsPedInAnyVehicle(victim, false) and 1.5 or 0.8, 'lash')
                    st.grabbedEver = true
                    relayTargets(ctx)
                end
            end
        end

        drawArms(st.bases, st.anchor, cfg.tentacles, cfg.length, t, st.grabs, cfg.thickness, cfg.spread)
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
                r.store.bases = bases(r.store.anchor, r.store.n, r.store.s)
                Fx.AtCoord(r.key, 'mist', r.store.anchor, 1.3)
                r.store.pool = Draw.Pool(r.store.anchor, 2.2 + r.store.s * 2.0, Obt.Num(data.life, 1, 120, 25) + 20)
            end
        end,
        stop = function(r) Draw.Unpool(r.store.pool) end,
        targets = function(r, data)
            r.store.targets = {}
            r.store.lookAt = 0
            local list = type(data.list) == 'table' and data.list or {}
            for k = 1, math.min(#list, 12) do
                local e = list[k]
                local i = type(e) == 'table' and math.floor(Obt.Num(e.i, 1, 12, 0)) or 0
                if i > 0 then r.store.targets[i] = { ref = e.ref, style = math.floor(Obt.Num(e.w, 0, 2, 0)) } end
            end
        end,
        tick = function(r)
            local st = r.store
            if not st.anchor then return 500 end
            if #(Remote.me - st.anchor) > Remote.FAR then return 500 end   -- out of sight: look again later
            -- which ped each arm holds is looked up twice a second, not every frame
            local now = GetGameTimer()
            if now >= (st.lookAt or 0) then
                st.lookAt = now + 500
                for _, e in pairs(st.targets) do
                    local ped = Runner.RefPed(e.ref)
                    e.ped = (ped ~= 0 and DoesEntityExist(ped) and IsEntityAPed(ped)) and ped or nil
                end
            end
            drawArms(st.bases, st.anchor, st.n, st.l, r:elapsed(), st.targets, st.g, st.s)
        end,
    },
})
