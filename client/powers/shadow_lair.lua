-- client/powers/shadow_lair.lua
-- VFX for Shadow Lair (••••• ••).
-- Hides the caster; they are unaware of the real world.

local handles = {}
local lairActive = false

local function StopVFX()
    lairActive = false
    local ped = PlayerPedId()
    SetEntityAlpha(ped, 255, false)
    SetEntityVisible(ped, true, false)
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('ShadowLair', function(active, data)
    if active then
        lairActive = true
        local ped = PlayerPedId()
        SetEntityAlpha(ped, 0, false)   -- invisible while in lair
        -- Brief smoke puff at entry
        local c  = Config.Particles
        local sm = c.assets.darkSmoke
        local coords = data.coords or GetEntityCoords(ped)
        local h = Particles.PlayLooped(sm.asset, sm.effect,
            { x = coords.x, y = coords.y, z = coords.z }, 0.22)
        if h then handles[#handles+1] = h end
        UIBridge.SetPowerActive('ShadowLair', true)
        UIBridge.Toast('Shadow Lair: Entered the dark realm.', 'info')
    else
        StopVFX()
        UIBridge.SetPowerActive('ShadowLair', false)
        if data and data.dest then
            -- Teleport to exit shadow
            local ped = PlayerPedId()
            SetEntityCoords(ped, data.dest.x, data.dest.y, data.dest.z,
                false, false, false, true)
        end
        UIBridge.Toast('Shadow Lair: Returned.', 'info')
    end
end)

RegisterObtResultHandler('ShadowLair', function(result)
    if result.success then
        UIBridge.Toast('Shadow Lair: You pause mid-step.', 'success')
    end
end)

RegisterObtCleanup('ShadowLair', StopVFX)
