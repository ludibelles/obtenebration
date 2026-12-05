-- bridge/esx.lua  (EXAMPLE – copy over bridge/stub.lua to activate)
-- Requires ESX (es_extended). Tested against ESX Legacy.

Bridge = Bridge or {}

local ESX = nil

if IsDuplicityVersion() then
    TriggerEvent('esx:getSharedObject', function(obj) ESX = obj end)
else
    ESX = exports['es_extended']:getSharedObject()
end

-- ─── Helpers ──────────────────────────────────────────────────────────────────

local function GetXPlayer(src)
    if IsDuplicityVersion() then
        return ESX.GetPlayerFromId(src)
    end
    return nil
end

-- ─── Character Data ───────────────────────────────────────────────────────────
-- NOTE: ESX does not have native VtM attributes.
-- Store them in xPlayer metadata set by your VtM character system.

function Bridge.GetObtenebrRating(src)
    local xp = GetXPlayer(src)
    if not xp then return 0 end
    return xp.getMeta('obtenebration') or 0
end

function Bridge.GetBloodPoints(src)
    local xp = GetXPlayer(src)
    if not xp then return 0 end
    return xp.getMeta('blood') or 0
end

function Bridge.GetMaxBloodPoints(src)
    local xp = GetXPlayer(src)
    if not xp then return 10 end
    return xp.getMeta('bloodMax') or 10
end

function Bridge.SpendBloodPoints(src, n)
    local xp = GetXPlayer(src)
    if not xp then return false end
    local cur = xp.getMeta('blood') or 0
    if cur < n then return false end
    xp.setMeta('blood', cur - n)
    return true
end

function Bridge.AddBloodPoints(src, n)
    local xp = GetXPlayer(src)
    if not xp then return end
    local cur  = xp.getMeta('blood') or 0
    local max_ = xp.getMeta('bloodMax') or 10
    xp.setMeta('blood', math.min(max_, cur + n))
end

function Bridge.GetWillpower(src)
    local xp = GetXPlayer(src)
    if not xp then return 0, 10 end
    return xp.getMeta('willpower') or 0, xp.getMeta('willpowerMax') or 10
end

function Bridge.SpendWillpower(src, n)
    local xp = GetXPlayer(src)
    if not xp then return false end
    local cur = xp.getMeta('willpower') or 0
    if cur < n then return false end
    xp.setMeta('willpower', cur - n)
    return true
end

function Bridge.GetGeneration(src)
    local xp = GetXPlayer(src)
    if not xp then return 13 end
    return xp.getMeta('generation') or 13
end

function Bridge.GetAttribute(src, attr)
    local xp = GetXPlayer(src)
    if not xp then return 1 end
    return xp.getMeta('attr_' .. attr:lower()) or 1
end

function Bridge.GetAbility(src, ability)
    local xp = GetXPlayer(src)
    if not xp then return 0 end
    return xp.getMeta('abil_' .. ability:lower()) or 0
end

function Bridge.GetStamina(src)   return Bridge.GetAttribute(src, 'Stamina')   end
function Bridge.GetCourage(src)
    local xp = GetXPlayer(src)
    return xp and (xp.getMeta('virtue_courage') or 2) or 2
end
function Bridge.GetPotence(src)
    local xp = GetXPlayer(src)
    return xp and (xp.getMeta('potence') or 0) or 0
end
function Bridge.GetCelerity(src)
    local xp = GetXPlayer(src)
    return xp and (xp.getMeta('celerity') or 0) or 0
end
function Bridge.GetFortitude(src)
    local xp = GetXPlayer(src)
    return xp and (xp.getMeta('fortitude') or 0) or 0
end
function Bridge.GetCharName(src)
    local xp = GetXPlayer(src)
    return xp and xp.getName() or tostring(src)
end

function Bridge.ApplyDamage(src, amount, dmgType, unsoakable)
    -- Hook into your ESX health/damage system
    TriggerEvent('vtm:applyDamage', src, amount, dmgType, unsoakable)
end

function Bridge.TriggerCourageRoll(src, diff, context)
    TriggerClientEvent('obtenebration:courageCheck', src, diff, context)
end

function Bridge.TriggerRotschreck(src, diff, context)
    TriggerClientEvent('obtenebration:rotschreckCheck', src, diff, context)
end

function Bridge.OnTenebrousAvatarEffect(src, hookId) end
function Bridge.OnShadowstepBotch(src, hookId) end

function Bridge.Notify(src, msg, style)
    if IsDuplicityVersion() then
        TriggerClientEvent('obtenebration:toast', src, msg, style or 'info')
    else
        SendNUIMessage({ type = 'toast', message = msg, style = style or 'info' })
    end
end
