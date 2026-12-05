-- bridge/qbcore.lua  (EXAMPLE – copy over bridge/stub.lua to activate)
-- Requires QBCore. Tested against QBCore Framework.

Bridge = Bridge or {}

local QBCore = nil

if IsDuplicityVersion() then
    QBCore = exports['qb-core']:GetCoreObject()
else
    QBCore = exports['qb-core']:GetCoreObject()
end

local function GetPlayer(src)
    if IsDuplicityVersion() then
        return QBCore.Functions.GetPlayer(src)
    end
    return nil
end

function Bridge.GetObtenebrRating(src)
    local p = GetPlayer(src)
    return p and p.PlayerData.metadata['obtenebration'] or 0
end

function Bridge.GetBloodPoints(src)
    local p = GetPlayer(src)
    return p and p.PlayerData.metadata['blood'] or 0
end

function Bridge.GetMaxBloodPoints(src)
    local p = GetPlayer(src)
    return p and p.PlayerData.metadata['bloodMax'] or 10
end

function Bridge.SpendBloodPoints(src, n)
    local p = GetPlayer(src)
    if not p then return false end
    local cur = p.PlayerData.metadata['blood'] or 0
    if cur < n then return false end
    p.Functions.SetMetaData('blood', cur - n)
    return true
end

function Bridge.AddBloodPoints(src, n)
    local p = GetPlayer(src)
    if not p then return end
    local cur  = p.PlayerData.metadata['blood'] or 0
    local max_ = p.PlayerData.metadata['bloodMax'] or 10
    p.Functions.SetMetaData('blood', math.min(max_, cur + n))
end

function Bridge.GetWillpower(src)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['willpower'] or 0) or 0,
           p and (p.PlayerData.metadata['willpowerMax'] or 10) or 10
end

function Bridge.SpendWillpower(src, n)
    local p = GetPlayer(src)
    if not p then return false end
    local cur = p.PlayerData.metadata['willpower'] or 0
    if cur < n then return false end
    p.Functions.SetMetaData('willpower', cur - n)
    return true
end

function Bridge.GetGeneration(src)
    local p = GetPlayer(src)
    return p and p.PlayerData.metadata['generation'] or 13
end

function Bridge.GetAttribute(src, attr)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['attr_' .. attr:lower()] or 1) or 1
end

function Bridge.GetAbility(src, ability)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['abil_' .. ability:lower()] or 0) or 0
end

function Bridge.GetStamina(src)   return Bridge.GetAttribute(src, 'Stamina')   end
function Bridge.GetCourage(src)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['virtue_courage'] or 2) or 2
end
function Bridge.GetPotence(src)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['potence'] or 0) or 0
end
function Bridge.GetCelerity(src)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['celerity'] or 0) or 0
end
function Bridge.GetFortitude(src)
    local p = GetPlayer(src)
    return p and (p.PlayerData.metadata['fortitude'] or 0) or 0
end
function Bridge.GetCharName(src)
    local p = GetPlayer(src)
    return p and p.PlayerData.charinfo.firstname .. ' ' .. p.PlayerData.charinfo.lastname or tostring(src)
end

function Bridge.ApplyDamage(src, amount, dmgType, unsoakable)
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
