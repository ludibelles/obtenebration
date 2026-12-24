-- shared/util.lua
-- Small helpers shared by client and server. Everything lives under the `Obt` table.

Obt = Obt or {}
Obt.IsServer = IsDuplicityVersion()
Obt.Resource = GetCurrentResourceName()

local PREFIX = '^5[obtenebration]^7 '

---Print a log line to the console (server console or client F8).
---@param level 'info'|'warn'|'error'|'debug'
function Obt.Log(level, fmt, ...)
    local ok, msg = pcall(string.format, fmt, ...)
    if not ok then msg = tostring(fmt) end
    local tag = level == 'error' and '^1ERROR^7 ' or level == 'warn' and '^3WARN^7 ' or ''
    if level == 'debug' and not Config.DevMode then return end
    print(PREFIX .. tag .. msg)
end

---Crash hunting: one short line per step, only while tracing is on (Config.Dev.trace or
---/obt_trace). The client console is also written to FiveM's log file, so after a crash the
---last TRACE line in that file names what this resource was doing.
Obt.tracing = Config.Dev and Config.Dev.trace == true
function Obt.Trace(fmt, ...)
    if not Obt.tracing then return end
    local ok, msg = pcall(string.format, fmt, ...)
    print(PREFIX .. 'TRACE ' .. (ok and msg or tostring(fmt)))
end

---A breadcrumb: the few lines worth having in every crash log (a power starts, a power stops,
---another player's power appears). Printed while tracing AND in DevMode, so the log names what
---was running even when nobody switched tracing on before the crash.
function Obt.Crumb(fmt, ...)
    if not (Obt.tracing or Config.DevMode) then return end
    local ok, msg = pcall(string.format, fmt, ...)
    print(PREFIX .. 'TRACE ' .. (ok and msg or tostring(fmt)))
end

function Obt.Clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

function Obt.Lerp(a, b, t) return a + (b - a) * t end

---Is `v` an ordinary number (not NaN, not infinite)? Game natives that take positions, forces
---or sizes must never be handed anything else: NaN in a physics or draw call can crash the game.
function Obt.Finite(v)
    return type(v) == 'number' and v == v and v > -1e9 and v < 1e9
end

---Is `v` a vector3 made of ordinary numbers, within the game world?
function Obt.SaneV3(v)
    return v ~= nil and Obt.Finite(v.x) and Obt.Finite(v.y) and Obt.Finite(v.z)
        and math.abs(v.x) < 20000.0 and math.abs(v.y) < 20000.0 and v.z > -500.0 and v.z < 5000.0
end

---A number from untrusted data (network, config), clamped. `def` when it is not a number.
function Obt.Num(v, lo, hi, def)
    v = tonumber(v)
    if not v or v ~= v then return def end
    return Obt.Clamp(v, lo, hi)
end

---Smooth 0..1 easing.
function Obt.Smooth(t)
    t = Obt.Clamp(t, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
end

---Convert {x,y,z} or vector3 to vector3 (nil-safe).
function Obt.V3(t)
    if t == nil then return nil end
    if type(t) == 'vector3' then return t end
    if type(t) == 'table' and tonumber(t.x) and tonumber(t.y) and tonumber(t.z) then
        local x, y, z = tonumber(t.x) + 0.0, tonumber(t.y) + 0.0, tonumber(t.z) + 0.0
        -- numbers from the network: never let NaN or an absurd position through
        if x ~= x or y ~= y or z ~= z or math.abs(x) > 20000.0 or math.abs(y) > 20000.0 or math.abs(z) > 20000.0 then
            return nil
        end
        return vector3(x, y, z)
    end
    return nil
end

---vector3 -> plain table (safe to send over the network).
function Obt.T3(v)
    if not v then return nil end
    return { x = v.x + 0.0, y = v.y + 0.0, z = v.z + 0.0 }
end

---Is this power id disabled in config?
function Obt.IsDisabled(id)
    return Config.DisabledPowers and Config.DisabledPowers[id] == true
end

local cfgCache = {}
---Merged config for a power (Config.PowerDefaults filled in for missing keys).
function Obt.PowerCfg(id)
    local c = cfgCache[id]
    if c then return c end
    c = setmetatable({}, { __index = function(_, k)
        local p = Config.Powers[id]
        if p and p[k] ~= nil then return p[k] end
        return Config.PowerDefaults[k]
    end })
    cfgCache[id] = c
    return c
end

---Effective cooldown (0 in DevMode).
function Obt.Cooldown(id)
    if Config.DevMode then return 0 end
    return tonumber(Obt.PowerCfg(id).cooldown) or 0
end

---Effective blood cost (0 when the meter is off or in DevMode).
function Obt.BloodCost(id)
    if not Config.UseBlood or Config.DevMode then return 0 end
    return math.max(0, math.floor(tonumber(Obt.PowerCfg(id).blood) or 0))
end

---Valid power id format (alphanumerics/underscore, bounded length).
function Obt.ValidId(id)
    return type(id) == 'string' and #id <= 48 and id:match('^[%w_]+$') ~= nil
end

---Call an optional integration hook safely. Returns the hook's return value.
function Obt.Hook(name, info)
    local fn = Config.Hooks and Config.Hooks[name]
    if type(fn) ~= 'function' then return nil end
    local ok, ret = pcall(fn, info)
    if not ok then
        Obt.Log('error', 'hook %s failed: %s', name, tostring(ret))
        return nil
    end
    return ret
end

---A player's dots in a discipline ('Obtenebration', 'Fortitude').
---Client: your own dots (set by the server through the `obtDots` state bag, else Config.Dots).
function Obt.Dots(name)
    local cap = tonumber(Config.Dots.max) or 10
    local own = (not Obt.IsServer) and LocalPlayer and LocalPlayer.state and LocalPlayer.state.obtDots or nil
    local v = type(own) == 'table' and own[name] or nil
    return math.floor(Obt.Num(v, 0, cap, Obt.Num(Config.Dots[name], 0, cap, 0)))
end
