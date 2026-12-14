-- client/powers/shadow_lair.lua
-- ••••• •• Shadow Lair (Lore of the Clans p.124) – an advancement of Shadowstep that pauses you
-- mid-step in a dark realm outside existence. Nothing can see you there – and you cannot see
-- anything outside the void either. Mark where you will emerge (like Shadowstep), then:
--   [E] emerge from the marked shadow · [Backspace] return to the shadow you entered.
-- When the duration ends you return to where you entered (the book: no roll needed for that).
-- Visible in 5s: smoke burst, your body is gone, the screen becomes a drifting black void;
-- E puts you at the marked spot.

local function emerge(ctx, at)
    if ctx.store.emerged then return end
    ctx.store.emerged = true
    local ped = PlayerPedId()
    at = Act.GroundAt(at)
    SetEntityCoordsNoOffset(ped, at.x, at.y, at.z + 0.05, false, false, false)
    Fx.Burst('appear', at, 1.1)
    Sfx.AtCoord('teleport', at)
    TriggerServerEvent('obt:relay', ctx.id, 'burst', { slot = 'appear', c = Obt.T3(at), s = 1.1 })
    Screen.Postfx(Config.Screen.teleportPostfx, 0)
end

RegisterPower({
    id = 'ShadowLair', label = 'Shadow Lair', dots = 7, icon = 'lair',
    exclusive = 'body',
    description = 'Pause mid-Shadowstep in a realm outside existence: unseen and unseeing. E emerges at the marked shadow, Backspace where you entered.',
    targeting = 'aim', previewRadius = 0.7,

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local entry = Act.GroundAt(GetEntityCoords(ped))
        ctx.store.entry = entry
        ctx.store.exit = ctx.target.coords or entry
        ctx.store.armed = GetGameTimer() + 400
        ctx:burst('burst', entry, 1.2, 'teleport')
        ctx:mods({ invisible = true, invincible = true, proofs = true, freeze = true, noCollision = true,
                   ignored = true, notTargetable = true, noFire = true })
        ctx:tc(cfg.timecycle, 1.0, 0.4)
        UI.Void(true)
        Sfx.Cue('drone_on')
        ctx:on(function()
            UI.Void(false)
            Sfx.Cue('drone_off')
        end)
        ctx:hint({ '[E] emerge at the marked shadow', '[Backspace] return where you entered' })
        -- whatever ends the power (expiry, death, toggle, resource stop): back to the entry shadow
        ctx:on(function() emerge(ctx, ctx.store.entry) end)
    end,

    onTick = function(ctx)
        local st = ctx.store
        Targeting.CamControls()
        HideHudAndRadarThisFrame()
        if GetGameTimer() < st.armed then return end
        local K = Config.Keys
        if IsDisabledControlJustPressed(0, K.confirm) or IsDisabledControlJustPressed(0, K.confirm2) then
            emerge(ctx, st.exit)
            return false
        end
        if IsDisabledControlJustPressed(0, K.cancel) or IsDisabledControlJustPressed(0, K.cancel2) then
            emerge(ctx, st.entry)
            return false
        end
    end,

    verify = function(ctx)
        if IsEntityVisible(ctx.ped) then return false, 'body still visible' end
        return true, 'body withdrawn into the void'
    end,
})
