-- client/powers/combo_armor_of_the_abyss.lua
-- Combination: Armor of the Abyss (Obtenebration •••, Fortitude •••) – Lore of the Clans p.124-125.
-- Strands of darkness weave around you and solidify into a suit of shadow armour that protects
-- you without encumbering you. Gameplay: you take a fraction of normal damage from weapons and
-- fists for the duration; your body is encased in dark, smoking plates.
-- Visible in 5s: tentacle strands wrap your body, then a dark smoking shell clings to torso,
-- arms and legs; hits barely hurt.

local ANCHORS = { Bones.spine3, Bones.lForearm, Bones.rForearm, Bones.lCalf, Bones.rCalf, Bones.head }

RegisterPower({
    id = 'ArmorOfTheAbyss', label = 'Armor of the Abyss', dots = 3, combo = 'Fortitude •••',
    icon = 'armor', order = 103, toggle = true,
    description = 'Strands of darkness weave around you and harden into shadow armour. You take a fraction of normal damage.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        ctx:burst('appear', GetEntityCoords(ped), 0.9, 'land')
        ctx.store.weaveUntil = GetGameTimer() + 1300
        ctx.store.roots = {}
        for i = 1, #ANCHORS do
            local a = (i / #ANCHORS) * math.pi * 2
            ctx.store.roots[i] = vector3(math.cos(a) * 1.6, math.sin(a) * 1.6, -0.95)
        end
        -- the shell solidifies after the weave
        SetTimeout(900, function()
            if not ctx.alive then return end
            ctx:mods({ defense = cfg.damageTaken, meleeDefense = cfg.damageTaken, scorched = true,
                       alpha = cfg.alpha, shadeFx = 'aura' })
            for i, b in ipairs(ANCHORS) do ctx:fxBone(i == 1 and 'aura' or 'wisp', PlayerPedId(), b, i == 1 and 0.8 or 0.45) end
            Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.12)
            Sfx.Play('land')
        end)
        ctx:hint({ ('Armor of the Abyss – damage taken x%.2f'):format(cfg.damageTaken) })
    end,

    onTick = function(ctx)
        local now = GetGameTimer()
        if now > ctx.store.weaveUntil then return end
        -- the weave: strands rise from the ground and wrap onto the body
        local ped = ctx.ped
        local pos = GetEntityCoords(ped)
        local k = 1.0 - (ctx.store.weaveUntil - now) / 1300.0
        for i, b in ipairs(ANCHORS) do
            local base = pos + ctx.store.roots[i] * (1.0 - k * 0.6)
            local tip = GetPedBoneCoords(ped, b, 0.0, 0.0, 0.0)
            Draw.Tentacle(base, base + (tip - base) * math.min(1.0, k * 1.6), ctx:elapsed(), {
                seg = 10, r0 = 0.09, r1 = 0.03, sway = 0.15, phase = i, lift = 0.5 })
        end
    end,

    verify = function(ctx)
        if not Mods.Has(ctx.key) then return false, 'armour never solidified' end
        return true, ('shadow armour on (%d effects)'):format(Fx.Count(ctx.key))
    end,
})
