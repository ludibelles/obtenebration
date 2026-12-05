-- bridge/ox_lib.lua  (EXAMPLE – copy over bridge/stub.lua to activate)
-- Requires ox_lib. Metadata stored via lib.callback or ox_core player object.
-- Adapt GetPlayer to whichever core you use alongside ox_lib.

Bridge = Bridge or {}

-- Minimal passthrough – same pattern as stub but reads from ox_lib statebag metadata.
-- Statebag keys follow the convention: 'vtm:<field>'

local function GetMeta(src, key, default)
    if IsDuplicityVersion() then
        local bag = Player(src).state
        return bag['vtm:' .. key] or default
    else
        local bag = LocalPlayer.state
        return bag['vtm:' .. key] or default
    end
end

local function SetMeta(src, key, value)
    if IsDuplicityVersion() then
        Player(src).state:set('vtm:' .. key, value, true)
    end
end

function Bridge.GetObtenebrRating(src) return GetMeta(src, 'obtenebration', 0) end
function Bridge.GetBloodPoints(src)    return GetMeta(src, 'blood', 0)         end
function Bridge.GetMaxBloodPoints(src) return GetMeta(src, 'bloodMax', 10)     end

function Bridge.SpendBloodPoints(src, n)
    local cur = Bridge.GetBloodPoints(src)
    if cur < n then return false end
    SetMeta(src, 'blood', cur - n)
    return true
end

function Bridge.AddBloodPoints(src, n)
    local cur  = Bridge.GetBloodPoints(src)
    local max_ = Bridge.GetMaxBloodPoints(src)
    SetMeta(src, 'blood', math.min(max_, cur + n))
end

function Bridge.GetWillpower(src)
    return GetMeta(src, 'willpower', 0), GetMeta(src, 'willpowerMax', 10)
end

function Bridge.SpendWillpower(src, n)
    local cur = Bridge.GetWillpower(src)
    if cur < n then return false end
    SetMeta(src, 'willpower', cur - n)
    return true
end

function Bridge.GetGeneration(src)         return GetMeta(src, 'generation', 13)             end
function Bridge.GetAttribute(src, attr)    return GetMeta(src, 'attr_' .. attr:lower(), 1)   end
function Bridge.GetAbility(src, ability)   return GetMeta(src, 'abil_' .. ability:lower(), 0) end
function Bridge.GetStamina(src)            return Bridge.GetAttribute(src, 'Stamina')         end
function Bridge.GetCourage(src)            return GetMeta(src, 'virtue_courage', 2)           end
function Bridge.GetPotence(src)            return GetMeta(src, 'potence', 0)                  end
function Bridge.GetCelerity(src)           return GetMeta(src, 'celerity', 0)                 end
function Bridge.GetFortitude(src)          return GetMeta(src, 'fortitude', 0)                end

function Bridge.GetCharName(src)
    if IsDuplicityVersion() then
        return GetPlayerName(src) or tostring(src)
    else
        return GetPlayerName(PlayerId()) or 'Unknown'
    end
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
