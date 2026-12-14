-- client/core/shade.lua
-- Persistent "shadow look" of an entity, synced through a replicated state bag key
-- `obtShade` = { a = alpha|nil, s = scorched bool, fx = 'aura'|'cloud'|'wisps'|'trail'|nil, inv = bool }.
--   * Local player: set on LocalPlayer.state (Mods does this automatically).
--   * Spawned entities (Shadow Twin): set on Entity(ent).state by the owner.
-- Every other client applies the look locally (alpha, scorched shader, bone-attached aura),
-- because alpha and shader flags are not reliably synced by the game itself.

Shade = {}

local KEY = 'obtShade'
local tracked = {}  -- bagName -> { ent, value, owner = fx owner key }

local FX_FOR = {
    aura  = { { 'aura', Bones.spine, 0.9 } },
    cloud = { { 'cloud', Bones.spine, 1.0 } },
    wisps = { { 'wisp', Bones.lHand, 0.7 }, { 'wisp', Bones.rHand, 0.7 } },
    trail = { { 'trail', nil, 1.0 } },
}

local function sameValue(a, b)
    if a == nil or b == nil then return a == b end
    return a.a == b.a and a.s == b.s and a.fx == b.fx and a.inv == b.inv
end

local function clearLook(entry)
    Fx.StopOwner(entry.owner)
    local ent = entry.ent
    if ent and DoesEntityExist(ent) then
        ResetEntityAlpha(ent)
        SetEntityRenderScorched(ent, false)
    end
end

local function applyLook(entry)
    local ent, v = entry.ent, entry.value
    if not ent or not DoesEntityExist(ent) then return end
    Fx.StopOwner(entry.owner)
    if not v then
        ResetEntityAlpha(ent)
        SetEntityRenderScorched(ent, false)
        return
    end
    if v.a and v.a < 255 then SetEntityAlpha(ent, v.a, false) else ResetEntityAlpha(ent) end
    SetEntityRenderScorched(ent, v.s == true)
    if v.fx and FX_FOR[v.fx] and not v.inv then
        for _, f in ipairs(FX_FOR[v.fx]) do
            Fx.OnBone(entry.owner, f[1], ent, f[2], f[3])
        end
    end
end

-- Resolve the entity behind a bag name ("player:12" or "entity:345"), waiting briefly for it to stream in.
local function resolve(bagName)
    for _ = 1, 30 do
        local ent
        if bagName:sub(1, 7) == 'player:' then
            local ply = GetPlayerFromStateBagName(bagName)
            if ply and ply ~= -1 then ent = GetPlayerPed(ply) end
        else
            ent = GetEntityFromStateBagName(bagName)
        end
        if ent and ent ~= 0 and DoesEntityExist(ent) then return ent end
        Wait(100)
    end
    return nil
end

AddStateBagChangeHandler(KEY, nil, function(bagName, _, value)
    -- our own ped draws its own (better) local effects; skip it
    if bagName == ('player:%d'):format(GetPlayerServerId(PlayerId())) then return end
    CreateThread(function()
        local entry = tracked[bagName]
        if entry and sameValue(entry.value, value) then return end
        local ent = resolve(bagName)
        if not ent then return end
        -- an entity we own (Shadow Twin) was already styled by the power itself
        if bagName:sub(1, 7) == 'entity:' and NetworkGetEntityOwner(ent) == PlayerId() and Shade.IsMine(ent) then return end
        if not entry then
            entry = { owner = 'shade:' .. bagName }
            tracked[bagName] = entry
        end
        entry.ent = ent
        entry.value = value
        if value == nil then
            clearLook(entry)
            tracked[bagName] = nil
        else
            applyLook(entry)
        end
    end)
end)

-- Re-apply looks when a remote ped is re-created (respawn / streaming) and drop dead entries.
CreateThread(function()
    while true do
        Wait(1000)
        for bagName, entry in pairs(tracked) do
            local ent = entry.ent
            if bagName:sub(1, 7) == 'player:' then
                local ply = GetPlayerFromStateBagName(bagName)
                local ped = (ply and ply ~= -1) and GetPlayerPed(ply) or 0
                if ped == 0 then
                    Fx.StopOwner(entry.owner)
                    tracked[bagName] = nil
                elseif ped ~= ent then
                    entry.ent = ped
                    applyLook(entry)
                end
            elseif not ent or not DoesEntityExist(ent) then
                Fx.StopOwner(entry.owner)
                tracked[bagName] = nil
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- Setters
-------------------------------------------------------------------------------
local lastSelf
---Called by Mods with the effective modifier set (or nil to clear).
function Shade.SetSelf(e)
    local v = nil
    if e and (e.alpha < 255 or e.scorched or e.shadeFx or e.invisible) then
        v = { a = e.alpha < 255 and e.alpha or nil, s = e.scorched or nil, fx = e.shadeFx or nil, inv = e.invisible or nil }
    end
    if sameValue(v, lastSelf) then return end
    lastSelf = v
    LocalPlayer.state:set(KEY, v, true)
end

local mine = {}  -- entities whose look we styled locally
function Shade.IsMine(ent) return mine[ent] == true end

---Style an entity we own and replicate the look to everyone else.
function Shade.SetEntity(ent, v)
    if not ent or not DoesEntityExist(ent) then return end
    mine[ent] = v ~= nil or nil
    if v then
        if v.a and v.a < 255 then SetEntityAlpha(ent, v.a, false) end
        SetEntityRenderScorched(ent, v.s == true)
    end
    if NetworkGetEntityIsNetworked(ent) then
        Entity(ent).state:set(KEY, v, true)
    end
end

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    for _, entry in pairs(tracked) do clearLook(entry) end
    tracked = {}
    LocalPlayer.state:set(KEY, nil, true)
end)
