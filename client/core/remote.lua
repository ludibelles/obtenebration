-- client/core/remote.lua
-- Visuals of OTHER players' powers. The caster's client asks the server to relay a phase
-- ('start', 'stop', or a custom one like 'move' / 'detonate'); the server forwards it only to
-- players within Config.Sync.radius. Each power module may define `remote = { start, tick, stop,
-- [phase] = fn }`; the generic 'burst' phase needs no code at all.
--
-- A remote context `r` has: r.sid (caster server id), r.id (power), r.data (start data),
-- r.key (fx owner key), r.t0, r:ped() (caster ped right now), r.store (free table).

Remote = { handlers = {} }

local live = {}   -- "sid:id" -> r
local tickThread = false

local RMeta = {}
RMeta.__index = RMeta
function RMeta:ped()
    local ply = GetPlayerFromServerId(self.sid)
    if ply == -1 then return 0 end
    return GetPlayerPed(ply)
end
function RMeta:elapsed() return (GetGameTimer() - self.t0) / 1000.0 end

function Remote.Register(id, handlers)
    Remote.handlers[id] = handlers
end

local function call(r, name, ...)
    local h = Remote.handlers[r.id]
    local fn = h and h[name]
    if not fn then return true end
    local ok, err = pcall(fn, r, ...)
    if not ok then Obt.Log('error', 'remote %s.%s: %s', r.id, name, tostring(err)) end
    return ok
end

local function stopR(key)
    local r = live[key]
    if not r then return end
    live[key] = nil
    call(r, 'stop')
    Fx.StopOwner(r.key)
    Screen.ReleaseOwner(r.key)
    Sfx.StopOwner(r.key)
end

local function ensureTick()
    if tickThread then return end
    tickThread = true
    CreateThread(function()
        while next(live) ~= nil do
            local now = GetGameTimer()
            for key, r in pairs(live) do
                if now > r.expires then
                    stopR(key)      -- safety: never keep a remote visual forever
                elseif Remote.handlers[r.id] and Remote.handlers[r.id].tick then
                    if not call(r, 'tick') then stopR(key) end
                end
            end
            Wait(0)
        end
        tickThread = false
    end)
end

RegisterNetEvent('obt:rfx', function(sid, id, phase, data)
    if type(sid) ~= 'number' or type(id) ~= 'string' or type(phase) ~= 'string' then return end
    data = type(data) == 'table' and data or {}
    local key = sid .. ':' .. id

    if phase == 'burst' then
        -- generic one-shot effect: { slot, c = {x,y,z}, s = scale, snd = sound key, pool = size }
        local c = Obt.V3(data.c)
        if c and type(data.slot) == 'string' then
            Fx.Burst(data.slot, c, Obt.Clamp(tonumber(data.s) or 1.0, 0.05, 4.0))
            if type(data.snd) == 'string' then Sfx.AtCoord(data.snd, c) end
            if tonumber(data.pool) then Draw.Pool(c, Obt.Clamp(tonumber(data.pool), 0.3, 4.0), 25) end
        end
        return
    end

    if phase == 'start' then
        if live[key] then stopR(key) end
        Obt.Crumb('remote start %s from player %d', id, sid)
        local life = Obt.Num(data.life, 1, 3600, 120)
        local r = setmetatable({
            sid = sid, id = id, data = data, key = 'remote:' .. key, t0 = GetGameTimer(),
            expires = GetGameTimer() + math.floor(life * 1000) + 5000, store = {},
        }, RMeta)
        live[key] = r
        call(r, 'start', data)
        ensureTick()
        return
    end

    if phase == 'stop' then
        stopR(key)
        return
    end

    local r = live[key]
    if r then call(r, phase, data) end
end)

-- If a caster leaves our scope (disconnect / far away), drop their visuals.
CreateThread(function()
    while true do
        Wait(2000)
        for key, r in pairs(live) do
            if GetPlayerFromServerId(r.sid) == -1 then stopR(key) end
        end
    end
end)

function Remote.StopAll()
    for key in pairs(live) do stopR(key) end
end

function Remote.Count()
    local n = 0
    for _ in pairs(live) do n = n + 1 end
    return n
end

AddEventHandler('onResourceStop', function(res)
    if res == Obt.Resource then Remote.StopAll() end
end)
