-- client/powers/darkness_within.lua
-- ••••• • The Darkness Within – a torrent of shadow pours from your mouth and engulfs the target,
-- siphoning their life; you regain a share of it (V20: half). Breaks if they die, vanish, get too
-- far – or, if Config says so, when you are hit (V20: the darkness returns when you are attacked).
-- Visible in 10s: an animated dark beam between you and the target, a dark aura on them,
-- their health falling (dummy 3D text) and yours rising.

local function beam(from, to, t)
    Draw.Beam(from, to, t, { count = 22, speed = 0.8 })
end

RegisterPower({
    id = 'DarknessWithin', label = 'The Darkness Within', dots = 6, icon = 'drain',
    description = 'Vomit forth the darkness of your soul onto a target and siphon their life into you.',
    targeting = 'ped',

    onStart = function(ctx)
        local victim = ctx.target.ped
        if not victim or not DoesEntityExist(victim) then return ctx:finish('no_target') end
        ctx.store.victim = victim
        ctx.store.nextTick = 0
        ctx.store.drained = 0
        ctx.store.hp = GetEntityHealth(ctx.ped)
        ctx:fxBone('aura', victim, Bones.spine, 0.7)
        ctx:fxBone('wisp', ctx.ped, Bones.head, 0.5)
        ctx:burst('hit', GetEntityCoords(victim), 0.9, 'hit')
        Act.Anim(ctx.ped, 'rcmbarry', 'bar_1_attack_idle_aln', 49, -1)
        ctx:on(function() StopAnimTask(ctx.ped, 'rcmbarry', 'bar_1_attack_idle_aln', 2.0) end)
        ctx:loopSound('heartbeat')
        ctx:relay('start', { v = Runner.PedRef(victim) })
        ctx:hint({ 'Draining – stay within ' .. math.floor(ctx.cfg.breakRange) .. ' m' })
    end,

    onTick = function(ctx)
        local cfg, st = ctx.cfg, ctx.store
        local v = st.victim
        if not DoesEntityExist(v) or IsPedDeadOrDying(v, true) then
            UI.Toast('The Darkness Within: the vessel is empty.', 'info')
            return false
        end
        if cfg.breakOnDamage and GetEntityHealth(ctx.ped) < st.hp - 5 then
            UI.Toast('The Darkness Within: you were struck – the darkness returns to you.', 'warn')
            return false
        end
        local me = GetPedBoneCoords(ctx.ped, Bones.head, 0.0, 0.07, 0.0)   -- the mouth
        local them = GetPedBoneCoords(v, Bones.spine3, 0.0, 0.0, 0.0)
        if #(me - them) > cfg.breakRange then
            UI.Toast('The Darkness Within: link broken (too far).', 'warn')
            return false
        end
        beam(them, me, ctx:elapsed())

        local now = GetGameTimer()
        if now >= st.nextTick then
            st.nextTick = now + math.floor(cfg.tick * 1000)
            local amt = cfg.dps * cfg.tick
            ctx:act(v, 'damage', { amt = amt })
            st.drained = st.drained + amt
            local hp, max = GetEntityHealth(ctx.ped), GetEntityMaxHealth(ctx.ped)
            if hp > 0 and hp < max then
                SetEntityHealth(ctx.ped, math.min(max, hp + math.floor(amt * cfg.healRatio + 0.5)))
            end
            st.hp = math.max(st.hp, GetEntityHealth(ctx.ped))  -- healing must not mask a hit
        end
    end,

    verify = function(ctx)
        if not ctx.store.victim then return false, 'no target (spawn one with /obt_tp)' end
        return true, ('beam linked, %.0f HP drained'):format(ctx.store.drained or 0)
    end,

    remote = {
        start = function(r, data)
            r.store.ref = data.v
            local v = Runner.RefPed(data.v)
            if v ~= 0 then Fx.OnBone(r.key, 'aura', v, Bones.spine, 0.7) end
        end,
        tick = function(r)
            local v, c = Runner.RefPed(r.store.ref), r:ped()
            if v == 0 or c == 0 or not DoesEntityExist(v) or not DoesEntityExist(c) then return end
            beam(GetPedBoneCoords(v, Bones.spine3, 0.0, 0.0, 0.0), GetPedBoneCoords(c, Bones.head, 0.0, 0.07, 0.0), r:elapsed())
        end,
    },
})
