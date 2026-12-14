-- client/core/fx.lua
-- Particle manager.
--   * Effects are requested by SLOT name (Config.FX.slots). Each slot is a chain of
--     asset/effect candidates; the first one that loads AND starts is cached.
--   * Looped effects are attached to entity bones so they follow the ped/vehicle.
--   * Every handle belongs to an OWNER (a power context key) and is cleaned up with it.
--   * If a whole chain fails, a DrawMarker fallback keeps the effect visible.

Fx = {}

local CFG      = Config.FX
local resolved = {}   -- slot -> index of working candidate, or false (all failed)
local bad      = {}   -- "asset/effect" -> true (failed during resolution)
local assets   = {}   -- asset -> true (loaded) | false (timed out)
local owners   = {}   -- owner -> { hobj, ... }
local looped   = 0    -- live looped handle count
local fallbacks = {}  -- list of fallback draw objects
local capWarned = false

local function k(c) return c[1] .. '/' .. c[2] end

---Load a ptfx asset (yields). Returns true when loaded.
function Fx.LoadAsset(asset)
    if HasNamedPtfxAssetLoaded(asset) then
        assets[asset] = true
        return true
    end
    if assets[asset] == false then return false end
    RequestNamedPtfxAsset(asset)
    local deadline = GetGameTimer() + (CFG.loadTimeout or 1500)
    while not HasNamedPtfxAssetLoaded(asset) do
        if GetGameTimer() > deadline then
            assets[asset] = false
            Obt.Log('warn', 'ptfx asset "%s" did not load (build too old?)', asset)
            return false
        end
        Wait(0)
    end
    assets[asset] = true
    return true
end

-- Run `starter(candidate)` against the slot's chain. Returns result, candidate.
local function run(slot, starter)
    local s = CFG.slots[slot]
    if not s or resolved[slot] == false then return nil end

    -- already resolved: use it; a transient failure just means "fallback this time"
    if resolved[slot] then
        local c = s.list[resolved[slot]]
        if Fx.LoadAsset(c[1]) then
            UseParticleFxAsset(c[1])
            local res = starter(c)
            if res then return res, c end
        end
        return nil
    end

    for i, c in ipairs(s.list) do
        if not bad[k(c)] and Fx.LoadAsset(c[1]) then
            UseParticleFxAsset(c[1])
            local res = starter(c)
            if res then
                resolved[slot] = i
                Obt.Log('debug', 'ptfx slot "%s" -> %s', slot, k(c))
                return res, c
            end
            bad[k(c)] = true
            Obt.Log('warn', 'ptfx %s failed to start – trying next candidate for "%s"', k(c), slot)
        end
    end
    resolved[slot] = false
    Obt.Log('warn', 'ptfx slot "%s": every candidate failed – DrawMarker fallback in use', slot)
    return nil
end

local function tint(h, c)
    if c.tint then
        SetParticleFxLoopedColour(h, CFG.tint[1], CFG.tint[2], CFG.tint[3], false)
    end
end

local function track(owner, hobj)
    owners[owner] = owners[owner] or {}
    table.insert(owners[owner], hobj)
    return hobj
end

local function clampScale(s, c)
    return Obt.Clamp((s or 1.0) * (c and c.scale or 1.0), 0.01, CFG.maxScale)
end

-------------------------------------------------------------------------------
-- Fallback visuals (dark DrawMarker spheres) – drawn by one thread while needed
-------------------------------------------------------------------------------
local fallbackThread = false
local function ensureFallbackThread()
    if fallbackThread then return end
    fallbackThread = true
    CreateThread(function()
        while #fallbacks > 0 do
            local now = GetGameTimer()
            for i = #fallbacks, 1, -1 do
                local f = fallbacks[i]
                local pos
                if f.ent then
                    if DoesEntityExist(f.ent) then
                        pos = f.boneIndex and f.boneIndex >= 0 and GetWorldPositionOfEntityBone(f.ent, f.boneIndex)
                              or GetEntityCoords(f.ent)
                    end
                else
                    pos = f.coords
                end
                local alive = not f.dead and pos ~= nil and (not f.untilMs or now < f.untilMs)
                if not alive then
                    table.remove(fallbacks, i)
                else
                    local r = f.radius
                    if f.untilMs then -- burst: expand and fade
                        local t = 1.0 - (f.untilMs - now) / f.life
                        r = f.radius * (0.3 + t * 1.2)
                    else
                        r = r * (0.85 + 0.15 * math.sin(now / 180.0 + i))
                    end
                    Draw.Sphere(pos, r, Config.Draw.shadowSoft)
                end
            end
            Wait(0)
        end
        fallbackThread = false
    end)
end

local function addFallback(f)
    table.insert(fallbacks, f)
    ensureFallbackThread()
    return f
end

-------------------------------------------------------------------------------
-- Public API
-------------------------------------------------------------------------------

---Looped effect attached to an entity (optionally a bone).
---@param bone number|string|nil ped bone id (number), entity bone name (string) or nil for the root
---@return table hobj
function Fx.OnBone(owner, slot, ent, bone, scale, off, rot)
    if not ent or not DoesEntityExist(ent) then return nil end
    off = off or vector3(0.0, 0.0, 0.0)
    rot = rot or vector3(0.0, 0.0, 0.0)
    local boneIndex = -1
    if type(bone) == 'number' and IsEntityAPed(ent) then
        boneIndex = GetPedBoneIndex(ent, bone)
    elseif type(bone) == 'string' then
        boneIndex = GetEntityBoneIndexByName(ent, bone)
    end

    if looped >= CFG.maxLooped then
        if not capWarned then Obt.Log('warn', 'ptfx cap (%d) reached – extra effects use fallback', CFG.maxLooped) end
        capWarned = true
    else
        local h, c = run(slot, function(c)
            local sc = clampScale(scale, c)
            local handle
            if boneIndex and boneIndex >= 0 then
                handle = StartParticleFxLoopedOnEntityBone(c[2], ent, off.x, off.y, off.z, rot.x, rot.y, rot.z, boneIndex, sc, false, false, false)
            else
                handle = StartParticleFxLoopedOnEntity(c[2], ent, off.x, off.y, off.z, rot.x, rot.y, rot.z, sc, false, false, false)
            end
            if handle and handle ~= 0 and DoesParticleFxLoopedExist(handle) then return handle end
            if handle and handle ~= 0 then StopParticleFxLooped(handle, false) end
            return nil
        end)
        if h then
            tint(h, c)
            looped = looped + 1
            return track(owner, { h = h, slot = slot, ent = ent })
        end
    end
    return track(owner, addFallback({ ent = ent, boneIndex = boneIndex, radius = 0.22 * (scale or 1.0), slot = slot }))
end

---Looped effect at fixed world coordinates.
function Fx.AtCoord(owner, slot, coords, scale, rot)
    if not coords then return nil end
    rot = rot or vector3(0.0, 0.0, 0.0)
    if looped < CFG.maxLooped then
        local h, c = run(slot, function(c)
            local handle = StartParticleFxLoopedAtCoord(c[2], coords.x, coords.y, coords.z, rot.x, rot.y, rot.z, clampScale(scale, c), false, false, false, false)
            if handle and handle ~= 0 and DoesParticleFxLoopedExist(handle) then return handle end
            if handle and handle ~= 0 then StopParticleFxLooped(handle, false) end
            return nil
        end)
        if h then
            tint(h, c)
            looped = looped + 1
            return track(owner, { h = h, slot = slot, coords = coords })
        end
    end
    return track(owner, addFallback({ coords = coords, radius = 0.6 * (scale or 1.0), slot = slot }))
end

---One-shot effect at coords (vanish/appear/hit/blast). Not owned: it ends by itself.
function Fx.Burst(slot, coords, scale)
    if not coords then return false end
    local ok = run(slot, function(c)
        if c.tint then SetParticleFxNonLoopedColour(CFG.tint[1], CFG.tint[2], CFG.tint[3]) end
        return StartParticleFxNonLoopedAtCoord(c[2], coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, clampScale(scale, c), false, false, false) and true or nil
    end)
    if not ok then
        addFallback({ coords = coords, radius = 1.2 * (scale or 1.0), untilMs = GetGameTimer() + 700, life = 700.0 })
    end
    return ok == true
end

---Stop one handle object.
function Fx.Stop(hobj)
    if not hobj then return end
    if hobj.h then
        StopParticleFxLooped(hobj.h, false)
        hobj.h = nil
        looped = math.max(0, looped - 1)
    else
        hobj.dead = true -- fallback object
    end
end

---Stop every handle owned by `owner`.
function Fx.StopOwner(owner)
    local list = owners[owner]
    if not list then return end
    for _, hobj in ipairs(list) do Fx.Stop(hobj) end
    owners[owner] = nil
end

function Fx.StopAll()
    for owner in pairs(owners) do Fx.StopOwner(owner) end
    fallbacks = {}
    looped = 0
end

function Fx.Count(owner)
    local list = owners[owner]
    return list and #list or 0
end

---Did the owner get at least one handle (real or fallback)?
function Fx.Has(owner) return Fx.Count(owner) > 0 end

function Fx.Stats()
    local o = 0
    for _ in pairs(owners) do o = o + 1 end
    local res = {}
    for slot, v in pairs(resolved) do
        local s = CFG.slots[slot]
        res[#res + 1] = slot .. '=' .. (v and k(s.list[v]) or 'FALLBACK')
    end
    table.sort(res)
    return { looped = looped, owners = o, fallbacks = #fallbacks, resolved = res }
end

-------------------------------------------------------------------------------
-- Raw pair test (used by /obt_fx). Returns ok, message.
-------------------------------------------------------------------------------
function Fx.TestPair(asset, effect, coords, isLooped, ms)
    if not Fx.LoadAsset(asset) then return false, 'asset did not load' end
    UseParticleFxAsset(asset)
    if isLooped then
        local h = StartParticleFxLoopedAtCoord(effect, coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 1.0, false, false, false, false)
        if h and h ~= 0 and DoesParticleFxLoopedExist(h) then
            SetTimeout(ms or 2000, function() StopParticleFxLooped(h, false) end)
            return true, 'looped handle ' .. h
        end
        return false, 'looped start failed'
    end
    local ok = StartParticleFxNonLoopedAtCoord(effect, coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 1.0, false, false, false)
    return ok and true or false, ok and 'one-shot played' or 'one-shot start failed'
end

-- Warm up the first candidate of every slot so the first cast is instant.
CreateThread(function()
    Wait(2000)
    for _, s in pairs(CFG.slots) do
        for _, c in ipairs(s.list) do
            if Fx.LoadAsset(c[1]) then break end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    Fx.StopAll()
    for asset, ok in pairs(assets) do
        if ok then RemoveNamedPtfxAsset(asset) end
    end
end)
