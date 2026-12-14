-- client/powers/ahrimans_demesne.lua
-- ••••• •••• Ahriman's Demesne – channel for a few seconds while a ring of shadow columns grows
-- around you and the ground trembles, then detonate: everyone in the radius is hurled away and
-- badly hurt, vehicles are wrecked and their windows burst.
-- Interrupted if you die or are knocked down; pressing it again during the channel cancels.
-- Visible in 4s: channel bar + growing red ring + columns + rising shake, then a black blast,
-- flash and every NPC/dummy nearby ragdolls away.

local DICT, CLIP = 'rcmbarry', 'mind_control_b_loop'

local function drawChannel(c, radius, k, t)
    local d = Config.Draw.danger
    Draw.Ring(c + vector3(0.0, 0.0, 0.04), radius * k, d, t * 90.0)
    Draw.Ring(c + vector3(0.0, 0.0, 0.05), radius, { d[1], d[2], d[3], 60 }, -t * 30.0)
    Draw.Cylinder(c, radius * k, 0.6 + k * 2.5, { 20, 0, 30, math.floor(50 + 70 * k) })
end

local function detonationFx(c, radius)
    Fx.Burst('blast', c, 2.0)
    for i = 0, 7 do
        local a = i * math.pi / 4
        Fx.Burst('burst', Act.GroundAt(c + vector3(math.cos(a) * radius * 0.7, math.sin(a) * radius * 0.7, 0.0)), 1.4)
    end
    Sfx.AtCoord('impact', c)
    Sfx.AtCoord('flash', c)
end

local function nearViewerFx(c, radius)
    local d = #(GetEntityCoords(PlayerPedId()) - c)
    if d > radius * 3 then return end
    Screen.Flash('#000000', d <= radius and 600 or 300)
    Screen.Postfx(Config.Screen.blastPostfx, 0)
    Screen.Shake('LARGE_EXPLOSION_SHAKE', d <= radius and 0.7 or 0.35)
end

RegisterPower({
    id = 'AhrimansDemesne', label = "Ahriman's Demesne", dots = 9, icon = 'storm', instant = true,
    description = 'Channel the abyss, then unleash a storm of shadow that hurls and wrecks everything around you.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local c = Act.GroundAt(GetEntityCoords(ped))
        ctx.store.c = c
        ctx:relay('start', { c = Obt.T3(c), r = cfg.radius, ch = cfg.channel, life = cfg.channel + 4 })
        ctx:on(function()
            StopAnimTask(PlayerPedId(), DICT, CLIP, 2.0)
            StopGameplayCamShaking(false)
            UI.Channel(false)
        end)
        Act.Anim(ped, DICT, CLIP, 1, -1)
        ctx:fxBone('aura', ped, Bones.spine, 1.0)
        for i = 0, 5 do
            local a = i * math.pi / 3
            ctx:fxAt('column', Act.GroundAt(c + vector3(math.cos(a) * cfg.radius * 0.6, math.sin(a) * cfg.radius * 0.6, 0.0)), 1.0)
        end
        ctx:loopSound('heartbeat')
        Sfx.Cue('channel', { seconds = cfg.channel })
        ShakeGameplayCam('VIBRATE_SHAKE', 0.05)

        -- channel
        local total = math.floor(cfg.channel * 1000)
        local nextTick = 0
        local t0 = GetGameTimer()
        while true do
            local el = GetGameTimer() - t0
            local k = math.min(1.0, el / total)
            if not ctx.alive then return end                     -- cancelled (re-press / stop)
            if IsEntityDead(ped) or IsPedRagdoll(ped) then
                UI.Toast("Ahriman's Demesne interrupted.", 'warn')
                ctx.store.interrupted = true
                return
            end
            drawChannel(c, cfg.radius, Obt.Smooth(k), el / 1000.0)
            SetGameplayCamShakeAmplitude(0.05 + k * 0.9)
            UI.Channel(true, k, "Ahriman's Demesne")
            if el >= nextTick then
                nextTick = el + 500
                Sfx.Play('tick')
            end
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            if k >= 1.0 then break end
            Wait(0)
        end
        UI.Channel(false)
        StopGameplayCamShaking(false)

        -- detonate
        detonationFx(c, cfg.radius)
        nearViewerFx(c, cfg.radius)
        ctx:relay('detonate', { c = Obt.T3(c), r = cfg.radius })
        local hits = 0
        for _, victim in ipairs(Act.PedsNear(c, cfg.radius, true)) do
            local d = #(GetEntityCoords(victim) - c)
            local k = 1.0 - 0.5 * (d / cfg.radius)
            ctx:act(victim, 'blast', { amt = cfg.damage * k, force = cfg.force * k, from = Obt.T3(c) })
            hits = hits + 1
        end
        if cfg.affectCaster then
            ctx:act(ped, 'blast', { amt = cfg.damage * 0.25, force = cfg.force * 0.4, from = Obt.T3(c + vector3(0.3, 0.3, 0.0)) })
        end
        for _, veh in ipairs(Act.VehiclesNear(c, cfg.radius)) do
            local vp = GetEntityCoords(veh)
            ctx:act(veh, 'vblast', { amt = cfg.vehicleDamage, force = cfg.force, from = Obt.T3(c) })
            if cfg.explosions and #(vp - c) > 6.0 then
                AddExplosion(vp.x, vp.y, vp.z, 7, 0.6, true, false, 0.4)   -- 7 = EXPLOSION_CAR
            end
        end
        ctx.store.detonated = true
        ctx.store.hits = hits
    end,

    verify = function(ctx)
        if not ctx.store.detonated then return false, ctx.store.interrupted and 'interrupted' or 'did not detonate' end
        return true, ('detonated, %d ped(s) hit'):format(ctx.store.hits or 0)
    end,

    remote = {
        start = function(r, data)
            r.store.c = Obt.V3(data.c)
            r.store.r = tonumber(data.r) or 16.0
            r.store.ch = tonumber(data.ch) or 3.0
        end,
        tick = function(r)
            if r.store.c and not r.store.done then
                drawChannel(r.store.c, r.store.r, Obt.Smooth(math.min(1.0, r:elapsed() / r.store.ch)), r:elapsed())
            end
        end,
        detonate = function(r, data)
            r.store.done = true
            local c = Obt.V3(data.c) or r.store.c
            if not c then return end
            detonationFx(c, tonumber(data.r) or r.store.r)
            nearViewerFx(c, tonumber(data.r) or r.store.r)
        end,
    },
})
