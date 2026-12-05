-- client/powers/shadow_perspective.lua
-- VFX and camera logic for Shadow Perspective (••••• •).
-- Shifts a spectator cam to target coords; does NOT damage/impair caster.

local specCam   = nil
local handles   = {}

local function StopVFX()
    if specCam then
        RenderScriptCams(false, true, 500, true, false)
        DestroyCam(specCam, false)
        specCam = nil
    end
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('ShadowPerspective', function(active, data)
    if active then
        local tc = data.targetCoords
        if not tc then return end

        -- Create a fixed spectator cam at the target shadow
        specCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        SetCamCoord(specCam, tc.x, tc.y, tc.z)
        SetCamActive(specCam, true)
        RenderScriptCams(true, true, 500, true, false)

        UIBridge.SetPowerActive('ShadowPerspective', true)
        if data.allSenses then
            UIBridge.Toast('Shadow Perspective: All senses shifted. You cannot feel attacks on your body.', 'warning')
        else
            UIBridge.Toast(('Shadow Perspective: %d sense(s) shifted.'):format(data.senses or 1), 'info')
        end
    else
        StopVFX()
        UIBridge.SetPowerActive('ShadowPerspective', false)
    end
end)

RegisterObtResultHandler('ShadowPerspective', function(result)
    if not result.success then
        UIBridge.Toast('Shadow Perspective: No shadow there, blood spent.', 'warning')
    end
end)

RegisterObtCleanup('ShadowPerspective', StopVFX)
