-- client/powers/shadow_perspective.lua
-- ••••• • Shadow Perspective (Lore of the Clans p.124) – shift your senses from the shadow you
-- stand in to another shadow in your line of sight, and perceive as if you stood there. The
-- camera flies to the aimed spot and you look around freely (mouse) in a black-and-white
-- "shadow sight" grade; your body kneels, frozen and translucent. [E] or [Backspace] returns.
-- As in the book you do not feel attacks on your body (Config: returnOnDamage = false).
-- Visible in 10s: camera relocates to the aimed point, the image turns film-noir.

RegisterPower({
    id = 'ShadowPerspective', label = 'Shadow Perspective', dots = 6, icon = 'eye',
    exclusive = 'body',
    description = 'Shift your senses into a shadow you can see and perceive from there. You will not feel blows to your body. E / Backspace to return.',
    targeting = 'aim',

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        local p = ctx.target.coords + vector3(0.0, 0.0, cfg.height)
        local rot = GetGameplayCamRot(2)
        ctx.store.rot = vector3(rot.x, 0.0, rot.z)
        ctx.store.cam = ctx:cam(Targeting.CreateCam(p, ctx.store.rot, 65.0, 700))
        ctx.store.pos = p
        ctx.store.hp = GetEntityHealth(ped)
        ctx.store.armed = GetGameTimer() + 400     -- ignore the key press that confirmed the target
        ctx:mods({ freeze = true, alpha = cfg.bodyAlpha, shadeFx = 'wisps' })
        Act.Anim(ped, 'rcmcollect_paperleadinout@', 'meditiate_idle', 1, -1)
        ctx:on(function() StopAnimTask(ctx.ped, 'rcmcollect_paperleadinout@', 'meditiate_idle', 2.0) end)
        ctx:fxAt('mist', ctx.target.coords, 0.8)
        ctx:tc(cfg.timecycle, 1.0, 0.7)
        ctx:vignette(0.4)
        Sfx.Play('camIn')
        ctx:on(function() Sfx.Play('camOut') end)
        ctx:hint({ 'Mouse – look around', '[E] / [Backspace] – return to your body' })
    end,

    onTick = function(ctx)
        local st = ctx.store
        Targeting.CamControls()
        st.rot = Targeting.MouseLook(st.rot, 7.0)
        SetCamRot(st.cam, st.rot.x, 0.0, st.rot.z, 2)
        SetFocusPosAndVel(st.pos.x, st.pos.y, st.pos.z, 0.0, 0.0, 0.0)
        HideHudAndRadarThisFrame()
        if GetGameTimer() > st.armed and Targeting.ExitPressed() then return false end
        if ctx.cfg.returnOnDamage and GetEntityHealth(ctx.ped) < st.hp - 5 then
            UI.Toast('Pain drags your sight back to your body!', 'warn')
            return false
        end
    end,

    verify = function(ctx)
        if GetRenderingCam() == -1 then return false, 'scripted camera not rendering' end
        return true, 'camera projected to target point'
    end,
})
