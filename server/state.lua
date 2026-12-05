-- server/state.lua
-- Per-player active-power and cooldown tracking.
-- All state lives in memory; it resets on resource restart.

State = {}

local playerState = {}  -- [src] = { activePowers = {}, cooldowns = {}, extra = {} }

local function EnsurePlayer(src)
    if not playerState[src] then
        playerState[src] = { activePowers = {}, cooldowns = {}, extra = {} }
    end
end

-- ─── Active Powers ─────────────────────────────────────────────────────────────

-- Register a power as active, optionally with a duration (seconds) and extra data.
function State.SetActivePower(src, power, duration, extraData)
    EnsurePlayer(src)
    local expiry = duration and duration > 0 and (GetGameTimer() / 1000 + duration) or nil
    playerState[src].activePowers[power] = {
        since  = GetGameTimer() / 1000,
        expiry = expiry,
        extra  = extraData or {},
    }
end

function State.ClearActivePower(src, power)
    if playerState[src] then
        playerState[src].activePowers[power] = nil
    end
end

function State.IsActivePower(src, power)
    if not playerState[src] then return false end
    local entry = playerState[src].activePowers[power]
    if not entry then return false end
    if entry.expiry and (GetGameTimer() / 1000) > entry.expiry then
        playerState[src].activePowers[power] = nil
        return false
    end
    return true
end

function State.GetActivePowerData(src, power)
    if not State.IsActivePower(src, power) then return nil end
    return playerState[src].activePowers[power]
end

function State.GetAllActivePowers(src)
    if not playerState[src] then return {} end
    local out = {}
    local now = GetGameTimer() / 1000
    for k, v in pairs(playerState[src].activePowers) do
        if not v.expiry or now <= v.expiry then
            out[k] = v
        else
            playerState[src].activePowers[k] = nil
        end
    end
    return out
end

-- Returns seconds remaining, or nil if indefinite, or 0 if expired/inactive.
function State.GetPowerTimeRemaining(src, power)
    local entry = State.GetActivePowerData(src, power)
    if not entry then return 0 end
    if not entry.expiry then return nil end
    return math.max(0, entry.expiry - GetGameTimer() / 1000)
end

-- ─── Cooldowns ─────────────────────────────────────────────────────────────────

function State.SetCooldown(src, power, seconds)
    EnsurePlayer(src)
    if seconds and seconds > 0 then
        playerState[src].cooldowns[power] = GetGameTimer() / 1000 + seconds
    end
end

function State.IsOnCooldown(src, power)
    if not playerState[src] then return false end
    local exp = playerState[src].cooldowns[power]
    if not exp then return false end
    if (GetGameTimer() / 1000) >= exp then
        playerState[src].cooldowns[power] = nil
        return false
    end
    return true
end

function State.GetCooldownRemaining(src, power)
    if not playerState[src] then return 0 end
    local exp = playerState[src].cooldowns[power]
    if not exp then return 0 end
    return math.max(0, exp - GetGameTimer() / 1000)
end

-- ─── Extra / Arbitrary Data ───────────────────────────────────────────────────

function State.SetExtra(src, key, value)
    EnsurePlayer(src)
    playerState[src].extra[key] = value
end

function State.GetExtra(src, key)
    return playerState[src] and playerState[src].extra[key]
end

-- ─── Cleanup ───────────────────────────────────────────────────────────────────

function State.ClearPlayer(src)
    playerState[src] = nil
end

AddEventHandler('playerDropped', function(reason)
    State.ClearPlayer(source)
end)
