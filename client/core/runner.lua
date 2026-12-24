-- client/core/runner.lua
-- The shared lifecycle for every power.
--
-- A power is ONE file in client/powers/ that calls RegisterPower{...}:
--   id, label, dots, icon, description, order
--   targeting = 'none' | 'aim' (point) | 'ground' (point) | 'ped' | 'aimOrPed'
--   toggle    = true   → pressing again turns it off (all powers stop on re-press anyway)
--   instant   = true   → onStart runs to completion, then the power ends (Shadowstep)
--   exclusive = 'body' → only one power of this group at a time (camera/body takeovers)
--   onStart(ctx) / onTick(ctx, dt) / onStop(ctx, reason) / onEvent(ctx, name, ...)
--   verify(ctx) → ok, message           (used by /obt_all)
--   remote = { start, tick, stop, [phase] }  visuals for OTHER players (see remote.lua)
--
-- The runner handles: server approval, cooldown UI, duration, toggle-off, death/respawn,
-- pcall-wrapped callbacks with error reports, and full cleanup of everything the power
-- registered through ctx (particles, entities, cameras, focus, timecycles, post-fx,
-- player modifiers, sounds, hints, relays).

Runner = {
    defs    = {},  -- id -> def
    order   = {},  -- sorted ids
    active  = {},  -- id -> ctx
    busy    = nil, -- id currently in targeting / awaiting the server
    cdUntil = {},  -- id -> GetGameTimer() ms when ready
    lastResult = {}, -- id -> { ok, msg } (self-test)
    errors  = {},  -- recent error strings (debug overlay)
}

local function report(id, where, err)
    local label = Runner.defs[id] and Runner.defs[id].label or id
    local msg = ('%s – %s failed: %s'):format(label, where, tostring(err))
    Obt.Log('error', msg)
    UI.Toast(msg, 'error')
    TriggerEvent('chat:addMessage', { color = { 255, 80, 80 }, args = { 'Obtenebration', msg } })
    table.insert(Runner.errors, 1, msg)
    if #Runner.errors > 12 then table.remove(Runner.errors) end
end
Runner.Report = report

-------------------------------------------------------------------------------
-- Registration
-------------------------------------------------------------------------------
function RegisterPower(def)
    assert(type(def) == 'table' and Obt.ValidId(def.id), 'RegisterPower: invalid id')
    if Obt.IsDisabled(def.id) then return end
    def.label = def.label or def.id
    def.targeting = def.targeting or 'none'
    def.order = def.order or (def.dots or 99)
    Runner.defs[def.id] = def
    if def.remote then Remote.Register(def.id, def.remote) end
    Runner.order = {}
    for id in pairs(Runner.defs) do Runner.order[#Runner.order + 1] = id end
    table.sort(Runner.order, function(a, b)
        local da, db = Runner.defs[a], Runner.defs[b]
        if da.order ~= db.order then return da.order < db.order end
        return a < b
    end)
end

-------------------------------------------------------------------------------
-- Context (handed to every callback)
-------------------------------------------------------------------------------
local Ctx = {}
Ctx.__index = Ctx

local function newCtx(def, approved, target, opts)
    local cfg = Obt.PowerCfg(def.id)
    local dur = tonumber(cfg.duration) or 0
    local self = setmetatable({
        id = def.id, def = def, cfg = cfg, key = 'power:' .. def.id,
        ped = PlayerPedId(), alive = true, auto = opts.auto == true,
        t0 = GetGameTimer(), duration = def.instant and 0 or dur,
        data = approved or {}, target = target or {},
        entities = {}, cams = {}, cleanups = {}, relayed = false, store = {},
    }, Ctx)
    self.endsAt = (self.duration > 0) and (self.t0 + math.floor(self.duration * 1000)) or nil
    return self
end

function Ctx:elapsed() return (GetGameTimer() - self.t0) / 1000.0 end
function Ctx:remaining() return self.endsAt and math.max(0, (self.endsAt - GetGameTimer()) / 1000.0) or nil end

---Wait while the power is alive. Returns false if it was stopped meanwhile.
function Ctx:sleep(ms)
    local untilMs = GetGameTimer() + ms
    while true do
        if not self.alive then return false end
        local left = untilMs - GetGameTimer()
        if left <= 0 then break end
        Wait(left < 50 and left or 50)      -- in steps: a stop is noticed within 50 ms, not polled every frame
    end
    return self.alive
end

---Ask the runner to stop this power after the current callback.
function Ctx:finish(reason)
    self.stopRequested = true
    self.stopReason = reason or 'done'
end

-- particles ------------------------------------------------------------------
function Ctx:fxBone(slot, ent, bone, scale, off, rot) return Fx.OnBone(self.key, slot, ent, bone, scale, off, rot) end
function Ctx:fxAt(slot, coords, scale, rot) return Fx.AtCoord(self.key, slot, coords, scale, rot) end
---One-shot burst, also relayed to nearby players. `snd` = optional Config.Sounds key.
---`pool` = optional size (metres) of a pool of pitch left on the ground there.
function Ctx:burst(slot, coords, scale, snd, pool)
    Fx.Burst(slot, coords, scale)
    if snd then Sfx.AtCoord(snd, coords) end
    if pool then Draw.Pool(coords, pool, 25) end
    TriggerServerEvent('obt:relay', self.id, 'burst', { slot = slot, c = Obt.T3(coords), s = scale, snd = snd, pool = pool })
end

-- entities / cameras ------------------------------------------------------------
function Ctx:entity(ent)
    if ent and ent ~= 0 then
        self.entities[#self.entities + 1] = ent
        Targeting.ignore[ent] = true
    end
    return ent
end

function Ctx:cam(cam)
    self.cams[#self.cams + 1] = cam
    return cam
end

-- player modifiers / screen / sound -------------------------------------------------
function Ctx:mods(m) Mods.Push(self.key, m) end
function Ctx:tc(name, strength, fade, priority) Screen.Tc(self.key, name, strength, fade, priority or 10) end
function Ctx:vignette(strength, color) Screen.Vignette(self.key, strength, color) end
function Ctx:postfxLoop(name) Screen.PostfxLoop(self.key, name) end
function Ctx:loopSound(key, ent) Sfx.Loop(self.key, key, ent) end
function Ctx:hint(lines) UI.Hints(self.id, lines) end

-- network ----------------------------------------------------------------------------
---Relay a visual phase to nearby players ('start' is remembered for late arrivals).
function Ctx:relay(phase, data)
    if phase == 'start' then
        data = data or {}
        data.life = data.life or (self.duration > 0 and self.duration or 300)
        self.relayed = true
    end
    TriggerServerEvent('obt:relay', self.id, phase, data or {})
end

---Apply an action (damage, freeze...) to a ped/vehicle wherever it is owned.
function Ctx:act(ent, action, params) Act.Apply(ent, action, params) end

---Register a custom cleanup function (run LIFO on stop, each in pcall).
function Ctx:on(fn) self.cleanups[#self.cleanups + 1] = fn end

---Server-side reference to a ped for requests and relays.
function Runner.PedRef(ped)
    if not ped or not DoesEntityExist(ped) then return nil end
    if IsPedAPlayer(ped) then
        return { sid = GetPlayerServerId(NetworkGetPlayerIndexFromPed(ped)) }
    end
    if NetworkGetEntityIsNetworked(ped) then
        return { net = NetworkGetNetworkIdFromEntity(ped) }
    end
    return { loc = true }
end

---Resolve a ref back to a ped on this machine (remote visuals).
function Runner.RefPed(ref)
    if type(ref) ~= 'table' then return 0 end
    if ref.sid then
        local ply = GetPlayerFromServerId(ref.sid)
        return ply ~= -1 and GetPlayerPed(ply) or 0
    end
    if ref.net and NetworkDoesNetworkIdExist(ref.net) then
        return NetworkGetEntityFromNetworkId(ref.net)
    end
    return 0
end

-------------------------------------------------------------------------------
-- Cleanup
-------------------------------------------------------------------------------
local function deleteEntity(ent)
    if not DoesEntityExist(ent) then return end
    Targeting.ignore[ent] = nil
    if NetworkGetEntityIsNetworked(ent) and not NetworkHasControlOfEntity(ent) then
        NetworkRequestControlOfEntity(ent)
    end
    SetEntityAsMissionEntity(ent, true, true)
    DeleteEntity(ent)
end

local function cleanup(ctx)
    -- custom cleanups first (LIFO), each isolated
    for i = #ctx.cleanups, 1, -1 do
        local ok, err = pcall(ctx.cleanups[i], ctx)
        if not ok then report(ctx.id, 'cleanup', err) end
    end
    Fx.StopOwner(ctx.key)
    for _, ent in ipairs(ctx.entities) do pcall(deleteEntity, ent) end
    if #ctx.cams > 0 then
        RenderScriptCams(false, not ctx.fast, ctx.fast and 0 or 600, true, false)
        for _, cam in ipairs(ctx.cams) do
            if DoesCamExist(cam) then
                SetCamActive(cam, false)
                DestroyCam(cam, false)
            end
        end
        ClearFocus()
    end
    Mods.Pop(ctx.key)
    Screen.ReleaseOwner(ctx.key)
    Sfx.StopOwner(ctx.key)
    UI.Hints(ctx.id, nil)
end

-------------------------------------------------------------------------------
-- Stop
-------------------------------------------------------------------------------
function Runner.Stop(id, reason)
    local ctx = Runner.active[id]
    if not ctx or ctx.stopping then return end
    ctx.stopping = true
    ctx.alive = false
    ctx.fast = (reason == 'resourceStop')
    reason = reason or 'stopped'
    Obt.Crumb('power stop %s (%s)', id, reason)

    if ctx.def.onStop then
        local ok, err = pcall(ctx.def.onStop, ctx, reason)
        if not ok then report(id, 'onStop', err) end
    end
    cleanup(ctx)
    Runner.active[id] = nil

    if not ctx.fast then
        TriggerServerEvent('obt:stop', id, reason)
        if not ctx.def.instant then
            Sfx.Play('deactivate')
            Sfx.Cue('deactivate')
        end
    end
    Obt.Hook('onDeactivate', { side = 'client', id = id, reason = reason })
    TriggerEvent('obt:stateChanged')
end

function Runner.StopAll(reason)
    Targeting.Cancel()
    for id in pairs(Runner.active) do Runner.Stop(id, reason or 'stopAll') end
end

-------------------------------------------------------------------------------
-- Server request / response
-------------------------------------------------------------------------------
local pending, seq = {}, 0

RegisterNetEvent('obt:res', function(s, ok, payload)
    local p = pending[s]
    if p then
        pending[s] = nil
        p:resolve({ ok = ok, payload = payload or {} })
    end
end)

local function request(id, payload)
    seq = seq + 1
    local s = seq
    local p = promise.new()
    pending[s] = p
    TriggerServerEvent('obt:req', s, id, payload)
    SetTimeout(5000, function()
        if pending[s] then
            pending[s] = nil
            p:resolve({ ok = false, payload = { reason = 'timeout' } })
        end
    end)
    return Citizen.Await(p)
end

local DENY_TEXT = {
    cooldown       = 'is recovering (%ss)',
    blood          = 'needs %s blood',
    invalid_target = 'has no valid target',
    out_of_range   = 'target is out of range',
    no_permission  = 'is not available to you',
    disabled       = 'is disabled',
    timeout        = 'got no answer from the server',
    vetoed         = 'was blocked',
    no_ped         = 'cannot be used right now',
    unknown_power  = 'is unknown to the server',
}

-------------------------------------------------------------------------------
-- Per-power tick loop: duration, death/respawn safety, onTick, stop requests
-------------------------------------------------------------------------------
-- onTick runs every frame by default. A power that has nothing to draw or block this frame
-- says so by returning a number: the milliseconds until it wants to be called again.
-- (false still means "I am done".)
function Runner.TickLoop(ctx)
    local id, def = ctx.id, ctx.def
    local onTick = def.onTick
    local startPed = PlayerPedId()
    local last = GetGameTimer()
    local checkAt = 0
    while Runner.active[id] == ctx and ctx.alive do
        local now = GetGameTimer()
        local dt = (now - last) / 1000.0
        last = now
        if ctx.endsAt and now >= ctx.endsAt then
            Runner.Stop(id, 'expired') break
        end
        if now >= checkAt then
            -- death and a new ped (respawn) are looked for four times a second, not every frame
            checkAt = now + 250
            ctx.ped = PlayerPedId()
            if IsEntityDead(ctx.ped) and not def.surviveDeath then
                Runner.Stop(id, 'death') break
            end
            if ctx.ped ~= startPed then
                Runner.Stop(id, 'respawn') break
            end
        end
        local wait = 250                    -- no onTick at all: only the checks above
        if onTick then
            local ok, ret = pcall(onTick, ctx, dt)
            if not ok then
                report(id, 'onTick', ret)
                Runner.Stop(id, 'error') break
            end
            if ret == false then ctx:finish('done') end
            wait = type(ret) == 'number' and ret or 0
        end
        if ctx.stopRequested then
            Runner.Stop(id, ctx.stopReason) break
        end
        if wait > 0 and ctx.endsAt and now + wait > ctx.endsAt then wait = ctx.endsAt - now end   -- end on time
        Wait(wait > 0 and wait or 0)
    end
end

-------------------------------------------------------------------------------
-- Activation
-------------------------------------------------------------------------------
local TARGET_MODE = { aim = 'point', ground = 'point', ped = 'ped', aimOrPed = 'pointOrPed' }

---Activate (or toggle off) a power.
---opts: { auto = bool (self-test), await = bool (block and return result) }
---@return table|nil result { ok, reason, ctx } when opts.await
function Runner.Activate(id, opts)
    opts = opts or {}
    local def = Runner.defs[id]
    if not def then
        UI.Toast('Unknown power: ' .. tostring(id), 'error')
        return { ok = false, reason = 'unknown' }
    end

    -- re-press = turn off
    if Runner.active[id] then
        Runner.Stop(id, 'toggle')
        return { ok = true, reason = 'toggled_off' }
    end
    if Runner.busy then
        if Runner.busy == id then Targeting.Cancel() end
        return { ok = false, reason = 'busy' }
    end
    if IsEntityDead(PlayerPedId()) then return { ok = false, reason = 'dead' } end

    local cd = Runner.cdUntil[id]
    if cd and GetGameTimer() < cd then
        Sfx.Play('deny') Sfx.Cue('deny')
        UI.Toast(('%s is recovering (%ds)'):format(def.label, math.ceil((cd - GetGameTimer()) / 1000)), 'warn')
        return { ok = false, reason = 'cooldown' }
    end

    local result = { ok = false, reason = 'pending' }
    local done = false

    local function run()
        Runner.busy = id
        local finish = function(ok, reason, ctx)
            if Runner.busy == id then Runner.busy = nil end   -- (not `a and nil or b`: that never clears)
            result = { ok = ok, reason = reason, ctx = ctx }
            done = true
        end

        -- 1. gather target client-side
        local target = {}
        local cfg = Obt.PowerCfg(id)
        if def.targeting ~= 'none' then
            local spec = {
                mode = TARGET_MODE[def.targeting] or 'point', range = tonumber(cfg.range) or 50.0,
                label = def.label, auto = opts.auto, previewRadius = def.previewRadius,
                autoPreferPed = def.autoPreferPed,
            }
            local ok, res, why = pcall(Targeting.Run, spec)
            if not ok then report(id, 'targeting', res) return finish(false, 'error') end
            if not res then
                if why == 'no_target' then UI.Toast(def.label .. ': no target nearby.', 'warn') end
                return finish(false, why or 'cancelled')
            end
            target = res
        end

        -- 2. exclusive group: end the other body/camera takeover first
        if def.exclusive then
            for otherId, octx in pairs(Runner.active) do
                if octx.def.exclusive == def.exclusive then Runner.Stop(otherId, 'replaced') end
            end
        end

        -- 3. server approval
        local payload = { instant = def.instant == true, auto = opts.auto }
        if target.coords then payload.coords = Obt.T3(target.coords) end
        if target.ped then payload.target = Runner.PedRef(target.ped) end
        local resp = request(id, payload)
        if not resp.ok then
            local reason = resp.payload.reason or 'denied'
            local txt = DENY_TEXT[reason] and DENY_TEXT[reason]:format(tostring(resp.payload.extra or '')) or reason
            Sfx.Play('deny') Sfx.Cue('deny')
            UI.Toast(def.label .. ' ' .. txt, 'warn')
            return finish(false, reason)
        end
        local approved = resp.payload.data or {}
        if (resp.payload.cd or 0) > 0 then Runner.cdUntil[id] = GetGameTimer() + resp.payload.cd * 1000 end
        if resp.payload.blood then Runner.blood = resp.payload.blood end

        -- 4. start
        local ctx = newCtx(def, approved, target, opts)
        Runner.active[id] = ctx
        Runner.busy = nil
        Obt.Hook('onActivate', { side = 'client', id = id, data = approved })
        Sfx.Play('activate')
        Sfx.Cue('activate')
        TriggerEvent('obt:stateChanged')

        Obt.Crumb('power start %s', id)
        if def.onStart then
            local ok, err = pcall(def.onStart, ctx)
            if not ok then
                report(id, 'onStart', err)
                Runner.Stop(id, 'error')
                return finish(false, 'error', ctx)
            end
        end
        if not ctx.alive then return finish(true, 'stopped_during_start', ctx) end
        if def.instant or ctx.stopRequested then
            finish(true, 'ok', ctx)
            Runner.Stop(id, ctx.stopReason or 'done')
            return
        end
        finish(true, 'ok', ctx)

        -- 5. tick loop in its own thread so callers awaiting activation return now
        CreateThread(function() Runner.TickLoop(ctx) end)
    end

    if opts.await then
        local ok, err = pcall(run)
        if not ok then
            Runner.busy = nil
            report(id, 'runner', err)
            return { ok = false, reason = 'error' }
        end
        return result
    end
    CreateThread(function()
        local ok, err = pcall(run)
        if not ok then
            Runner.busy = nil
            report(id, 'runner', err)
        end
    end)
    return { ok = true, reason = 'started' }
end

-------------------------------------------------------------------------------
-- Server-originated stops and events
-------------------------------------------------------------------------------
RegisterNetEvent('obt:forceStop', function(id, reason)
    if Runner.active[id] then Runner.Stop(id, reason or 'server') end
end)

RegisterNetEvent('obt:freed', function(victimSid, tag)
    for _, ctx in pairs(Runner.active) do
        if ctx.def.onEvent then
            local ok, err = pcall(ctx.def.onEvent, ctx, 'freed', victimSid, tag)
            if not ok then report(ctx.id, 'onEvent', err) end
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= Obt.Resource then return end
    for id in pairs(Runner.active) do Runner.Stop(id, 'resourceStop') end
    -- belt and braces for anything engine-global a power might have touched
    RenderScriptCams(false, false, 0, true, false)
    ClearFocus()
    if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(0) end
end)
