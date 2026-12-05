-- client/powers/shadow_play.lua
-- VFX and local state for Shadow Play (•).

local handles = {}

local function StartVFX(coords)
    local c    = Config.Particles
    local wisp = c.assets.wisp
    -- Spawn subtle dark wisps around the caster (behind and to the sides, not on camera)
    local offsets = {
        vector3( 0.8,  0.0, 0.5),
        vector3(-0.8,  0.0, 0.5),
        vector3( 0.0, -1.0, 0.5),
    }
    for _, off in ipairs(offsets) do
        local h = Particles.PlayLooped(wisp.asset, wisp.effect,
            { x = coords.x + off.x, y = coords.y + off.y, z = coords.z + off.z }, 0.18)
        if h then handles[#handles+1] = h end
    end
end

local function StopVFX()
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
end

RegisterObtEffectHandler('ShadowPlay', function(active, data)
    if active then
        local coords = data.coords or GetEntityCoords(PlayerPedId())
        StartVFX(coords)
        UIBridge.SetPowerActive('ShadowPlay', true, Config.Powers.ShadowPlay.sceneDuration)
        UIBridge.Effect('tendrils', { active = false })  -- no tendrils on shadow play
    else
        StopVFX()
        UIBridge.SetPowerActive('ShadowPlay', false)
    end
end)

RegisterObtResultHandler('ShadowPlay', function(result)
    if result.toggled == 'off' then
        UIBridge.Toast('Shadow Play: Dismissed.', 'info')
        return
    end
    if result.success then
        UIBridge.Toast('Shadow Play: Active.', 'success')
    end
end)

RegisterObtCleanup('ShadowPlay', StopVFX)
