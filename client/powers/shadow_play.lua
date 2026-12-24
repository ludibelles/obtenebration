-- client/powers/shadow_play.lua
-- • Shadow Play – dark wisps cling to your hands, feet and head. You become near-silent and the
-- AI stops noticing you; NPCs that come close panic, flee and can barely aim.
-- Visible in 10s: black smoke trails from both hands/feet, a faint ring around you, nearby NPCs
-- running away. Toggle: press again to end.

local RING = { 60, 20, 90, 55 }

RegisterPower({
    id = 'ShadowPlay', label = 'Shadow Play', dots = 1, icon = 'wisps', toggle = true,
    description = 'Wisps of darkness cling to you. You move unheard and unnoticed; nearby people panic and lose their aim.',
    targeting = 'none',

    onStart = function(ctx)
        local ped, cfg = ctx.ped, ctx.cfg
        for _, b in ipairs({ Bones.lHand, Bones.rHand }) do ctx:fxBone('hand', ped, b, 0.8) end
        for _, b in ipairs({ Bones.lFoot, Bones.rFoot }) do ctx:fxBone('wisp', ped, b, 0.6) end
        ctx:fxBone('mist', ped, Bones.head, 0.35)
        ctx:mods({ noise = cfg.noise, ignored = cfg.everyoneIgnore, shadeFx = 'wisps' })
        ctx:vignette(0.25)
        ctx:burst('appear', GetEntityCoords(ped), 0.8)
        ctx.store.fled = {}       -- ped -> time it was last scared
        ctx.store.nextScan = 0
        ctx:hint({ 'Shadow Play active – NPCs within ' .. math.floor(cfg.radius) .. ' m flee and miss' })
    end,

    onTick = function(ctx)
        local ped, cfg = ctx.ped, ctx.cfg
        local pos = GetEntityCoords(ped)
        local t = ctx:elapsed()
        -- faint pulsing ring of influence
        Draw.Ring(pos - vector3(0.0, 0.0, 0.97), cfg.radius * (0.97 + math.sin(t * 2.0) * 0.03), RING, t * 20.0)

        local now = GetGameTimer()
        if now < ctx.store.nextScan then return end
        ctx.store.nextScan = now + 1000
        for _, npc in ipairs(Act.PedsNear(pos, cfg.radius, false)) do
            local last = ctx.store.fled[npc] or 0
            if now - last > cfg.fleeMs then
                ctx.store.fled[npc] = now
                ctx:act(npc, 'flee', { ms = cfg.fleeMs })
                ctx.store.scared = (ctx.store.scared or 0) + 1
            end
            ctx:act(npc, 'blind', { dur = 2.0, acc = cfg.npcAccuracy })
        end
    end,

    verify = function(ctx)
        if not Fx.Has(ctx.key) then return false, 'no wisps spawned' end
        return true, ('wisps on body, %d NPC(s) scared'):format(ctx.store.scared or 0)
    end,
})
