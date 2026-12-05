-- bridge/stub.lua
-- Framework-agnostic stub bridge.
-- Every function returns a safe default so the resource runs in isolation.
-- To use a real framework, copy bridge/esx.lua, bridge/qbcore.lua, or bridge/ox_lib.lua
-- over this file (or extend it), then set Config.Bridge accordingly.
--
-- IsDuplicityVersion() == true  → running on the server
-- IsDuplicityVersion() == false → running on the client

Bridge = Bridge or {}

-- ─── Character Data ───────────────────────────────────────────────────────────

function Bridge.GetObtenebrRating(src)
    return 9  -- stub: full access to all powers
end

function Bridge.GetBloodPoints(src)
    return 20
end

function Bridge.GetMaxBloodPoints(src)
    return 20
end

-- Returns true if blood was available and has been deducted.
function Bridge.SpendBloodPoints(src, n)
    -- stub: always succeeds
    return true
end

function Bridge.AddBloodPoints(src, n)
    -- stub: no-op
end

-- Returns current, max.
function Bridge.GetWillpower(src)
    return 10, 10
end

-- Returns true if Willpower was available and has been deducted.
function Bridge.SpendWillpower(src, n)
    return true
end

-- Lower Generation number = elder (7 = elder, 13 = thin-blood).
function Bridge.GetGeneration(src)
    return 12
end

-- attr: 'Strength' | 'Dexterity' | 'Stamina' | 'Charisma' | 'Manipulation' |
--       'Appearance' | 'Perception' | 'Intelligence' | 'Wits'
function Bridge.GetAttribute(src, attr)
    return 2
end

-- ability: 'Occult' | 'Larceny' | 'Awareness' | 'Stealth' | 'Intimidation' |
--          'Melee' | 'Firearms' | 'Dodge' | 'Athletics'
function Bridge.GetAbility(src, ability)
    return 2
end

function Bridge.GetStamina(src)
    return Bridge.GetAttribute(src, 'Stamina')
end

function Bridge.GetCourage(src)
    return 3
end

function Bridge.GetPotence(src)
    return 0
end

function Bridge.GetCelerity(src)
    return 0
end

function Bridge.GetFortitude(src)
    return 0
end

function Bridge.GetCharName(src)
    if IsDuplicityVersion() then
        return GetPlayerName(src) or tostring(src)
    else
        return GetPlayerName(PlayerId()) or 'Unknown'
    end
end

-- ─── Combat & Effects ─────────────────────────────────────────────────────────

-- dmgType: 'bashing' | 'lethal' | 'aggravated'
-- unsoakable: if true, bypass soak rolls
function Bridge.ApplyDamage(src, amount, dmgType, unsoakable)
    -- stub: no-op — hook into your combat system here
    if Config.Debug then
        print(('[Obtenebration] DAMAGE stub: src=%s amount=%d type=%s unsoakable=%s'):format(
            tostring(src), amount, dmgType, tostring(unsoakable)))
    end
end

-- Fires a Courage check for `src`. Implement the roll in your framework.
function Bridge.TriggerCourageRoll(src, diff, context)
    if IsDuplicityVersion() then
        TriggerClientEvent('obtenebration:courageCheck', src, diff, context)
    end
end

-- Fires a Rötschreck check for `src`.
function Bridge.TriggerRotschreck(src, diff, context)
    if IsDuplicityVersion() then
        TriggerClientEvent('obtenebration:rotschreckCheck', src, diff, context)
    end
end

-- Hook called when Shadow Steed's Tenebrous Avatar effect should apply.
-- `hookId` = Config.Powers.ShadowSteed.tenebrousAvatarHook
function Bridge.OnTenebrousAvatarEffect(src, hookId)
    -- UNSPECIFIED IN SOURCE – implement custom steed bonuses here
end

-- Hook called when a Shadowstep botch occurs.
-- `hookId` = Config.Powers.Shadowstep.botchHook
function Bridge.OnShadowstepBotch(src, hookId)
    -- UNSPECIFIED IN SOURCE – implement "trapped between shadows" here
    if Config.Debug then
        print(('[Obtenebration] Shadowstep botch hook: %s src=%s'):format(hookId, tostring(src)))
    end
end

-- ─── Notifications ─────────────────────────────────────────────────────────────

function Bridge.Notify(src, msg, style)
    -- style: 'info' | 'success' | 'error' | 'warning'
    if IsDuplicityVersion() then
        TriggerClientEvent('obtenebration:toast', src, msg, style or 'info')
    else
        SendNUIMessage({ type = 'toast', message = msg, style = style or 'info' })
    end
end
