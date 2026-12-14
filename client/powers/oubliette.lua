-- client/powers/oubliette.lua
-- ••••• ••• Oubliette – seal a target inside a cell of solid shadow. They are pinned in place,
-- cower, and slowly suffocate. A grabbed PLAYER's screen goes black with a heartbeat.
-- Visible in 10s: a dark rotating cage of shadow bars and a smoke column around the target,
-- who freezes in a cowering pose and loses health.

local BARS = 10

local function drawCage(c, radius, t)
    local col, acc = Config.Draw.shadow, Config.Draw.accent
    Draw.Cylinder(c - vector3(0.0, 0.0, 0.05), radius, 2.4, { col[1], col[2], col[3], 110 })
    Draw.Ring(c + vector3(0.0, 0.0, 0.03), radius + 0.15, acc, t * 70.0)
    Draw.Ring(c + vector3(0.0, 0.0, 2.35), radius + 0.05, acc, -t * 70.0)
    for i = 0, BARS - 1 do
        local a = t * 0.6 + i * (math.pi * 2 / BARS)
        local bx, by = c.x + math.cos(a) * radius, c.y + math.sin(a) * radius
        for j = 0, 5 do
            Draw.Sphere(vector3(bx, by, c.z + 0.2 + j * 0.42), 0.09, (j % 2 == 0) and col or acc)
        end
    end
end

local function tagFor() return 'Oubliette:' .. GetPlayerServerId(PlayerId()) end

RegisterPower({
    id = 'Oubliette', label = 'Oubliette', dots = 8, icon = 'cage',
    description = 'Imprison a target in a cell of solid shadow. They cannot move and slowly suffocate.',
    targeting = 'ped',

    onStart = function(ctx)
        local cfg = ctx.cfg
        local v = ctx.target.ped
        if not v or not DoesEntityExist(v) then return ctx:finish('no_target') end
        ctx.store.victim = v
        ctx.store.tag = tagFor()
        local c = Act.GroundAt(GetEntityCoords(v))
        ctx.store.c = c
        ctx:act(v, 'freeze', { dur = cfg.duration, dps = cfg.dps, tag = ctx.store.tag, kind = 'oubliette', tc = cfg.timecycle })
        ctx:burst('appear', c, 1.1, 'land')
        ctx:fxAt('column', c, 1.0)
        ctx:fxAt('mist', c, 0.9)
        ctx:relay('start', { v = Runner.PedRef(v), c = Obt.T3(c), r = cfg.cageRadius })
        ctx:on(function()
            if DoesEntityExist(ctx.store.victim) then
                ctx:act(ctx.store.victim, 'release', { tag = ctx.store.tag })
                Fx.Burst('burst', GetEntityCoords(ctx.store.victim), 1.0)
            end
        end)
        ctx:hint({ 'Oubliette holds for ' .. cfg.duration .. ' s – press again to release' })
    end,

    onTick = function(ctx)
        local v = ctx.store.victim
        if not DoesEntityExist(v) then return false end
        if IsPedDeadOrDying(v, true) then
            UI.Toast('Oubliette: the prisoner has expired.', 'info')
            return false
        end
        drawCage(ctx.store.c, ctx.cfg.cageRadius, ctx:elapsed())
    end,

    verify = function(ctx)
        local v = ctx.store.victim
        if not v then return false, 'no target (spawn one with /obt_tp)' end
        if Act.IsLocal(v) and not IsEntityPositionFrozen(v) then return false, 'target not frozen' end
        return true, 'target sealed in cage'
    end,

    remote = {
        start = function(r, data)
            r.store.c = Obt.V3(data.c)
            r.store.r = tonumber(data.r) or 1.1
            if r.store.c then
                Fx.AtCoord(r.key, 'column', r.store.c, 1.0)
                Fx.AtCoord(r.key, 'mist', r.store.c, 0.9)
            end
        end,
        tick = function(r)
            if r.store.c then drawCage(r.store.c, r.store.r, r:elapsed()) end
        end,
    },
})
