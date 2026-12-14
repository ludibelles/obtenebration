-- client/powers/shadow_watchtower.lua
-- ••••• ••• Shadow Watchtower (Lore of the Clans p.124) – an advanced Tenebrous Form: you merge
-- so fully with the shadow you stand in that you become part of it. Merged, you are almost
-- indestructible, seen only as an indistinct shadow, and you see everything around you as if you
-- stood there. You may shift to another shadowed area nearby.
--   [E] shift to another shadow (aim, then E to confirm) · [Backspace] or press again: re-form.
-- Visible in 5s: your body dissolves into a dark smudge on the ground; bullets, cars and fire do
-- nothing; E moves the smudge to where you aim.

local function puddle(c, t)
    local d = Config.Draw.shadow
    Draw.Cylinder(c + vector3(0.0, 0.0, 0.01), 0.95 + math.sin(t * 1.7) * 0.05, 0.04, { d[1], d[2], d[3], 170 })
    Draw.Cylinder(c + vector3(0.0, 0.0, 0.02), 0.6, 0.06, { 0, 0, 0, 200 })
end

local function placeFx(ctx, at)
    if ctx.store.mist then Fx.Stop(ctx.store.mist) end
    ctx.store.mist = ctx:fxAt('mist', at, 0.8)
end

RegisterPower({
    id = 'ShadowWatchtower', label = 'Shadow Watchtower', dots = 8, icon = 'tower', toggle = true,
    exclusive = 'form',
    description = 'Merge with the shadow you stand in: almost indestructible, nothing but an indistinct shadow. E shifts you to another shadow.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local at = Act.GroundAt(GetEntityCoords(ped))
        ctx.store.at = at
        ctx.store.armed = GetGameTimer() + 400
        ctx.store.shifts = 0
        ctx:burst('burst', at, 1.0, 'teleport')
        SetCurrentPedWeapon(ped, GetHashKey('WEAPON_UNARMED'), true)
        ctx:mods({ alpha = cfg.alpha, invincible = true, proofs = true, freeze = true, noRagdoll = true,
                   ignored = true, notTargetable = true, noFire = true, shadeFx = 'cloud' })
        ctx:fxBone('cloud', ped, Bones.pelvis, 0.6)
        placeFx(ctx, at)
        ctx:tc(cfg.timecycle, cfg.tcStrength, 0.8)
        ctx:vignette(0.3)
        Sfx.Play('visionOn')
        ctx:on(function() Sfx.Play('visionOff') end)
        ctx:relay('start', { c = Obt.T3(at) })
        ctx:hint({ '[E] shift to another shadow', '[Backspace] re-form' })
    end,

    onTick = function(ctx)
        local cfg, st = ctx.cfg, ctx.store
        puddle(st.at, ctx:elapsed())
        DisableControlAction(0, Config.Keys.confirm, true)
        if GetGameTimer() < st.armed then return end

        if IsDisabledControlJustPressed(0, Config.Keys.cancel) or IsDisabledControlJustPressed(0, Config.Keys.cancel2) then
            return false
        end
        if IsDisabledControlJustPressed(0, Config.Keys.confirm) then
            Wait(0) -- let the press clear so it doesn't instantly confirm the picker
            local res = Targeting.Run({ mode = 'point', range = cfg.shiftRange, label = 'Shift to another shadow',
                                        text = 'Choose a shadow', previewRadius = 0.9 })
            if res and res.coords and ctx.alive then
                local to = Act.GroundAt(res.coords)
                ctx:burst('burst', st.at, 0.9)
                SetEntityCoordsNoOffset(PlayerPedId(), to.x, to.y, to.z + 0.05, false, false, false)
                ctx:burst('appear', to, 0.9, 'teleport')
                st.at = to
                st.shifts = st.shifts + 1
                placeFx(ctx, to)
                ctx:relay('move', { c = Obt.T3(to) })
            end
            st.armed = GetGameTimer() + 300
        end
    end,

    onStop = function(ctx)
        Targeting.Cancel()   -- in case the shift picker is open
        if ctx.store.at then Fx.Burst('appear', ctx.store.at, 1.0) end
    end,

    verify = function(ctx)
        if not GetPlayerInvincible(PlayerId()) then return false, 'not invulnerable' end
        local a = GetEntityAlpha(ctx.ped)
        if a > 100 then return false, 'still solid (alpha ' .. a .. ')' end
        return true, ('merged with the shadow (alpha %d, invulnerable)'):format(a)
    end,

    -- others see the shadow puddle where the caster hides
    remote = {
        start = function(r, data) r.store.c = Obt.V3(data.c) end,
        move = function(r, data) r.store.c = Obt.V3(data.c) or r.store.c end,
        tick = function(r) if r.store.c then puddle(r.store.c, r:elapsed()) end end,
    },
})
