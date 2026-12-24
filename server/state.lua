-- server/state.lua
-- Per-player bookkeeping: active powers, cooldowns, blood, rate limits, held victims.
-- Everything is in memory and is wiped when the player drops or the resource restarts.

State = {}

local players = {}   -- [src] = PlayerState

local function now() return GetGameTimer() / 1000.0 end
State.Now = now

---@return table
function State.Get(src)
    local p = players[src]
    if not p then
        p = {
            active   = {},   -- [id] = { since, expires|nil, audience = {[sid]=true}, startData }
            cd       = {},   -- [id] = time when ready again
            blood    = Config.Blood.start,
            lastCast = -1e9, -- last activation/stop time (actions are accepted for a grace period after)
            holds    = {},   -- [key] = { ref = {sid|net}, tag } victims frozen/grabbed by this player
            rate     = { act = { t = 0, n = 0 }, relay = { t = 0, n = 0 }, misc = { t = 0, n = 0 } },
            trail    = {},   -- the last few things this player's client asked for (drop / crash log)
        }
        players[src] = p
    end
    return p
end

function State.Exists(src) return players[src] ~= nil end
function State.All() return players end
function State.Clear(src) players[src] = nil end

---Simple fixed-window rate limiter. Returns true if allowed.
function State.Rate(src, kind, perSecond)
    local r = State.Get(src).rate[kind]
    local t = now()
    if t - r.t >= 1.0 then r.t = t; r.n = 0 end
    r.n = r.n + 1
    return r.n <= perSecond
end

function State.IsActive(src, id)
    local p = players[src]
    return p ~= nil and p.active[id] ~= nil
end

function State.CooldownLeft(src, id)
    local p = players[src]
    if not p or not p.cd[id] then return 0 end
    return math.max(0, p.cd[id] - now())
end

---Has this player cast something recently enough to be allowed to send actions?
function State.RecentlyCasting(src)
    local p = players[src]
    if not p then return false end
    if next(p.active) then return true end
    return (now() - p.lastCast) <= Config.Security.recentCastGrace
end

---Remember what a player's client just asked for. Kept short; printed if they drop.
function State.Note(src, what)
    local p = players[src]
    if not p then return end
    local t = p.trail
    t[#t + 1] = ('%.1f %s'):format(now(), what)
    if #t > 12 then table.remove(t, 1) end
end
