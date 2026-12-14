-- client/powers/shadow_twin.lua
-- ••••• •• Shadow Twin – a translucent, charred clone of you steps out of your shadow. It
-- follows you, attacks whatever you aim at (free-aim at a ped), and defends you. If it dies, the
-- backlash hurts you.
-- Visible in 10s: a dark copy of you appears beside you with a black aura and follows you;
-- aim at the /obt_tp dummy and the twin charges it.

RegisterPower({
    id = 'ShadowTwin', label = 'Shadow Twin', dots = 7, icon = 'twin', toggle = true,
    description = 'A living shadow-copy of you fights at your side. Aim at someone to send it after them.',
    targeting = 'none',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local at = GetOffsetFromEntityInWorldCoords(ped, 1.3, -0.6, 0.0)
        ctx:burst('burst', at, 1.0)
        local twin = ClonePed(ped, true, false, true)
        if not twin or twin == 0 or not DoesEntityExist(twin) then error('ClonePed failed') end
        ctx:entity(twin)
        ctx.store.twin = twin
        SetEntityCoords(twin, at.x, at.y, at.z - 0.95, false, false, false, false)
        SetEntityHeading(twin, GetEntityHeading(ped))

        SetEntityMaxHealth(twin, 100 + cfg.health)
        SetEntityHealth(twin, 100 + cfg.health)
        SetPedRelationshipGroupHash(twin, GetPedRelationshipGroupHash(ped))
        SetPedAsGroupMember(twin, GetPlayerGroup(PlayerId()))
        SetPedNeverLeavesGroup(twin, true)
        local w = GetHashKey(cfg.weapon)
        GiveWeaponToPed(twin, w, 1, false, true)
        SetPedAccuracy(twin, cfg.accuracy)
        SetPedCombatAbility(twin, 2)
        SetPedCombatAttributes(twin, 46, true)   -- always fight
        SetPedCombatAttributes(twin, 5, true)    -- fight armed peds when unarmed
        SetPedFleeAttributes(twin, 0, false)
        SetPedDropsWeaponsWhenDead(twin, false)
        SetPedKeepTask(twin, true)

        Shade.SetEntity(twin, { a = cfg.alpha, s = true, fx = 'aura' })
        ctx:fxBone('aura', twin, Bones.spine, 0.8)
        ctx:fxBone('wisp', twin, Bones.lHand, 0.5)
        ctx:fxBone('wisp', twin, Bones.rHand, 0.5)
        ctx:on(function()
            if DoesEntityExist(ctx.store.twin) then
                Fx.Burst('burst', GetEntityCoords(ctx.store.twin), 1.0)
                Shade.SetEntity(ctx.store.twin, nil)
            end
        end)
        ctx.store.next = 0
        ctx.store.mode = nil
        ctx:hint({ 'Free-aim at a ped – your twin attacks it' })
    end,

    onTick = function(ctx)
        local cfg, st, ped = ctx.cfg, ctx.store, ctx.ped
        local twin = st.twin
        if not DoesEntityExist(twin) then return false end
        if IsPedDeadOrDying(twin, true) then
            ApplyDamageToPed(ped, cfg.backlash, false)
            Screen.Flash('#200010', 500)
            Screen.Shake('MEDIUM_EXPLOSION_SHAKE', 0.4)
            Sfx.Play('impact')
            UI.Toast('Your Shadow Twin was destroyed – the backlash tears at you.', 'error')
            return false
        end

        local now = GetGameTimer()
        if now < st.next then return end
        st.next = now + 400

        local tpos, ppos = GetEntityCoords(twin), GetEntityCoords(ped)
        if #(tpos - ppos) > cfg.leash then
            local at = GetOffsetFromEntityInWorldCoords(ped, 1.3, -0.8, 0.0)
            Fx.Burst('burst', tpos, 0.8)
            SetEntityCoords(twin, at.x, at.y, at.z - 0.95, false, false, false, false)
            Fx.Burst('appear', at, 0.8)
            st.mode = nil
        end

        local aiming, ent = GetEntityPlayerIsFreeAimingAt(PlayerId())
        if aiming and ent and ent ~= 0 and ent ~= twin and IsEntityAPed(ent) and not IsPedDeadOrDying(ent, true) then
            if st.mode ~= ent then
                st.mode = ent
                ClearPedTasks(twin)
                TaskCombatPed(twin, ent, 0, 16)
                Sfx.OnEntity('lash', twin)
                st.attacked = true
            end
        elseif st.mode and (type(st.mode) ~= 'number' or not DoesEntityExist(st.mode) or IsPedDeadOrDying(st.mode, true)) then
            st.mode = nil
        end
        if not st.mode and not IsPedInCombat(twin, 0) then
            if st.following ~= true or #(tpos - ppos) > 6.0 then
                st.following = true
                TaskFollowToOffsetOfEntity(twin, ped, 1.3, -0.8, 0.0, 3.0, -1, 1.5, true)
            end
        else
            st.following = false
        end
    end,

    verify = function(ctx)
        if not ctx.store.twin or not DoesEntityExist(ctx.store.twin) then return false, 'no twin' end
        return true, 'twin spawned and following'
    end,
})
