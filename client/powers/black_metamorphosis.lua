-- client/powers/black_metamorphosis.lua
-- VFX for Black Metamorphosis (••••).
-- Uses ped alpha fade + tentacle particles; never touches caster camera.

local handles        = {}
local transformThread = nil

local function StopVFX()
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles = {}
    -- Restore ped visibility
    local ped = PlayerPedId()
    SetEntityAlpha(ped, 255, false)
    SetPedComponentVariation(ped, 0, 0, 0, 2)  -- restore default torso
    UIBridge.Effect('tendrils', { active = false })
end

local function StartTransform(data)
    local ped      = PlayerPedId()
    local c        = Config.Particles
    local sm       = c.assets.darkSmoke
    local coords   = GetEntityCoords(ped)

    if data.twoTurn then
        -- Gradual 2-turn fade-out
        CreateThread(function()
            for alpha = 255, 180, -5 do
                SetEntityAlpha(ped, alpha, false)
                Wait(50)
            end
        end)
    else
        SetEntityAlpha(ped, 200, false)
    end

    -- Wisp cloud around torso (back/sides only)
    local offsets = {
        { 0.6, -0.3, 0.8 }, { -0.6, -0.3, 0.8 },
        { 0.0, -0.8, 0.6 }, {  0.0, -0.8, 1.0 },
    }
    for _, off in ipairs(offsets) do
        local h = Particles.PlayLooped(sm.asset, sm.effect,
            { x = coords.x + off[1], y = coords.y + off[2], z = coords.z + off[3] }, 0.22)
        if h then handles[#handles+1] = h end
    end

    UIBridge.SetPowerActive('BlackMetamorphosis', true, Config.Powers.BlackMetamorphosis.duration)
    UIBridge.Effect('tendrils', { active = true, count = data.tentacles and #data.tentacles or 4 })
end

RegisterObtEffectHandler('BlackMetamorphosis', function(active, data)
    local localSrc = GetPlayerServerId(PlayerId())
    -- Only the caster gets the transform VFX on their own ped
    if active then
        -- data.src tells us whose ped to modify
        if data.src == localSrc then
            StartTransform(data)
        end
    else
        if data.src == localSrc then
            StopVFX()
            UIBridge.SetPowerActive('BlackMetamorphosis', false)
        end
    end
end)

RegisterObtResultHandler('BlackMetamorphosis', function(result)
    if result.botch then
        UIBridge.Toast('Black Metamorphosis: Botch — 2 unsoakable lethal damage!', 'error')
    elseif not result.success then
        UIBridge.Toast('Black Metamorphosis: Failed (blood spent).', 'warning')
    else
        UIBridge.Toast('Black Metamorphosis: Transformation complete.', 'success')
    end
end)

RegisterObtCleanup('BlackMetamorphosis', StopVFX)
