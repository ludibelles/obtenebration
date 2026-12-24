-- client/powers/tenebrous_form.lua
-- ••••• Tenebrous Form – you dissolve into a near-transparent cloud of living shadow.
-- Invulnerable to everything, faster, unarmed, unseen by the AI, and you pass straight through
-- people and cars around you (no SetEntityCollision(false) – you cannot fall through the map).
-- Visible in 10s: your body nearly vanishes inside a black smoke cloud, the screen turns dark,
-- bullets/cars/fire don't hurt you, you sprint faster.

local UNARMED = GetHashKey('WEAPON_UNARMED')

RegisterPower({
    id = 'TenebrousForm', label = 'Tenebrous Form', dots = 5, icon = 'cloud', toggle = true,
    exclusive = 'form',
    description = 'Become a cloud of living darkness: untouchable, fast, unseen. You cannot attack in this form.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        SetCurrentPedWeapon(ped, UNARMED, true)
        ctx:mods({
            alpha = cfg.alpha, invincible = true, proofs = true, noRagdoll = true,
            sprint = cfg.sprint, moveRate = cfg.moveRate, noFire = true, notTargetable = true,
            ghost = cfg.ghostRadius, ignored = cfg.everyoneIgnore, shadeFx = 'cloud',
        })
        ctx:fxBone('cloud', ped, Bones.spine, 1.0)
        ctx:fxBone('trail', ped, Bones.lFoot, 0.7)
        ctx:fxBone('trail', ped, Bones.rFoot, 0.7)
        ctx:fxBone('wisp', ped, Bones.head, 0.6)
        ctx:burst('appear', GetEntityCoords(ped), 1.2)
        ctx:tc(cfg.timecycle, 0.85, 0.8)
        ctx:vignette(0.35)
        Screen.Postfx('BeastTransition', 900)
        ctx:loopSound('heartbeat')
        ctx:hint({ 'Tenebrous Form – invulnerable, fast, cannot attack' })
        ctx:on(function()
            if DoesEntityExist(ctx.ped) then Fx.Burst('appear', GetEntityCoords(ctx.ped), 1.0) end
        end)
    end,

    onTick = function(ctx)
        -- keep weapons holstered (the player may try to draw one)
        if GetSelectedPedWeapon(ctx.ped) ~= UNARMED then
            SetCurrentPedWeapon(ctx.ped, UNARMED, true)
        end
        if IsEntityOnFire(ctx.ped) then StopEntityFire(ctx.ped) end
        return 200      -- nothing here needs every frame (what does is in client/core/mods.lua)
    end,

    verify = function(ctx)
        if not GetPlayerInvincible(PlayerId()) then return false, 'not invincible' end
        local a = GetEntityAlpha(ctx.ped)
        if a > 100 then return false, 'alpha ' .. a end
        return true, ('alpha %d, invincible, ghosting'):format(a)
    end,
})
