-- client/particles.lua
-- Lightweight particle pool.
-- Respects Config.Particles.maxHandles (hard cap per player).
-- All handles are cleaned up on resource stop, death, and disconnect.

Particles = {}

local handles  = {}   -- list of active ptfx handles
local MAX      = Config.Particles.maxHandles
local MAX_SCALE = Config.Particles.maxScale

local function LoadAsset(assetName)
    if HasNamedPtfxAssetLoaded(assetName) then return true end
    RequestNamedPtfxAsset(assetName)
    local t = GetGameTimer()
    while not HasNamedPtfxAssetLoaded(assetName) do
        if GetGameTimer() - t > 5000 then return false end
        Wait(50)
    end
    return true
end

-- Remove a handle from the tracked list and stop it.
local function Remove(handle)
    StopParticleFxLoopedAndRemoveEntity(handle)
    StopParticleFx(handle, false)
    for i = #handles, 1, -1 do
        if handles[i] == handle then
            table.remove(handles, i)
            return
        end
    end
end

-- If at cap, remove the oldest handle to make room.
local function Evict()
    if #handles >= MAX then
        Remove(handles[1])
    end
end

---Play a looped particle effect at world coords. Returns handle (or nil on failure).
---@param asset  string  ptfx asset name
---@param effect string  ptfx effect name
---@param coords vector3 | table { x, y, z }
---@param scale  number  clamped to [0, MAX_SCALE]
---@return number|nil
function Particles.PlayLooped(asset, effect, coords, scale)
    if not LoadAsset(asset) then return nil end
    Evict()
    scale = math.min(math.abs(scale or 0.2), MAX_SCALE)
    local x = type(coords) == 'vector3' and coords.x or coords.x
    local y = type(coords) == 'vector3' and coords.y or coords.y
    local z = type(coords) == 'vector3' and coords.z or coords.z
    UseParticleFxAsset(asset)
    local handle = StartParticleFxLoopedAtCoord(effect, x, y, z, 0, 0, 0, scale, false, false, false, false)
    if handle and handle ~= 0 then
        table.insert(handles, handle)
        return handle
    end
    return nil
end

---Play a one-shot non-looped particle at world coords.
function Particles.PlayOnce(asset, effect, coords, scale)
    if not LoadAsset(asset) then return end
    scale = math.min(math.abs(scale or 0.2), MAX_SCALE)
    local x = type(coords) == 'vector3' and coords.x or coords.x
    local y = type(coords) == 'vector3' and coords.y or coords.y
    local z = type(coords) == 'vector3' and coords.z or coords.z
    UseParticleFxAsset(asset)
    StartParticleFxNonLoopedAtCoord(effect, x, y, z, 0, 0, 0, scale, false, false, false)
end

---Stop and remove a specific handle.
function Particles.Stop(handle)
    if not handle then return end
    Remove(handle)
end

---Remove all active handles (called on death, cleanup, resource stop).
function Particles.StopAll()
    for _, h in ipairs(handles) do
        StopParticleFxLoopedAndRemoveEntity(h)
        StopParticleFx(h, false)
    end
    handles = {}
end

AddEventHandler('onClientResourceStop', function(res)
    if res == GetCurrentResourceName() then
        Particles.StopAll()
    end
end)

AddEventHandler('gameEventTriggered', function(name)
    if name == 'CEventNetworkEntityDamage' then
        -- Let power-specific cleanup handle this; Particles.StopAll() can be called if needed.
    end
end)

-- Clean up on player death
CreateThread(function()
    while true do
        Wait(2000)
        local ped = PlayerPedId()
        if IsEntityDead(ped) and #handles > 0 then
            Particles.StopAll()
        end
    end
end)
