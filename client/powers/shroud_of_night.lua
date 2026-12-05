-- client/powers/shroud_of_night.lua
-- VFX for Shroud of Night (••).

local handles   = {}
local cloudCoords = nil
local cloudHandle = nil

local function StopVFX()
    for _, h in ipairs(handles) do Particles.Stop(h) end
    handles     = {}
    cloudCoords = nil
    cloudHandle = nil
end

RegisterObtEffectHandler('ShroudOfNight', function(active, data)
    if active then
        cloudCoords = data.coords
        local c   = Config.Particles
        local sm  = c.assets.darkSmoke
        -- Place multiple dark-smoke handles around the cloud perimeter
        local r   = (data.diameter or 3.0) / 2
        local cx, cy, cz = cloudCoords.x, cloudCoords.y, cloudCoords.z
        local pts = {
            {cx + r, cy,     cz},
            {cx - r, cy,     cz},
            {cx,     cy + r, cz},
            {cx,     cy - r, cz},
            {cx,     cy,     cz},
        }
        for _, pt in ipairs(pts) do
            local h = Particles.PlayLooped(sm.asset, sm.effect,
                { x = pt[1], y = pt[2], z = pt[3] }, 0.25)
            if h then handles[#handles+1] = h end
        end
        UIBridge.SetPowerActive('ShroudOfNight', true)
    else
        StopVFX()
        UIBridge.SetPowerActive('ShroudOfNight', false)
    end
end)

RegisterObtResultHandler('ShroudOfNight', function(result)
    if result.success then
        UIBridge.Toast(('Shroud of Night: %.1f m diameter.'):format(result.diameter or 3.0), 'success')
    end
end)

RegisterObtCleanup('ShroudOfNight', StopVFX)
