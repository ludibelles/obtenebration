-- client/core/remote.lua
-- Visuals of OTHER players' powers. The caster's client asks the server to relay a phase
-- ('start', 'stop', or a custom one like 'move' / 'detonate'); the server forwards it only to
-- players within Config.Sync.radius. Each power module may define `remote = { start, tick, stop,
-- [phase] = fn }`; the generic 'burst' phase needs no code at all.
--
-- A remote context `r` has: r.sid (caster server id), r.id (power), r.data (start data),
-- r.key (fx owner key), r.t0, r:ped() (caster ped right now), r.store (free table).
--
-- `tick` runs every frame by default. A tick that has nothing to draw this frame (the caster is
-- not there, the effect is out of sight) returns the milliseconds until it wants to be called
-- again; when every live visual says so, the whole loop sleeps that long.
--   Remote.me   where the local player is (refreshed once per pass of the loop)
--   Remote.FAR  beyond this distance nothing of a remote power can be seen

Remote = { handlers = {}, me = vector3(0.0, 0.0, 0.0), FAR = (Config.Draw.sight or 160.0) + 20.0 }

local live = {}   -- "sid:id" -> r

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
    local ok, ret = pcall(fn, r, ...)
    if not ok then Obt.Log('error', 'remote %s.%s: %s', r.id, name, tostring(ret)) end
    return ok, ret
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

-- One thread while any remote visual is live; none at all otherwise. Each new visual (and each
-- new phase of one) starts a fresh pass at once: a loop that is asleep because nothing wanted
-- the next frame would otherwise keep the new one waiting. The older thread sees that it has
-- been replaced when it wakes, and ends.
local generation = 0
local function ensureTick()
    generation = generation + 1
    local mine = generation
    CreateThread(function()
        local scopeAt = 0
        while mine == generation and next(live) ~= nil do
            local now = GetGameTimer()
            Remote.me = GetEntityCoords(PlayerPedId())
            -- a caster who left our scope (disconnected, far away): drop their visuals
            local scope = now >= scopeAt
            if scope then scopeAt = now + 2000 end
            local wait = 500                 -- nothing wants the next frame: only expiry is watched
            for key, r in pairs(live) do
                if now > r.expires or (scope and GetPlayerFromServerId(r.sid) == -1) then
                    stopR(key)      -- (the expiry is a safety: never keep a remote visual forever)
                else
                    local h = Remote.handlers[r.id]
                    if h and h.tick then
                        local ok, ret = call(r, 'tick')
                        if not ok then
                            stopR(key)
                        elseif type(ret) ~= 'number' then
                            wait = 0
                        elseif ret < wait then
                            wait = ret
                        end
                    end
                end
            end
            Wait(wait > 0 and wait or 0)
        end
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
        Remote.me = GetEntityCoords(PlayerPedId())
        call(r, 'start', data)
        Act.Watch()                 -- holds may follow: keep the leftover sweep awake for a while
        ensureTick()
        return
    end

    if phase == 'stop' then
        stopR(key)
        return
    end

    local r = live[key]
    if r then
        call(r, phase, data)
        ensureTick()                -- something changed: show it now, not at the loop's next waking
    end
end)

function Remote.StopAll()
    for key in pairs(live) do stopR(key) end
end

function Remote.Any() return next(live) ~= nil end

function Remote.Count()
    local n = 0
    for _ in pairs(live) do n = n + 1 end
    return n
end

AddEventHandler('onResourceStop', function(res)
    if res == Obt.Resource then Remote.StopAll() end
end)
