-- client/powers/black_metamorphosis.lua
-- •••• Black Metamorphosis – your body blackens into living shadow armour. Tentacles sprout from
-- your back; you take far less damage and hit far harder. [H] lashes every tentacle forward,
-- hurling everyone in front of you.
-- Visible in 10s: charred, dark-tinted body with an aura, four tentacles swaying behind you;
-- press H near a dummy and it is thrown.

local function backTentacles(ped, n, t, lashK, lashRange)
    local f = GetEntityForwardVector(ped)
    local r = vector3(f.y, -f.x, 0.0)
    local up = vector3(0.0, 0.0, 1.0)
    local spine = GetPedBoneCoords(ped, Bones.spine3, 0.0, 0.0, 0.0)
    for i = 1, n do
        local side = (i - (n + 1) / 2) / math.max(1, (n - 1) / 2) -- -1..1
        local base = spine - f * 0.16 + r * side * 0.14 + up * 0.05 * math.abs(side)
        local idle = base - f * 1.1 + r * side * 0.9 + up * (0.7 + math.sin(t * 2.0 + i) * 0.25)
        local strike = base + f * (lashRange * 0.75) + r * side * 1.6 + up * (math.sin(i) * 0.3)
        local tip = idle + (strike - idle) * lashK
        Draw.Tentacle(base, tip, t, {
            seg = 12, r0 = 0.11, r1 = 0.035, sway = 0.25 * (1.0 - lashK) + 0.05,
            phase = i * 2.1, lift = 0.5, accentEvery = 4,
        })
    end
end

RegisterPower({
    id = 'BlackMetamorphosis', label = 'Black Metamorphosis', dots = 4, icon = 'metamorph',
    description = 'Become armoured in living shadow: take 40% damage, hit 2.5x harder, and lash foes with tentacles (H).',
    targeting = 'none', toggle = true,

    onStart = function(ctx)
        local cfg, ped = ctx.cfg, ctx.ped
        ctx:mods({
            alpha = cfg.alpha, scorched = true, wet = true, shadeFx = 'aura',
            defense = cfg.damageTaken, meleeDefense = cfg.damageTaken, meleeDamage = cfg.meleeDamage,
        })
        ctx:fxBone('aura', ped, Bones.spine, 0.9)
        ctx:fxBone('wisp', ped, Bones.lHand, 0.6)
        ctx:fxBone('wisp', ped, Bones.rHand, 0.6)
        ctx:burst('appear', GetEntityCoords(ped), 1.0)
        Screen.Postfx('BeastTransition', 900)
        Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.2)
        Sfx.Play('land')
        ctx.store.lashAt = -1e9
        ctx.store.lashes = 0
        ctx:relay('start', { n = cfg.tentacles })
        ctx:hint({ '[H] Tentacle lash', 'Damage taken x' .. cfg.damageTaken .. ' · melee x' .. cfg.meleeDamage })
    end,

    onTick = function(ctx)
        local cfg, ped, st = ctx.cfg, ctx.ped, ctx.store
        local t = ctx:elapsed()
        local now = GetGameTimer()

        -- lash input (on foot only)
        if not IsPedInAnyVehicle(ped, false) then
            DisableControlAction(0, Config.Keys.lash, true)
            if IsDisabledControlJustPressed(0, Config.Keys.lash) then
                if now - st.lashAt >= cfg.lashCooldown * 1000 then
                    st.lashAt = now
                    st.lashes = st.lashes + 1
                    Act.Anim(ped, 'melee@unarmed@streamed_variations', 'plyr_takedown_front_slap', 48, 900)
                    Sfx.Play('lash')
                    ctx:relay('lash', {})
                    local pos = GetEntityCoords(ped)
                    local f = GetEntityForwardVector(ped)
                    local cosCone = math.cos(math.rad(cfg.lashConeDeg / 2))
                    for _, victim in ipairs(Act.PedsNear(pos, cfg.lashRange, true)) do
                        local d = GetEntityCoords(victim) - pos
                        local l = #d
                        if l < 0.5 or (d.x * f.x + d.y * f.y) / l >= cosCone then
                            ctx:act(victim, 'blast', { amt = cfg.lashDamage, force = cfg.lashForce, from = Obt.T3(pos) })
                            ctx:burst('hit', GetEntityCoords(victim), 0.8)
                            st.hits = (st.hits or 0) + 1
                        end
                    end
                    Screen.Shake('SMALL_EXPLOSION_SHAKE', 0.15)
                else
                    Sfx.Play('deny')
                end
            end
        end

        -- V20: the demonic shape terrifies mortals (Courage roll) – nearby NPCs flee
        if cfg.fearRadius > 0 and now >= (st.nextFear or 0) then
            st.nextFear = now + 2000
            for _, npc in ipairs(Act.PedsNear(GetEntityCoords(ped), cfg.fearRadius, false)) do
                ctx:act(npc, 'flee', { ms = 5000 })
            end
        end

        -- tentacle animation: fast strike out, slower return
        local since = (now - st.lashAt) / 1000.0
        local k = 0.0
        if since < 0.12 then k = since / 0.12 elseif since < 0.55 then k = 1.0 - (since - 0.12) / 0.43 end
        backTentacles(ped, cfg.tentacles, t, Obt.Smooth(math.max(0.0, k)), cfg.lashRange)
    end,

    verify = function(ctx)
        local a = GetEntityAlpha(ctx.ped)
        if a >= 255 then return false, 'body alpha not applied' end
        return true, ('body darkened (alpha %d), aura on'):format(a)
    end,

    remote = {
        start = function(r, data) r.store.n = tonumber(data.n) or 4 r.store.lashAt = -1e9 end,
        lash = function(r) r.store.lashAt = GetGameTimer() end,
        tick = function(r)
            local ped = r:ped()
            if ped == 0 or not DoesEntityExist(ped) then return end
            local since = (GetGameTimer() - r.store.lashAt) / 1000.0
            local k = 0.0
            if since < 0.12 then k = since / 0.12 elseif since < 0.55 then k = 1.0 - (since - 0.12) / 0.43 end
            backTentacles(ped, r.store.n, r:elapsed(), Obt.Smooth(math.max(0.0, k)), Obt.PowerCfg('BlackMetamorphosis').lashRange)
        end,
    },
})
