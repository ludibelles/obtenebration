-- client/powers/combo_fear_of_the_dark.lua
-- Combination: Fear of the Dark (Presence ••, Obtenebration ••) – Lore of the Clans p.125.
-- Shadow Play turned into terror: people around you see frightening shapes forming in the
-- shadows at the edge of their vision. Those who fail their nerve run in terror.
-- Gameplay: up to `maxTargets` nearest people within `radius` are affected. NPCs flee and can't
-- aim; players get a dark, swaying screen, a heartbeat and shadow-shapes writhing around them.
-- Visible in 5s: tentacle-shapes rise around nearby NPCs (and the dummy), NPCs run away.

local SHAPE = { seg = 9, r0 = 0.16, r1 = 0.05, sway = 0.35, lift = 0.3 }

local function shapes(victims, t)
    for vi, ped in ipairs(victims) do
        if DoesEntityExist(ped) and not IsEntityDead(ped) then
            local c = GetEntityCoords(ped)
            for i = 1, 3 do
                local a = t * 0.4 + vi + i * 2.1
                local base = vector3(c.x + math.cos(a) * 1.6, c.y + math.sin(a) * 1.6, c.z - 0.95)
                SHAPE.phase = i + vi
                Draw.Tentacle(base, base + vector3(0.0, 0.0, 1.7 + math.sin(t * 2 + i) * 0.3), t, SHAPE)
            end
        end
    end
end

RegisterPower({
    id = 'FearOfTheDark', label = 'Fear of the Dark', dots = 2, combo = 'Presence ••',
    icon = 'fear', order = 102,
    description = 'Fill the shadows around nearby people with terrible shapes. Mortals flee in terror.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local pos = GetEntityCoords(ped)
        local list = Act.PedsNear(pos, cfg.radius, true)
        table.sort(list, function(a, b) return #(GetEntityCoords(a) - pos) < #(GetEntityCoords(b) - pos) end)
        local victims, refs = {}, {}
        for i = 1, math.min(#list, cfg.maxTargets) do
            victims[#victims + 1] = list[i]
            refs[#refs + 1] = Runner.PedRef(list[i])
            ctx:act(list[i], 'terror', { dur = cfg.duration })
            ctx:fxBone('wisp', list[i], Bones.spine, 0.6)
        end
        ctx.store.victims = victims
        ctx:fxBone('hand', ped, Bones.lHand, 0.6)
        ctx:fxBone('hand', ped, Bones.rHand, 0.6)
        Sfx.Play('heartbeat')
        Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.1)
        ctx:relay('start', { v = refs })
        if #victims == 0 then UI.Toast('Fear of the Dark: nobody nearby to terrify.', 'warn') end
    end,

    onTick = function(ctx)
        shapes(ctx.store.victims, ctx:elapsed())
    end,

    verify = function(ctx)
        local n = #(ctx.store.victims or {})
        if n == 0 then return false, 'nobody in range (spawn one with /obt_tp)' end
        return true, ('%d terrified'):format(n)
    end,

    remote = {
        start = function(r, data)
            -- from the network: at most a handful of victims
            r.store.refs = {}
            local list = type(data.v) == 'table' and data.v or {}
            for i = 1, math.min(#list, 10) do r.store.refs[i] = list[i] end
        end,
        tick = function(r)
            -- who the shapes stand round is looked up twice a second, not every frame
            local now = GetGameTimer()
            if now >= (r.store.lookAt or 0) then
                r.store.lookAt = now + 500
                local victims, me = {}, PlayerPedId()
                for _, ref in ipairs(r.store.refs) do
                    local p = Runner.RefPed(ref)
                    if p ~= 0 and p ~= me and DoesEntityExist(p) then victims[#victims + 1] = p end
                end
                r.store.victims = victims
            end
            if #r.store.victims == 0 then return 250 end
            shapes(r.store.victims, r:elapsed())
        end,
    },
})
