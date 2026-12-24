-- client/core/fx.lua
-- Particle manager.
--   * Effects are requested by SLOT name (Config.FX.slots). Each slot is a chain of
--     asset/effect candidates; the first one that loads AND starts is cached.
--   * Looped effects are attached to entity bones so they follow the ped/vehicle.
--   * Every handle belongs to an OWNER (a power context key) and is cleaned up with it.
--   * Candidates marked `streamed` are the arcane particles of the werewolf-spellcraft
--     resource. They are tried first and simply skipped when no resource streams them.
--   * If a whole chain fails, wisps of smoke (Draw.Wisp) keep the effect visible.
--   * Fx.Quick / Fx.QuickStop are the bare emitters the smoke renderer builds tentacles from.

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
---@param streamed boolean|nil the asset comes from another resource's stream folder, not the game
function Fx.LoadAsset(asset, streamed)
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
            if streamed then
                Obt.Log('debug', 'ptfx asset "%s" is not streamed on this server – using the game\'s own effects', asset)
            else
                Obt.Log('warn', 'ptfx asset "%s" did not load (build too old?)', asset)
            end
            return false
        end
        Wait(0)
    end
    assets[asset] = true
    return true
end

-- May this candidate be tried at all?
local function usable(c)
    return not bad[k(c)] and not (c.streamed and CFG.streamed == false)
end

-- Run `starter(candidate)` against the slot's chain. Returns result, candidate.
local function run(slot, starter)
    local s = CFG.slots[slot]
    if not s or resolved[slot] == false then return nil end

    -- already resolved: use it; a transient failure just means "drawn wisps this time"
    if resolved[slot] then
        local c = s.list[resolved[slot]]
        if Fx.LoadAsset(c[1], c.streamed) then
            UseParticleFxAsset(c[1])
            local res = starter(c)
            if res then return res, c end
            return nil
        end
        -- its asset is gone (the resource that streamed it stopped): walk the chain again
        bad[k(c)] = true
        resolved[slot] = nil
    end

    for i, c in ipairs(s.list) do
        if usable(c) and Fx.LoadAsset(c[1], c.streamed) then
            UseParticleFxAsset(c[1])
            local res = starter(c)
            if res then
                resolved[slot] = i
                Obt.Log('debug', 'ptfx slot "%s" -> %s', slot, k(c))
                return res, c
            end
            bad[k(c)] = true
            Obt.Log(c.streamed and 'debug' or 'warn', 'ptfx %s failed to start – trying next candidate for "%s"', k(c), slot)
        end
    end
    resolved[slot] = false
    Obt.Log('warn', 'ptfx slot "%s": every candidate failed – plain smoke in its place', slot)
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
    return Obt.Num((tonumber(s) or 1.0) * (c and c.scale or 1.0), 0.01, CFG.maxScale, 1.0)
end

-------------------------------------------------------------------------------
-- Fallback visuals (drawn wisps of smoke) – one thread while any are needed
-------------------------------------------------------------------------------
local fallbackThread = false
local function ensureFallbackThread()
    if fallbackThread then return end
    fallbackThread = true
    CreateThread(function()
        while #fallbacks > 0 do
            local now = GetGameTimer()
            local t = now / 1000.0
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
                elseif f.untilMs then
                    -- a burst: strands flare up and outward, thinning as they go
                    local k = 1.0 - (f.untilMs - now) / f.life
                    for j = 1, 4 do
                        local a = j * 1.571 + f.seed
                        Draw.Wisp(pos, t, {
                            height = f.radius * (0.7 + 1.6 * k), width = f.radius * 0.4, spread = f.radius * 0.5,
                            lean = vector3(math.cos(a), math.sin(a), 0.0) * (f.radius * 1.1 * k),
                            phase = f.seed + j * 1.9, alpha = 0.85 * (1.0 - k), seg = 6,
                        })
                    end
                else
                    -- a lasting effect: two strands rising from the spot
                    for j = 1, 2 do
                        Draw.Wisp(pos, t, {
                            height = f.radius * 4.5, width = f.radius * 0.9, spread = f.radius * 1.4,
                            phase = f.seed + j * 2.3, alpha = 0.6, seg = 7,
                        })
                    end
                end
            end
            Wait(0)
        end
        fallbackThread = false
    end)
end

local function addFallback(f)
    f.seed = math.random() * 6.28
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
    if not Obt.SaneV3(coords) then return nil end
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

-------------------------------------------------------------------------------
-- Quick emitters: what the smoke renderer (client/core/draw.lua) builds tentacles from.
-- Fx.Quick never waits and never falls back to anything: it either starts one looped effect
-- now or returns nil, so it is safe to call from a per-frame draw.
-------------------------------------------------------------------------------
local resolving = {}   -- slot -> true while its working candidate is being looked for

---@param ent number|nil attach to this entity; x, y, z are then offsets in the entity's own space
---@return number|nil the game's handle of the looped effect
function Fx.Quick(slot, x, y, z, scale, ent)
    local s = CFG.slots[slot]
    local idx = resolved[slot]
    if not s or idx == false then return nil end
    if not idx then
        -- First use: find the candidate that works. That can mean waiting for an asset to load,
        -- so it happens in a thread of its own, on a test effect far below the ground.
        if not resolving[slot] then
            resolving[slot] = true
            CreateThread(function()
                local at = GetEntityCoords(PlayerPedId())
                local h = run(slot, function(c)
                    local handle = StartParticleFxLoopedAtCoord(c[2], at.x, at.y, at.z - 40.0, 0.0, 0.0, 0.0, 0.1, false, false, false, false)
                    if handle and handle ~= 0 and DoesParticleFxLoopedExist(handle) then return handle end
                    if handle and handle ~= 0 then StopParticleFxLooped(handle, false) end
                    return nil
                end)
                if h then StopParticleFxLooped(h, false) end
                resolving[slot] = nil
            end)
        end
        return nil
    end
    local c = s.list[idx]
    if not HasNamedPtfxAssetLoaded(c[1]) then
        resolved[slot] = nil          -- its asset went away: look again next time
        return nil
    end
    if looped >= CFG.maxLooped then return nil end
    UseParticleFxAsset(c[1])
    local sc = clampScale(scale, c)
    local h
    if ent then
        if not DoesEntityExist(ent) then return nil end
        h = StartParticleFxLoopedOnEntity(c[2], ent, x, y, z, 0.0, 0.0, 0.0, sc, false, false, false)
    else
        h = StartParticleFxLoopedAtCoord(c[2], x, y, z, 0.0, 0.0, 0.0, sc, false, false, false, false)
    end
    if not (h and h ~= 0) then return nil end
    if not DoesParticleFxLoopedExist(h) then
        StopParticleFxLooped(h, false)
        return nil
    end
    tint(h, c)
    looped = looped + 1
    return h
end

---Stop an emitter started by Fx.Quick. Smoke already in the air fades by itself.
function Fx.QuickStop(h)
    if not h then return end
    if DoesParticleFxLoopedExist(h) then StopParticleFxLooped(h, false) end
    looped = math.max(0, looped - 1)
end

---One-shot effect at coords (vanish/appear/hit/blast). Not owned: it ends by itself.
function Fx.Burst(slot, coords, scale)
    if not Obt.SaneV3(coords) then return false end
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
        if DoesParticleFxLoopedExist(hobj.h) then StopParticleFxLooped(hobj.h, false) end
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
-- Streamed candidates come from another resource. When one starts after us, give the
-- slots that have such a candidate another go, so the order resources start in does not matter.
-------------------------------------------------------------------------------
AddEventHandler('onClientResourceStart', function(res)
    if res == Obt.Resource or CFG.streamed == false then return end
    SetTimeout(3000, function()
        for name, s in pairs(CFG.slots) do
            local cur = resolved[name] and s.list[resolved[name]]
            if not (cur and cur.streamed) then
                for _, c in ipairs(s.list) do
                    if c.streamed and (assets[c[1]] == false or bad[k(c)]) then
                        assets[c[1]] = nil
                        bad[k(c)] = nil
                        resolved[name] = nil
                    end
                end
            end
        end
    end)
end)

-------------------------------------------------------------------------------
-- Raw pair test (used by /obt_fx). Returns ok, message.
-------------------------------------------------------------------------------
function Fx.TestPair(asset, effect, coords, isLooped, ms, streamed)
    if not Fx.LoadAsset(asset, streamed) then return false, 'asset did not load' end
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
            if usable(c) and Fx.LoadAsset(c[1], c.streamed) then break end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    Fx.StopAll()
    -- The particle assets are NOT removed by hand. FiveM gives back what this resource asked for
    -- when it stops; pulling 'core', or the arcane assets another resource is still playing, out
    -- from under the game is a risk with nothing to gain.
end)
