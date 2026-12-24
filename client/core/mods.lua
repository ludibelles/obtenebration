-- client/core/mods.lua
-- Reference-counted modifiers on the LOCAL player. Several powers can be active at once
-- (e.g. Shadow Play + Black Metamorphosis); each pushes what it needs under its own owner key
-- and the effective value is combined (min alpha, OR for booleans, max speed...). When the
-- last owner pops, the game default is restored. This is what guarantees alpha, proofs,
-- invincibility, speed multipliers, freeze and collision are always put back.

Mods = {}

local stack   = {}   -- owner -> mods table
local applied = {}   -- last applied effective values (per field)
local curPed  = 0

local DEFAULTS = {
    alpha = 255, invincible = false, proofs = false, moveRate = 1.0, sprint = 1.0,
    noFire = false, noRagdoll = false, defense = 1.0, meleeDefense = 1.0, meleeDamage = 1.0,
    noise = 1.0, ignored = false, notTargetable = false, freeze = false, invisible = false,
    noCollision = false, ghost = 0.0, scorched = false, wet = false, shadeFx = false,
}

local FX_PRIORITY = { cloud = 4, aura = 3, wisps = 2, trail = 1 }

local FLAGS = { 'invincible', 'proofs', 'noFire', 'noRagdoll', 'ignored', 'notTargetable',
                'freeze', 'invisible', 'noCollision', 'scorched', 'wet' }

local function effective()
    local e = {}
    for k, v in pairs(DEFAULTS) do e[k] = v end
    for _, m in pairs(stack) do
        if m.alpha then e.alpha = math.min(e.alpha, m.alpha) end
        for i = 1, #FLAGS do
            if m[FLAGS[i]] then e[FLAGS[i]] = true end
        end
        if m.moveRate then e.moveRate = math.max(e.moveRate, m.moveRate) end
        if m.sprint then e.sprint = math.max(e.sprint, m.sprint) end
        if m.meleeDamage then e.meleeDamage = math.max(e.meleeDamage, m.meleeDamage) end
        if m.defense then e.defense = math.min(e.defense, m.defense) end
        if m.meleeDefense then e.meleeDefense = math.min(e.meleeDefense, m.meleeDefense) end
        if m.noise then e.noise = math.min(e.noise, m.noise) end
        if m.ghost then e.ghost = math.max(e.ghost, m.ghost) end
        if m.shadeFx and (not e.shadeFx or (FX_PRIORITY[m.shadeFx] or 0) > (FX_PRIORITY[e.shadeFx] or 0)) then
            e.shadeFx = m.shadeFx
        end
    end
    -- collision is only ever removed while frozen, so the ped can never fall through the map
    if not e.freeze then e.noCollision = false end
    return e
end

local SETTERS = {
    alpha = function(ped, v)
        if v < 255 then SetEntityAlpha(ped, v, false) else ResetEntityAlpha(ped) end
    end,
    invincible = function(ped, v)
        SetEntityInvincible(ped, v)
        SetPlayerInvincible(PlayerId(), v)
    end,
    proofs = function(ped, v) SetEntityProofs(ped, v, v, v, v, v, v, v, v) end,
    sprint = function(_, v) SetRunSprintMultiplierForPlayer(PlayerId(), v) end,
    noRagdoll = function(ped, v) SetPedCanRagdoll(ped, not v) end,
    defense = function(_, v) SetPlayerWeaponDefenseModifier(PlayerId(), v) end,
    meleeDefense = function(_, v) SetPlayerMeleeWeaponDefenseModifier(PlayerId(), v) end,
    meleeDamage = function(_, v) SetPlayerMeleeWeaponDamageModifier(PlayerId(), v) end,
    noise = function(_, v)
        SetPlayerNoiseMultiplier(PlayerId(), v)
        SetPlayerSneakingNoiseMultiplier(PlayerId(), v)
    end,
    ignored = function(_, v)
        SetEveryoneIgnorePlayer(PlayerId(), v)
        SetPoliceIgnorePlayer(PlayerId(), v)
    end,
    notTargetable = function(ped, v) SetPedCanBeTargetted(ped, not v) end,
    freeze = function(ped, v) FreezeEntityPosition(ped, v) end,
    invisible = function(ped, v) SetEntityVisible(ped, not v, false) end,
    noCollision = function(ped, v) SetEntityCollision(ped, not v, not v) end,
    scorched = function(ped, v) SetEntityRenderScorched(ped, v) end,
    wet = function(ped, v)
        if v then SetPedWetnessHeight(ped, 2.0) else ClearPedWetness(ped) end
    end,
}

local function apply(force)
    local ped = PlayerPedId()
    if ped ~= curPed then
        curPed = ped
        applied = {}   -- new ped (respawn): re-apply everything
        force = true
    end
    local e = effective()
    for field, setter in pairs(SETTERS) do
        -- only touch fields that changed (or were never written to this ped and are not default),
        -- so we never stomp on another resource's settings we did not modify
        local last = applied[field]
        local changed = (last == nil and e[field] ~= DEFAULTS[field]) or (last ~= nil and last ~= e[field])
        if changed or (force and last ~= nil) then
            setter(ped, e[field])
            applied[field] = e[field]
        end
    end
    -- remote players see alpha/scorched/aura through the shade state bag
    Shade.SetSelf(e)
    Mods.current = e
end

-- Some modifiers only hold for the frame they are set in (move rate, no firing, wetness, walking
-- through things), so they are renewed every frame – but only while one of them is in force.
-- With only lasting modifiers on (damage taken, alpha, ...) the thread wakes twice a second,
-- just to notice a new ped after a respawn. Every push starts a fresh thread, so a modifier
-- that needs the next frame never waits for a sleeping one.
local NO_FIRE = { 24, 25, 37, 45, 47, 58, 140, 141, 142, 143, 257, 263, 264 }
local POOLS = { 'CPed', 'CVehicle' }
local generation = 0
local ghostNear, ghostScanAt = {}, 0
local function ensureFrameThread()
    generation = generation + 1
    local mine = generation
    CreateThread(function()
        while mine == generation and next(stack) ~= nil do
            local e = Mods.current or effective()
            local ped = PlayerPedId()
            if ped ~= curPed then apply(true) end
            local everyFrame = false
            if e.moveRate ~= 1.0 then
                SetPedMoveRateOverride(ped, e.moveRate)
                everyFrame = true
            end
            if e.noFire then
                DisablePlayerFiring(PlayerId(), true)
                for i = 1, #NO_FIRE do DisableControlAction(0, NO_FIRE[i], true) end
                everyFrame = true
            end
            if e.wet then
                SetPedWetnessEnabledThisFrame(ped)
                everyFrame = true
            end
            if e.ghost > 0.0 then
                everyFrame = true
                -- who is close is looked up a few times a second; the no-collision itself has to
                -- be renewed every frame, but only for those few
                local now = GetGameTimer()
                if now >= ghostScanAt then
                    ghostScanAt = now + 250
                    ghostNear = {}
                    local pos = GetEntityCoords(ped)
                    local reach = e.ghost + 3.0
                    for p = 1, #POOLS do
                        local pool = GetGamePool(POOLS[p])
                        for i = 1, #pool do
                            local ent = pool[i]
                            if ent ~= ped and #(GetEntityCoords(ent) - pos) < reach then
                                ghostNear[#ghostNear + 1] = ent
                            end
                        end
                    end
                end
                for i = 1, #ghostNear do
                    local ent = ghostNear[i]
                    if DoesEntityExist(ent) then
                        SetEntityNoCollisionEntity(ped, ent, true)
                        SetEntityNoCollisionEntity(ent, ped, true)
                    end
                end
            end
            Wait(everyFrame and 0 or 500)
        end
    end)
end

-- Multipliers handed to the game are kept inside the ranges the game accepts.
local RANGE = { alpha = { 0, 255 }, moveRate = { 0.5, 1.6 }, sprint = { 1.0, 1.49 }, defense = { 0.05, 1.0 },
                meleeDefense = { 0.05, 1.0 }, meleeDamage = { 1.0, 10.0 }, noise = { 0.0, 1.0 }, ghost = { 0.0, 15.0 } }

---Push modifiers for an owner (replaces that owner's previous set).
function Mods.Push(owner, m)
    for k, lim in pairs(RANGE) do
        if m[k] ~= nil then
            m[k] = Obt.Num(m[k], lim[1], lim[2], DEFAULTS[k])
            if k == 'alpha' then m[k] = math.floor(m[k]) end
        end
    end
    stack[owner] = m
    apply(false)
    ensureFrameThread()
end

---Remove an owner's modifiers and restore whatever remains.
function Mods.Pop(owner)
    if stack[owner] == nil then return end
    stack[owner] = nil
    apply(false)
end

function Mods.Has(owner) return stack[owner] ~= nil end

---Drop everything and force game defaults (resource stop / emergency).
function Mods.Reset()
    stack = {}
    local ped = PlayerPedId()
    for field, setter in pairs(SETTERS) do setter(ped, DEFAULTS[field]) end
    applied = {}
    SetPedMoveRateOverride(ped, 1.0)
    Shade.SetSelf(nil)
    Mods.current = nil
end

AddEventHandler('onResourceStop', function(res)
    if res == Obt.Resource then Mods.Reset() end
end)
