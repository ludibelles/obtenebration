-- client/powers/combo_armor_of_the_abyss.lua
-- Combination: Armor of the Abyss (Obtenebration •••, Fortitude •••) – Lore of the Clans p.124-125.
-- Strands of darkness weave around you and solidify into a suit of shadow armour that protects
-- you without encumbering you. Gameplay: the moment you cast it your armour bar is filled, and
-- for the duration you take 3% less damage from weapons and fists for every dot of Obtenebration
-- and every dot of Fortitude you have (Config.Dots, or your server's character data through
-- exports.obtenebration:SetDots). Obtenebration 5 + Fortitude 5 = 30% less damage.
-- Your body is encased in dark, smoking plates.
-- Visible in 5s: your armour bar fills, strands of smoke wrap your body, then a dark smoking
-- shell clings to torso, arms and legs; the hint shows your dots and the reduction.

local STRAND = { seg = 10, r0 = 0.09, r1 = 0.03, sway = 0.15, lift = 0.5 }
local ANCHORS = { Bones.spine3, Bones.lForearm, Bones.rForearm, Bones.lCalf, Bones.rCalf, Bones.head }

-- The share of damage the armour takes away, from the caster's dots. Returns reduction, obt, fort.
local function reduction(cfg)
    local obt, fort = Obt.Dots('Obtenebration'), Obt.Dots('Fortitude')
    local r = (obt + fort) * Obt.Num(cfg.reductionPerDot, 0.0, 1.0, 0.03)
    return Obt.Clamp(r, 0.0, Obt.Num(cfg.maxReduction, 0.0, 0.95, 0.75)), obt, fort
end

RegisterPower({
    id = 'ArmorOfTheAbyss', label = 'Armor of the Abyss', dots = 3, combo = 'Fortitude •••',
    icon = 'armor', order = 103, toggle = true,
    description = 'Strands of darkness weave around you and harden into shadow armour. Your armour is filled and you take 3% less damage per dot of Obtenebration and Fortitude.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local less, obt, fort = reduction(cfg)
        local taken = 1.0 - less              -- what is left of every hit
        ctx.store.taken, ctx.store.obt, ctx.store.fort = taken, obt, fort
        ctx:burst('appear', GetEntityCoords(ped), 0.9, 'land')
        -- fill the armour bar on cast (never lowers armour you already have)
        local fill = tonumber(cfg.armorFill) or 0
        if fill > 0 then
            local most = GetPlayerMaxArmour(PlayerId())
            if not most or most <= 0 then most = 100 end
            local want = math.floor(most * math.min(fill, 1.0))
            ctx.store.armourBefore = GetPedArmour(ped)
            if want > ctx.store.armourBefore then SetPedArmour(ped, want) end
            ctx.store.armourAfter = GetPedArmour(ped)
        end
        ctx.store.weaveUntil = GetGameTimer() + 1300
        ctx.store.roots = {}
        for i = 1, #ANCHORS do
            local a = (i / #ANCHORS) * math.pi * 2
            ctx.store.roots[i] = vector3(math.cos(a) * 1.6, math.sin(a) * 1.6, -0.95)
        end
        -- the shell solidifies after the weave
        SetTimeout(900, function()
            if not ctx.alive then return end
            ctx:mods({ defense = taken, meleeDefense = taken, scorched = true,
                       alpha = cfg.alpha, shadeFx = 'aura' })
            for i, b in ipairs(ANCHORS) do ctx:fxBone(i == 1 and 'aura' or 'wisp', PlayerPedId(), b, i == 1 and 0.8 or 0.45) end
            Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.12)
            Sfx.Play('land')
        end)
        ctx:hint({ ('Armor of the Abyss – %d%% less damage'):format(math.floor(less * 100 + 0.5)),
                   ('Obtenebration %d + Fortitude %d, %g%% each'):format(obt, fort, cfg.reductionPerDot * 100),
                   fill > 0 and 'Armour filled' or nil })
    end,

    onTick = function(ctx)
        local now = GetGameTimer()
        if now > ctx.store.weaveUntil then return 500 end   -- the armour has formed: nothing more to draw
        -- the weave: strands rise from the ground and wrap onto the body
        local ped = ctx.ped
        local pos = GetEntityCoords(ped)
        local k = 1.0 - (ctx.store.weaveUntil - now) / 1300.0
        for i, b in ipairs(ANCHORS) do
            local base = pos + ctx.store.roots[i] * (1.0 - k * 0.6)
            local tip = GetPedBoneCoords(ped, b, 0.0, 0.0, 0.0)
            STRAND.phase = i
            Draw.Tentacle(base, base + (tip - base) * math.min(1.0, k * 1.6), ctx:elapsed(), STRAND)
        end
    end,

    verify = function(ctx)
        if not Mods.Has(ctx.key) then return false, 'armour never solidified' end
        return true, ('shadow armour on, %d dots = damage x%.2f, armour bar %d -> %d'):format(
            (ctx.store.obt or 0) + (ctx.store.fort or 0), ctx.store.taken or 1.0,
            ctx.store.armourBefore or -1, ctx.store.armourAfter or -1)
    end,
})
