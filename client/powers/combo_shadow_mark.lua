-- client/powers/combo_shadow_mark.lua
-- Combination: Shadow Mark (Dominate •••, Obtenebration ••••• •) – Lore of the Clans p.125.
-- Mark a person; while the mark lasts you can Shadowstep to the shadow they stand in, at any
-- distance, with no further cost. (The book marks Dominated minions; this resource has no
-- Dominate, so you mark anyone you can target – recorded in README "Decisions".)
--   Activate on a target to mark them · [J] (rebindable) step to your mark · press again: unmark.
-- Visible in 10s: mark the dummy, walk away, press J – fade, and you step out of the shadow
-- beside it.

local MARK_KEY = 'obt_markstep'

local pending, seq = {}, 0
RegisterNetEvent('obt:markpos', function(s, c)
    local p = pending[s]
    if p then pending[s] = nil p:resolve(c) end
end)

local function serverPos(ref)
    seq = seq + 1
    local s, p = seq, promise.new()
    pending[s] = p
    TriggerServerEvent('obt:markpos', s, ref)
    SetTimeout(2500, function() if pending[s] then pending[s] = nil p:resolve(nil) end end)
    return Obt.V3(Citizen.Await(p))
end

local function markPos(ctx)
    local ped = Runner.RefPed(ctx.store.ref)
    if ped == 0 and ctx.store.localPed and DoesEntityExist(ctx.store.localPed) then ped = ctx.store.localPed end
    if ped ~= 0 and DoesEntityExist(ped) then
        return GetEntityCoords(ped), GetEntityForwardVector(ped), ped
    end
    if ctx.store.ref and not ctx.store.ref.loc then return serverPos(ctx.store.ref), nil, 0 end
    return nil
end

local function step(ctx)
    local cfg = ctx.cfg
    local pos, fwd, ped = markPos(ctx)
    if not pos then
        UI.Toast('Shadow Mark: the mark is lost.', 'warn')
        return false
    end
    local me = PlayerPedId()
    local from = GetEntityCoords(me)
    local dest = fwd and (pos - fwd * 1.3) or (pos + vector3(1.2, 0.0, 0.0))
    ctx:burst('burst', from, 1.0, 'teleport')
    DoScreenFadeOut(cfg.fadeMs)
    ctx:sleep(cfg.fadeMs)
    if IsPedInAnyVehicle(me, false) then ClearPedTasksImmediately(me) end
    SetEntityCoordsNoOffset(me, dest.x, dest.y, dest.z, false, false, false)
    RequestCollisionAtCoord(dest.x, dest.y, dest.z)
    local t = GetGameTimer() + 2500
    while not HasCollisionLoadedAroundEntity(me) and GetGameTimer() < t do Wait(50) end
    local g = Act.GroundAt(dest + vector3(0.0, 0.0, 1.0))
    SetEntityCoordsNoOffset(me, g.x, g.y, g.z + 0.05, false, false, false)
    if ped ~= 0 and DoesEntityExist(ped) then
        local d = GetEntityCoords(ped) - g
        SetEntityHeading(me, GetHeadingFromVector_2d(d.x, d.y))
    end
    SetGameplayCamRelativeHeading(0.0)
    DoScreenFadeIn(cfg.fadeMs)
    ctx:burst('appear', g, 1.0)
    Screen.Postfx(Config.Screen.teleportPostfx, 0)
    ctx.store.steps = (ctx.store.steps or 0) + 1
    ctx.store.moved = #(g - from)
    return true
end

RegisterCommand(MARK_KEY, function()
    local ctx = Runner.active.ShadowMark
    if ctx then ctx.store.stepRequested = true end
end, false)
RegisterKeyMapping(MARK_KEY, 'Obtenebration: Shadowstep to your Shadow Mark', 'keyboard', 'J')

RegisterPower({
    id = 'ShadowMark', label = 'Shadow Mark', dots = 6, combo = 'Dominate •••',
    icon = 'mark', order = 106, toggle = true,
    description = 'Mark a person. While the mark lasts, press J to Shadowstep to their side from any distance.',
    targeting = 'ped',

    onStart = function(ctx)
        local v = ctx.target.ped
        if not v or not DoesEntityExist(v) then return ctx:finish('no_target') end
        ctx.store.ref = Runner.PedRef(v)
        ctx.store.localPed = v
        ctx.store.nextStep = 0
        ctx:burst('hit', GetEntityCoords(v), 0.7, 'hit')
        ctx:fxBone('wisp', v, Bones.lFoot, 0.4)
        ctx:on(function()
            if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(ctx.cfg.fadeMs) end
        end)
        ctx:hint({ '[J] Shadowstep to your mark', 'Press the power again to release the mark' })
        UI.Toast('Shadow Mark placed. Press J to step to them from anywhere.', 'success')
        if ctx.auto then ctx.store.stepRequested = true end   -- self-test exercises the step too
    end,

    onTick = function(ctx)
        local st = ctx.store
        local v = Runner.RefPed(st.ref)
        if v == 0 then v = st.localPed end
        if v and v ~= 0 and DoesEntityExist(v) then
            if IsPedDeadOrDying(v, true) then
                UI.Toast('Shadow Mark: your mark has died.', 'warn')
                return false
            end
            local c = GetEntityCoords(v)
            if #(c - GetEntityCoords(ctx.ped)) < 120.0 then
                local t = ctx:elapsed()
                Draw.Ring(c - vector3(0.0, 0.0, 0.96), 0.55, { 120, 40, 170, 150 }, t * 50.0)
                Draw.Chevron(c + vector3(0.0, 0.0, 1.3 + math.sin(t * 3.0) * 0.06), 0.25, { 120, 40, 170, 160 })
            end
        end
        if st.stepRequested then
            st.stepRequested = false
            if GetGameTimer() < st.nextStep then
                Sfx.Play('deny')
            else
                st.nextStep = GetGameTimer() + math.floor(ctx.cfg.stepCooldown * 1000)
                if not step(ctx) then return false end
            end
        end
    end,

    verify = function(ctx)
        if not ctx.store.ref then return false, 'no target (spawn one with /obt_tp)' end
        if ctx.auto and (ctx.store.steps or 0) < 1 then return false, 'mark placed but step failed' end
        return true, ('mark placed, stepped %.1f m'):format(ctx.store.moved or 0)
    end,
})
