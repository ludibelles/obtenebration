-- client/powers/combo_shroud_of_absence.lua
-- Combination: Shroud of Absence (Obfuscate •••, Obtenebration •••) – Lore of the Clans p.125.
-- A variant of Shroud of Night: not darkness, but an area nobody looks at. Everything inside is
-- simply ignored – effectively invisible – to anyone outside. It moves at walking pace.
-- Gameplay: on every client outside the area, people and vehicles inside are not rendered; the
-- AI ignores a player standing inside. Only the caster sees a faint outline of the area.
-- Hold [G] to walk the area toward your crosshair.
-- Visible in 10s: place it on the dummy – the dummy vanishes for you while you stand outside,
-- and reappears when you step in (you are inside, so you see what's in there).

local POOLS = { 'CPed', 'CVehicle' }
local EMPTY = {}

-- what stands inside the zone right now (looked up three times a second, see apply)
local function scan(center, radius)
    local list = {}
    for p = 1, #POOLS do
        local pool = GetGamePool(POOLS[p])
        for i = 1, #pool do
            local e = pool[i]
            if #(GetEntityCoords(e) - center) <= radius then list[#list + 1] = e end
        end
    end
    return list
end

-- per-frame: hide what's inside unless we are inside; AI ignores us while inside
local function apply(st, owner, center, radius)
    local me = PlayerPedId()
    local now = GetGameTimer()
    if now >= (st.nextScan or 0) then
        st.nextScan = now + 300
        st.inside = scan(center, radius)
        local amIn = #(GetEntityCoords(me) - center) <= radius
        if amIn ~= st.amIn then
            st.amIn = amIn
            if amIn then Mods.Push(owner .. ':in', { ignored = true, notTargetable = true })
            else Mods.Pop(owner .. ':in') end
        end
    end
    if st.amIn then return end
    -- hiding only lasts for the frame it is asked in, so this part is per frame
    local inside = st.inside or EMPTY
    for i = 1, #inside do
        local e = inside[i]
        if e ~= me and DoesEntityExist(e) then SetEntityLocallyInvisible(e) end
    end
end

local function release(st, owner)
    if st.amIn then Mods.Pop(owner .. ':in') end
    st.amIn = false
end

RegisterPower({
    id = 'ShroudOfAbsence', label = 'Shroud of Absence', dots = 3, combo = 'Obfuscate •••',
    icon = 'absence', order = 104,
    description = 'Cloak an area so that no one looks at it: everything inside is ignored and unseen from outside. Hold G to move it.',
    targeting = 'ground', previewRadius = 1.8,

    onStart = function(ctx)
        local cfg = ctx.cfg
        ctx.store.center = ctx.target.coords + vector3(0.0, 0.0, 0.9)
        ctx.store.nextRelay = 0
        ctx:relay('start', { c = Obt.T3(ctx.store.center), r = cfg.radius })
        Sfx.Play('visionOn')
        ctx:on(function() release(ctx.store, ctx.key) end)
        ctx:hint({ '[G] hold – walk the shroud toward your crosshair', 'Inside it, no one outside sees you' })
    end,

    onTick = function(ctx, dt)
        local cfg, st = ctx.cfg, ctx.store
        if IsControlPressed(0, Config.Keys.move) or IsDisabledControlPressed(0, Config.Keys.move) then
            local hit, p = Targeting.Ray(GetGameplayCamCoord(), GetGameplayCamRot(2), cfg.range + 20.0, 1 + 16, ctx.ped)
            if hit and p then
                local goal = p + vector3(0.0, 0.0, 0.9)
                local d = goal - st.center
                local l = #d
                if l > 0.1 then
                    local nc = st.center + d / l * math.min(l, cfg.moveSpeed * dt)
                    if #(nc - GetEntityCoords(ctx.ped)) <= cfg.range then st.center = nc end
                end
            end
            if GetGameTimer() > st.nextRelay then
                st.nextRelay = GetGameTimer() + 250
                ctx:relay('move', { c = Obt.T3(st.center) })
            end
        end
        -- only the caster perceives the edge of the shroud
        local t = ctx:elapsed()
        local g = st.center - vector3(0.0, 0.0, 0.88)
        Draw.Ring(g, cfg.radius, { 150, 120, 200, 70 }, t * 25.0)
        Draw.Ring(g + vector3(0.0, 0.0, 0.02), cfg.radius * 0.97, { 90, 60, 140, 40 }, -t * 25.0)
        apply(st, ctx.key, st.center, cfg.radius)
    end,

    verify = function(ctx)
        if not ctx.store.center then return false, 'no area' end
        return true, ('area cloaked, %d thing(s) hidden inside'):format(#(ctx.store.inside or {}))
    end,

    remote = {
        start = function(r, data)
            r.store.center = Obt.V3(data.c)
            r.store.radius = Obt.Num(data.r, 0.5, 10.0, 1.8)
        end,
        move = function(r, data) r.store.center = Obt.V3(data.c) or r.store.center end,
        tick = function(r)
            if r.store.center then apply(r.store, r.key, r.store.center, r.store.radius) end
        end,
        stop = function(r) release(r.store, r.key) end,
    },
})
