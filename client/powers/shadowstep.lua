-- client/powers/shadowstep.lua
-- ••••• • Shadowstep – step through shadow to the aimed point (a quick fade, the dark closing
-- where you left and opening where you appear, a pool of pitch left at both ends). Aim at a
-- person instead and they are dragged through the shadows to stand in front of you
-- (Config.Powers.Shadowstep.pullOnPed). The only elder power in this resource.
-- Visible in 2s: black smoke at both ends and you (or they) relocate instantly.

RegisterPower({
    id = 'Shadowstep', label = 'Shadowstep', dots = 6, icon = 'step', instant = true,
    description = 'Step through the shadows to where you aim – or aim at someone to drag them to you.',
    targeting = 'aimOrPed', previewRadius = 0.7,

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local pos = GetEntityCoords(ped)
        local victim = ctx.target.ped

        if victim and cfg.pullOnPed and DoesEntityExist(victim) then
            if not Act.Eligible(victim) then
                UI.Toast('The shadows cannot take hold of them right now.', 'warn')
                ctx.store.pulled = true
                return
            end
            local to = pos + GetEntityForwardVector(ped) * 1.6
            ctx:burst('burst', GetEntityCoords(victim), 1.0, 'teleport', 1.3)
            ctx:act(victim, 'pull', { to = Obt.T3(to) })
            ctx:burst('appear', to, 0.9, nil, 1.3)
            Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.15)
            ctx.store.pulled = true
            return
        end

        local dest = Act.GroundAt(ctx.target.coords)
        if not Obt.SaneV3(dest) then
            UI.Toast('There is no shadow there to step into.', 'warn')
            return
        end
        local dir = dest - pos
        local heading = GetHeadingFromVector_2d(dir.x, dir.y)
        ctx:on(function()  -- whatever happens, never leave the screen black
            if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(cfg.fadeMs) end
        end)

        ctx:burst('burst', pos, 1.0, 'teleport', 1.4)
        DoScreenFadeOut(cfg.fadeMs)
        ctx:sleep(cfg.fadeMs)

        local ent = ped
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            if GetPedInVehicleSeat(veh, -1) == ped then
                ent = veh                          -- the driver takes the vehicle along
            else
                ClearPedTasksImmediately(ped)      -- a passenger leaves the seat first, then steps
            end
        end
        SetEntityCoordsNoOffset(ent, dest.x, dest.y, dest.z + (ent == veh and 0.5 or 0.05), false, false, false)
        SetEntityHeading(ent, heading)
        SetGameplayCamRelativeHeading(0.0)

        DoScreenFadeIn(cfg.fadeMs)
        ctx:burst('appear', dest, 1.0, nil, 1.4)
        Screen.Postfx(Config.Screen.teleportPostfx, 0)
        ctx.store.moved = #(GetEntityCoords(ped) - pos)
    end,

    verify = function(ctx)
        if ctx.store.pulled then return true, 'target pulled' end
        if (ctx.store.moved or 0) < 1.0 then return false, 'did not move' end
        return true, ('stepped %.1f m'):format(ctx.store.moved)
    end,
})
