-- client/ui_bridge.lua
-- Thin wrappers around SendNUIMessage so power files don't repeat the same boilerplate.

UIBridge = {}

-- Open or close the main radial menu.
function UIBridge.SetMenuOpen(open, powers, characterData)
    SendNUIMessage({
        type      = 'menu',
        open      = open,
        powers    = powers,
        character = characterData,
    })
end

-- Mark a power as active/inactive in the HUD tray.
function UIBridge.SetPowerActive(powerName, active, duration)
    SendNUIMessage({
        type     = 'power_state',
        power    = powerName,
        active   = active,
        duration = duration,
    })
end

-- Show a dice-roll result panel.
function UIBridge.ShowRoll(powerName, rollData)
    SendNUIMessage({
        type  = 'dice_roll',
        power = powerName,
        roll  = rollData,
    })
end

-- Show a toast notification.
function UIBridge.Toast(message, style)
    SendNUIMessage({
        type    = 'toast',
        message = message,
        style   = style or 'info',
    })
end

-- Update the blood/WP gauge display.
function UIBridge.UpdateResources(blood, maxBlood, wp, maxWp)
    SendNUIMessage({
        type    = 'resources',
        blood   = blood,
        maxBlood = maxBlood,
        wp      = wp,
        maxWp   = maxWp,
    })
end

-- Update the active-powers tray (called each time a power activates or deactivates).
function UIBridge.UpdateTray(activePowers)
    SendNUIMessage({
        type         = 'tray_update',
        activePowers = activePowers,
    })
end

-- Push an effect signal to the UI (e.g., tendrils flourish when Arms of Abyss is active).
function UIBridge.Effect(effectName, data)
    SendNUIMessage({
        type   = 'ui_effect',
        effect = effectName,
        data   = data or {},
    })
end
