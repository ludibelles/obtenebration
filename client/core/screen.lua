-- client/core/screen.lua
-- Screen-space effects with ownership so several powers can overlap cleanly:
--   * timecycle modifier stack (highest priority wins, strength fades in/out)
--   * NUI vignette stack (strongest wins) – also the fallback when a timecycle is invalid
--   * NUI darkness: the whole screen goes black (inside someone else's Shroud of Night)
--   * anim post-fx (tracked so looped ones are always stopped)
--   * camera shake

Screen = {}

local reduced = Config.UI.reducedEffects

-------------------------------------------------------------------------------
-- Timecycle
-------------------------------------------------------------------------------
local tcReq = {}            -- owner -> { name, strength, priority, fade }
local tcCur = { name = nil, strength = 0.0, target = 0.0, fade = 0.5 }
local tcBad = {}            -- names that failed to apply
local tcThread = false

local function topRequest()
    local best
    for _, r in pairs(tcReq) do
        if not tcBad[r.name] and (not best or r.priority > best.priority) then best = r end
    end
    return best
end

-- Runs only while a timecycle is fading in, out or over to another one.
local function ensureTcThread()
    if tcThread then return end
    tcThread = true
    CreateThread(function()
        while true do
            local want = topRequest()
            local dt = GetFrameTime()
            if want and want.name ~= tcCur.name then
                -- fade the old one out before switching names
                if tcCur.name and tcCur.strength > 0.02 then
                    tcCur.target = 0.0
                else
                    SetTimecycleModifier(want.name)
                    if GetTimecycleModifierIndex() == -1 then
                        Obt.Log('warn', 'timecycle "%s" did not apply – using NUI vignette fallback', want.name)
                        tcBad[want.name] = true
                        want.fallback = true
                    else
                        tcCur.name = want.name
                        tcCur.strength = 0.0
                    end
                end
            end
            if want and want.name == tcCur.name then
                tcCur.target = want.strength
                tcCur.fade = want.fade
            elseif not want then
                tcCur.target = 0.0
            end

            if tcCur.name then
                local step = dt / math.max(0.05, tcCur.fade)
                if tcCur.strength < tcCur.target then
                    tcCur.strength = math.min(tcCur.target, tcCur.strength + step)
                elseif tcCur.strength > tcCur.target then
                    tcCur.strength = math.max(tcCur.target, tcCur.strength - step)
                end
                SetTimecycleModifierStrength(tcCur.strength)
                if tcCur.strength <= 0.001 and tcCur.target <= 0.0 then
                    ClearTimecycleModifier()
                    tcCur.name = nil
                end
            end

            if not tcCur.name and not want then
                tcThread = false
                return
            end
            -- Settled on what is wanted: the game keeps the modifier as it is, so there is nothing
            -- left to do each frame. Every change of the requests starts this thread again.
            if want and tcCur.name == want.name and tcCur.strength == tcCur.target then
                tcThread = false
                return
            end
            Wait(0)
        end
    end)
end

---Request a timecycle modifier for an owner.
function Screen.Tc(owner, name, strength, fadeSeconds, priority)
    if not name or name == '' then return end
    local cur = tcReq[owner]
    if cur and cur.name == name and math.abs(cur.strength - (strength or 1.0)) < 0.01 then return end
    tcReq[owner] = { name = name, strength = Obt.Clamp(strength or 1.0, 0.0, 1.0), fade = fadeSeconds or 0.6, priority = priority or 1 }
    if tcBad[name] then
        -- known-bad name: go straight to the NUI fallback
        Screen.Vignette(owner .. ':tc', 0.55 * (strength or 1.0), '#050208')
        return
    end
    ensureTcThread()
    -- if this name turns out invalid the thread marks it; apply fallback a moment later
    SetTimeout(200, function()
        if tcReq[owner] and tcBad[name] then
            Screen.Vignette(owner .. ':tc', 0.55 * (strength or 1.0), '#050208')
        end
    end)
end

function Screen.TcOff(owner)
    if tcReq[owner] then
        tcReq[owner] = nil
        ensureTcThread()
    end
    Screen.VignetteOff(owner .. ':tc')
end

-------------------------------------------------------------------------------
-- NUI vignette stack
-------------------------------------------------------------------------------
local vig = {}  -- owner -> { s, color }

local function pushVignette()
    local best
    for _, v in pairs(vig) do
        if not best or v.s > best.s then best = v end
    end
    if best then
        UI.Vignette(reduced and best.s * 0.7 or best.s, best.color)
    else
        UI.Vignette(0, nil)
    end
end

function Screen.Vignette(owner, strength, color)
    vig[owner] = { s = Obt.Clamp(strength or 0.5, 0.0, 1.0), color = color or '#000000' }
    pushVignette()
end

function Screen.VignetteOff(owner)
    if vig[owner] then
        vig[owner] = nil
        pushVignette()
    end
end

-------------------------------------------------------------------------------
-- NUI darkness (the whole screen, not just the edges)
-------------------------------------------------------------------------------
local dark = {}  -- owner -> strength 0..1

local function pushDark()
    local best = 0.0
    for _, v in pairs(dark) do
        if v > best then best = v end
    end
    UI.Dark(best)
end

---Black out the screen for an owner. strength 1.0 = nothing at all is visible.
function Screen.Dark(owner, strength)
    dark[owner] = Obt.Clamp(tonumber(strength) or 1.0, 0.0, 1.0)
    pushDark()
end

function Screen.DarkOff(owner)
    if dark[owner] ~= nil then
        dark[owner] = nil
        pushDark()
    end
end

-------------------------------------------------------------------------------
-- Post-fx
-------------------------------------------------------------------------------
local loopedFx = {}  -- owner -> { name = true }

---One-shot post-fx (skipped in reduced mode).
function Screen.Postfx(name, ms)
    if reduced or not name then return end
    AnimpostfxPlay(name, ms or 0, false)
end

function Screen.PostfxLoop(owner, name)
    if not name then return end
    AnimpostfxPlay(name, 0, true)
    loopedFx[owner] = loopedFx[owner] or {}
    loopedFx[owner][name] = true
end

function Screen.PostfxOff(owner)
    local list = loopedFx[owner]
    if not list then return end
    for name in pairs(list) do AnimpostfxStop(name) end
    loopedFx[owner] = nil
end

-------------------------------------------------------------------------------
-- Shake / flash
-------------------------------------------------------------------------------
function Screen.Shake(name, amp)
    amp = (amp or 0.5) * (reduced and 0.4 or 1.0)
    ShakeGameplayCam(name, amp)
end

function Screen.StopShake()
    StopGameplayCamShaking(true)
end

function Screen.Flash(color, ms)
    if reduced then ms = math.floor((ms or 400) * 0.5) end
    UI.Flash(color, ms)
end

-------------------------------------------------------------------------------
-- Full release for an owner and global reset
-------------------------------------------------------------------------------
function Screen.ReleaseOwner(owner)
    Screen.TcOff(owner)
    Screen.VignetteOff(owner)
    Screen.DarkOff(owner)
    Screen.PostfxOff(owner)
end

function Screen.ResetAll()
    tcReq = {}
    ClearTimecycleModifier()
    tcCur = { name = nil, strength = 0.0, target = 0.0, fade = 0.5 }
    vig = {}
    UI.Vignette(0, nil)
    dark = {}
    UI.Dark(0)
    for owner in pairs(loopedFx) do Screen.PostfxOff(owner) end
    StopGameplayCamShaking(true)
end
