-- server/main.lua
-- Server authority: who may cast what, cooldowns, blood, validation of client data,
-- targeted relay of visuals to nearby players, and routing of damage/control actions
-- to the machine that owns the victim.
--
-- Protocol (client -> server):
--   obt:hello                          client ready; server answers with perms + blood
--   obt:req    (seq, id, payload)      request activation; answered with obt:res
--   obt:stop   (id, reason)            caster stopped a power
--   obt:relay  (id, phase, data)       ask server to forward a visual phase to nearby players
--   obt:act    (ref, action, params)   apply an action to a ped/player the caster does not own
--   obt:freed  (casterSid, tag)        a victim broke free (Arms of the Abyss)
--   obt:unhold (netId)                 "this NPC is still pinned and I no longer own it": ask its owner to let go
--   obt:dots   (obt, fort)             dev only: set my own dots (/obt_dots)
--   obt:markpos (seq, ref)             Shadow Mark: current position of the marked ped
-- (server -> client):
--   obt:res, obt:forceStop, obt:rfx, obt:act, obt:freed, obt:blood, obt:perms, obt:markpos
-- A player's dots travel in the replicated player state bag key `obtDots`.

local SEC = Config.Security

-------------------------------------------------------------------------------
-- Permissions
-------------------------------------------------------------------------------
local function IsDev(src)
    if Config.DevMode then return true end
    return IsPlayerAceAllowed(src, Config.Access.devAce)
end

local function CanUse(src, id)
    if Obt.IsDisabled(id) then return false, 'disabled' end
    if Config.DevMode or Config.Access.mode ~= 'ace' then return true end
    if IsPlayerAceAllowed(src, 'obtenebration.use') or IsPlayerAceAllowed(src, 'obtenebration.power.' .. id) then
        return true
    end
    return false, 'no_permission'
end

local function PlayerPos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    return GetEntityCoords(ped)
end

local function SendBlood(src)
    if not Config.UseBlood then return end
    local p = State.Get(src)
    TriggerClientEvent('obt:blood', src, p.blood, Config.Blood.max)
end

-------------------------------------------------------------------------------
-- Discipline dots (Armor of the Abyss scales with them)
-------------------------------------------------------------------------------
local DISCIPLINES = { 'Obtenebration', 'Fortitude' }

local function CleanDots(t)
    local out = {}
    local cap = tonumber(Config.Dots.max) or 10
    for _, name in ipairs(DISCIPLINES) do
        local v = type(t) == 'table' and (t[name] or t[name:lower()]) or nil
        out[name] = math.floor(Obt.Num(v, 0, cap, tonumber(Config.Dots[name]) or 0))
    end
    return out
end

---Set a player's dots. `dots` = { Obtenebration = n, Fortitude = n }; nil = back to Config.Dots.
local function SetDots(src, dots)
    src = tonumber(src)
    if not src or not GetPlayerName(src) then return false end
    local clean = CleanDots(dots)
    State.Get(src).dots = clean
    Player(src).state:set('obtDots', clean, true)
    return true
end

---Ask Config.Hooks.getDots (if any) for a player's dots and apply them.
local function RefreshDots(src)
    src = tonumber(src)
    if not src or not GetPlayerName(src) then return false end
    local got = Obt.Hook('getDots', src)
    return SetDots(src, type(got) == 'table' and got or State.Get(src).dots)
end

RegisterNetEvent('obt:hello', function()
    local src = source
    State.Get(src)
    TriggerClientEvent('obt:perms', src, { dev = IsDev(src), devMode = Config.DevMode })
    SendBlood(src)
    RefreshDots(src)
end)

RegisterNetEvent('obt:dots', function(obt, fort)
    local src = source
    if not IsDev(src) or not State.Rate(src, 'misc', 5) then return end
    SetDots(src, { Obtenebration = obt, Fortitude = fort })
end)

-------------------------------------------------------------------------------
-- Relay helpers (never broadcast to -1: only players near the caster)
-------------------------------------------------------------------------------
local function NearbyPlayers(src, radius)
    local out = {}
    local pos = PlayerPos(src)
    if not pos then return out end
    for _, sidStr in ipairs(GetPlayers()) do
        local sid = tonumber(sidStr)
        if sid and sid ~= src then
            local other = PlayerPos(sid)
            if other and #(other - pos) <= radius then out[#out + 1] = sid end
        end
    end
    return out
end

local function SendRelay(src, id, phase, data, a)
    for _, sid in ipairs(NearbyPlayers(src, Config.Sync.radius)) do
        -- a late arrival that never saw 'start' gets it first so the visual can be built
        if a and a.startData and not a.audience[sid] and phase ~= 'start' then
            TriggerClientEvent('obt:rfx', sid, src, id, 'start', a.startData)
            a.audience[sid] = true
        end
        TriggerClientEvent('obt:rfx', sid, src, id, phase, data)
        if a then a.audience[sid] = true end
    end
end

-------------------------------------------------------------------------------
-- Ending a power (client stop, expiry, drop, admin)
-------------------------------------------------------------------------------
local function ReleaseHolds(src, filterTag)
    local p = State.Get(src)
    for key, h in pairs(p.holds) do
        if not filterTag or (h.tag and h.tag:find(filterTag, 1, true)) then
            local ref = h.ref
            if ref.sid and GetPlayerName(ref.sid) then
                TriggerClientEvent('obt:act', ref.sid, nil, 'release', { tag = h.tag }, src)
            elseif ref.net then
                local ent = NetworkGetEntityFromNetworkId(ref.net)
                if ent and ent ~= 0 and DoesEntityExist(ent) then
                    local owner = NetworkGetEntityOwner(ent)
                    if owner and owner > 0 then
                        TriggerClientEvent('obt:act', owner, ref.net, 'release', { tag = h.tag }, src)
                    end
                end
            end
            p.holds[key] = nil
        end
    end
end

local function EndPower(src, id, reason)
    local p = State.Get(src)
    local a = p.active[id]
    if not a then return end
    p.active[id] = nil
    p.lastCast = State.Now()
    for sid in pairs(a.audience) do
        if GetPlayerName(sid) then TriggerClientEvent('obt:rfx', sid, src, id, 'stop', {}) end
    end
    -- safety: anyone this power grabbed is let go (victim clients also time out on their own)
    ReleaseHolds(src, id)
    Obt.Hook('onDeactivate', { side = 'server', source = src, id = id, reason = reason })
end

-------------------------------------------------------------------------------
-- Activation request
-------------------------------------------------------------------------------
RegisterNetEvent('obt:req', function(seq, id, payload)
    local src = source
    if type(seq) ~= 'number' then return end
    local function deny(reason, extra)
        TriggerClientEvent('obt:res', src, seq, false, { reason = reason, extra = extra })
    end

    if not Obt.ValidId(id) then return deny('unknown_power') end
    State.Note(src, 'cast ' .. id)
    local allowed, why = CanUse(src, id)
    if not allowed then return deny(why) end

    local p = State.Get(src)
    local cdLeft = State.CooldownLeft(src, id)
    if cdLeft > 0 then return deny('cooldown', math.ceil(cdLeft)) end

    local cost = Obt.BloodCost(id)
    if cost > 0 and p.blood < cost then return deny('blood', cost) end

    local pos = PlayerPos(src)
    if not pos then return deny('no_ped') end

    payload = type(payload) == 'table' and payload or {}
    local cfg   = Obt.PowerCfg(id)
    local range = (tonumber(cfg.range) or 50.0) + SEC.rangeTolerance
    local out   = {}

    -- Aim point: clamped to range instead of rejected (latency friendly).
    local c = Obt.V3(payload.coords)
    if c then
        local d = #(c - pos)
        if d > range and d > 0.001 then c = pos + (c - pos) / d * range end
        out.coords = Obt.T3(c)
    end

    -- Target: must exist and be in range.
    if type(payload.target) == 'table' then
        local t = payload.target
        if t.sid then
            local sid = tonumber(t.sid)
            if not sid or sid == src or not GetPlayerName(sid) then return deny('invalid_target') end
            local tp = PlayerPos(sid)
            if not tp or #(tp - pos) > range then return deny('out_of_range') end
            out.target = { sid = sid }
        elseif t.net then
            local net = tonumber(t.net)
            local ent = net and NetworkGetEntityFromNetworkId(net) or 0
            if not ent or ent == 0 or not DoesEntityExist(ent) then return deny('invalid_target') end
            if #(GetEntityCoords(ent) - pos) > range then return deny('out_of_range') end
            out.target = { net = net }
        elseif t.loc then
            -- a client-local (non-networked) ped: only that client can see it, nothing to verify
            out.target = { loc = true }
        end
    end

    if Obt.Hook('onActivate', { side = 'server', source = src, id = id, data = out }) == false then
        return deny('vetoed')
    end

    -- Commit.
    if cost > 0 then
        p.blood = p.blood - cost
        SendBlood(src)
    end
    local cd = Obt.Cooldown(id)
    if cd > 0 then p.cd[id] = State.Now() + cd end
    p.lastCast = State.Now()

    if p.active[id] then EndPower(src, id, 'restart') end
    local dur = tonumber(cfg.duration) or 0
    local expires
    if payload.instant then
        expires = State.Now() + 20.0            -- instant powers: short grace for their actions
    elseif dur > 0 then
        expires = State.Now() + dur + 3.0       -- client ends first; server is the safety net
    end
    p.active[id] = { since = State.Now(), expires = expires, audience = {}, startData = nil }

    TriggerClientEvent('obt:res', src, seq, true, { data = out, cd = cd, blood = p.blood })
end)

RegisterNetEvent('obt:stop', function(id, reason)
    local src = source
    if not Obt.ValidId(id) then return end
    EndPower(src, id, type(reason) == 'string' and reason:sub(1, 24) or 'client')
end)

-------------------------------------------------------------------------------
-- Visual relay
-------------------------------------------------------------------------------
RegisterNetEvent('obt:relay', function(id, phase, data)
    local src = source
    if not Obt.ValidId(id) or type(phase) ~= 'string' or #phase > 24 then return end
    if phase == 'stop' then return end                     -- stops are sent by EndPower only
    if not State.Rate(src, 'relay', SEC.relaysPerSec) then return end
    local p = State.Get(src)
    local a = p.active[id]
    if not a and not State.RecentlyCasting(src) then return end
    data = type(data) == 'table' and data or {}
    -- visuals are small: anything bulky is not one of ours and is not passed on
    local okJson, packed = pcall(json.encode, data)
    if not okJson or #packed > 2000 then return end
    if phase ~= 'targets' and phase ~= 'move' then State.Note(src, ('relay %s.%s'):format(id, phase)) end
    if a and phase == 'start' then a.startData = data end
    SendRelay(src, id, phase, data, a)
end)

-------------------------------------------------------------------------------
-- Actions on peds the caster does not own (damage, grab, pull...)
-------------------------------------------------------------------------------
local num = function(v, lo, hi, def)
    v = tonumber(v)
    if not v then return def end
    return Obt.Clamp(v, lo, hi)
end

local SANITIZE = {
    damage  = function(p) return { amt = num(p.amt, 0, SEC.maxDamage, 0), ragdoll = num(p.ragdoll, 0, 5000, 0) } end,
    blast   = function(p) return { amt = num(p.amt, 0, SEC.maxDamage, 0), force = num(p.force, 0, 40, 10), from = Obt.T3(Obt.V3(p.from)) } end,
    grab    = function(p) return { dur = num(p.dur, 0.5, SEC.maxHoldSeconds, 5), dps = num(p.dps, 0, 50, 0), tag = tostring(p.tag or ''):sub(1, 40), taps = num(p.taps, 1, 60, 12) } end,
    release = function(p) return { tag = tostring(p.tag or ''):sub(1, 40) } end,
    pull    = function(p) return { to = Obt.T3(Obt.V3(p.to)) } end,
    flee    = function(p) return { ms = num(p.ms, 500, 20000, 6000) } end,
    blind   = function(p) return { dur = num(p.dur, 0.5, 15, 2), acc = num(p.acc, 0, 100, 5) } end,
    terror  = function(p) return { dur = num(p.dur, 1, 20, 8) } end,
}

RegisterNetEvent('obt:act', function(ref, action, params)
    local src = source
    local fn = SANITIZE[action]
    if not fn or type(ref) ~= 'table' then return end
    if not State.Rate(src, 'act', SEC.actionsPerSec) then return end
    if not State.RecentlyCasting(src) then return end
    params = fn(type(params) == 'table' and params or {})
    State.Note(src, ('act %s -> %s'):format(action, ref.sid and ('player ' .. tostring(ref.sid)) or ('net ' .. tostring(ref.net))))

    local pos = PlayerPos(src)
    if not pos then return end

    -- pull destinations must be near the caster
    if action == 'pull' then
        local to = Obt.V3(params.to)
        if not to or #(to - pos) > 10.0 then return end
    end

    local targetSid, targetNet
    if ref.sid then
        targetSid = tonumber(ref.sid)
        if not targetSid or not GetPlayerName(targetSid) then return end
        local tp = PlayerPos(targetSid)
        if not tp or #(tp - pos) > SEC.maxActionRange then return end
        TriggerClientEvent('obt:act', targetSid, nil, action, params, src)
    elseif ref.net then
        targetNet = tonumber(ref.net)
        local ent = targetNet and NetworkGetEntityFromNetworkId(targetNet) or 0
        if not ent or ent == 0 or not DoesEntityExist(ent) then return end
        if #(GetEntityCoords(ent) - pos) > SEC.maxActionRange then return end
        local owner = NetworkGetEntityOwner(ent)
        if not owner or owner <= 0 then return end
        if GetPlayerPed(owner) == ent then
            targetSid = owner
            TriggerClientEvent('obt:act', owner, nil, action, params, src)
        else
            TriggerClientEvent('obt:act', owner, targetNet, action, params, src)
        end
    else
        return
    end

    -- remember holds so they are released if the caster drops or the power ends
    local p = State.Get(src)
    if action == 'grab' then
        local key = (targetSid and ('s' .. targetSid) or ('n' .. tostring(targetNet))) .. ':' .. params.tag
        p.holds[key] = { ref = targetSid and { sid = targetSid } or { net = targetNet }, tag = params.tag }
    elseif action == 'release' then
        local key = (targetSid and ('s' .. targetSid) or ('n' .. tostring(targetNet))) .. ':' .. params.tag
        p.holds[key] = nil
    end
end)

-- Shadow Mark: where is the marked ped right now? (OneSync knows positions of entities that
-- are out of the caster's scope.) Only answered while the caster has Shadow Mark active.
RegisterNetEvent('obt:markpos', function(seq, ref)
    local src = source
    if type(ref) ~= 'table' or not State.IsActive(src, 'ShadowMark') then
        return TriggerClientEvent('obt:markpos', src, seq, nil)
    end
    if not State.Rate(src, 'relay', SEC.relaysPerSec) then return end
    local ent = 0
    if ref.sid then
        local sid = tonumber(ref.sid)
        if sid and GetPlayerName(sid) then ent = GetPlayerPed(sid) end
    elseif ref.net then
        local net = tonumber(ref.net)
        ent = net and NetworkGetEntityFromNetworkId(net) or 0
    end
    if not ent or ent == 0 or not DoesEntityExist(ent) then
        return TriggerClientEvent('obt:markpos', src, seq, nil)
    end
    TriggerClientEvent('obt:markpos', src, seq, Obt.T3(GetEntityCoords(ent)))
end)

-- An NPC is still pinned, and the client that pinned it no longer owns it: pass the release on
-- to whoever owns it now. Releasing is harmless, so any client may ask (rate-limited).
RegisterNetEvent('obt:unhold', function(net)
    local src = source
    net = tonumber(net)
    if not net or not State.Rate(src, 'misc', 5) then return end
    local ent = NetworkGetEntityFromNetworkId(net)
    if not ent or ent == 0 or not DoesEntityExist(ent) then return end
    local owner = NetworkGetEntityOwner(ent)
    if not owner or owner <= 0 or GetPlayerPed(owner) == ent then return end
    TriggerClientEvent('obt:act', owner, net, 'release', { tag = '' }, src)
end)

RegisterNetEvent('obt:freed', function(casterSid, tag)
    local src = source
    casterSid = tonumber(casterSid)
    if not casterSid or not GetPlayerName(casterSid) or type(tag) ~= 'string' then return end
    local p = State.Get(casterSid)
    p.holds['s' .. src .. ':' .. tag] = nil
    TriggerClientEvent('obt:freed', casterSid, src, tag)
end)

-------------------------------------------------------------------------------
-- Lifecycle: drops, expiry, late-joiner sync, blood regen
-------------------------------------------------------------------------------
-- Crash hunting. FiveM puts the crash signature in the drop reason ("Game crashed: ..."). If a
-- player drops while a power is up, or just after using one, write down the reason, what was
-- active and the last things their client asked for: to the console and to obt_drops.log in
-- this resource's folder.
local function LogDrop(src, p, reason)
    local active = {}
    for id, a in pairs(p.active) do active[#active + 1] = ('%s (%.0fs in)'):format(id, State.Now() - a.since) end
    local recent = (State.Now() - p.lastCast) <= 30.0
    if #active == 0 and not recent then return end
    local line = ('%s | player %s dropped: %s | active: %s | last: %s'):format(
        os.date('%Y-%m-%d %H:%M:%S'), tostring(src), tostring(reason),
        #active > 0 and table.concat(active, ', ') or 'none (cast within the last 30 s)',
        #p.trail > 0 and table.concat(p.trail, ' > ') or 'nothing recorded')
    Obt.Log('warn', '%s', line)
    local old = LoadResourceFile(Obt.Resource, 'obt_drops.log') or ''
    if #old > 60000 then old = old:sub(-30000) end
    SaveResourceFile(Obt.Resource, 'obt_drops.log', old .. line .. '\n', -1)
end

AddEventHandler('playerDropped', function(reason)
    local src = source
    if not State.Exists(src) then return end
    local p = State.Get(src)
    pcall(LogDrop, src, p, reason)
    for id in pairs(p.active) do EndPower(src, id, 'dropped') end
    ReleaseHolds(src)
    State.Clear(src)
end)

CreateThread(function()
    local syncTimer = 0
    while true do
        Wait(500)
        local t = State.Now()
        syncTimer = syncTimer + 0.5
        for src, p in pairs(State.All()) do
            if not GetPlayerName(src) then
                State.Clear(src)
            else
                for id, a in pairs(p.active) do
                    if a.expires and t > a.expires then
                        TriggerClientEvent('obt:forceStop', src, id, 'expired')
                        EndPower(src, id, 'expired')
                    elseif syncTimer >= 2.0 and a.startData then
                        -- players who walked into range after the power started still get its visuals
                        for _, sid in ipairs(NearbyPlayers(src, Config.Sync.radius)) do
                            if not a.audience[sid] then
                                TriggerClientEvent('obt:rfx', sid, src, id, 'start', a.startData)
                                a.audience[sid] = true
                            end
                        end
                    end
                end
            end
        end
        if syncTimer >= 2.0 then syncTimer = 0 end
    end
end)

if Config.UseBlood then
    CreateThread(function()
        while true do
            Wait(Config.Blood.regenSeconds * 1000)
            for src, p in pairs(State.All()) do
                if p.blood < Config.Blood.max then
                    p.blood = math.min(Config.Blood.max, p.blood + Config.Blood.regenAmount)
                    SendBlood(src)
                end
            end
        end
    end)
end

-------------------------------------------------------------------------------
-- Exports (for other resources)
-------------------------------------------------------------------------------
exports('IsPowerActive', function(src, id) return State.IsActive(tonumber(src), id) end)
exports('GetActivePowers', function(src)
    local out = {}
    if State.Exists(tonumber(src)) then
        for id in pairs(State.Get(tonumber(src)).active) do out[#out + 1] = id end
    end
    return out
end)
exports('GetBlood', function(src) return State.Get(tonumber(src)).blood end)
exports('SetBlood', function(src, value)
    src = tonumber(src)
    local p = State.Get(src)
    p.blood = Obt.Clamp(math.floor(tonumber(value) or 0), 0, Config.Blood.max)
    SendBlood(src)
end)
-- Dots: exports.obtenebration:SetDots(playerId, { Obtenebration = 4, Fortitude = 2 })
exports('SetDots', SetDots)
exports('RefreshDots', function(src) return RefreshDots(tonumber(src)) end)
exports('GetDots', function(src)
    src = tonumber(src)
    return State.Exists(src) and State.Get(src).dots or CleanDots(nil)
end)
exports('StopPower', function(src, id)
    src = tonumber(src)
    TriggerClientEvent('obt:forceStop', src, id, 'external')
    EndPower(src, id, 'external')
end)

-------------------------------------------------------------------------------
-- Console / admin command: obt_admin_stop <playerId> [powerId]
-------------------------------------------------------------------------------
RegisterCommand('obt_admin_stop', function(src, args)
    if src ~= 0 and not IsDev(src) then return end
    local target = tonumber(args[1])
    if not target or not State.Exists(target) then
        print('[obtenebration] usage: obt_admin_stop <playerId> [powerId]')
        return
    end
    local p = State.Get(target)
    for id in pairs(p.active) do
        if not args[2] or args[2] == id then
            TriggerClientEvent('obt:forceStop', target, id, 'admin')
            EndPower(target, id, 'admin')
        end
    end
    print(('[obtenebration] stopped powers for %d'):format(target))
end, true)

Obt.Log('info', 'server ready (DevMode=%s, UseBlood=%s). OneSync is required for range validation.',
    tostring(Config.DevMode), tostring(Config.UseBlood))
