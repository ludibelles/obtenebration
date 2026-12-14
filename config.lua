--[[
    Obtenebration – standalone configuration
    ---------------------------------------------------------------------------
    Everything you might want to tweak lives here. Values are plain numbers,
    so change them and `restart obtenebration` (or `ensure`) to try again.

    Units: distances in metres, times in seconds unless noted (ms = milliseconds),
    damage in GTA health points (a player has 200 max, 100 = dead).
]]

Config = {}

-------------------------------------------------------------------------------
-- Modes
-------------------------------------------------------------------------------

-- Dev mode: every power unlocked, no blood cost, no cooldowns, and every dev
-- command (/obt_all, /obt_fx, /obt_debug, /obt_tp, /obt_stop) works without ACE.
-- Set to false for a live server.
Config.DevMode = true

-- Optional built-in Blood meter (OFF by default). When true, each power costs
-- `blood` points from a server-side pool that regenerates slowly.
-- NOTE: with DevMode = true, costs are waived and the meter is hidden –
-- set DevMode = false to see blood actually drain.
Config.UseBlood = false
Config.Blood = {
    max          = 20,     -- pool size
    start        = 20,     -- value on join
    regenAmount  = 1,      -- points regained per tick
    regenSeconds = 6,      -- seconds between regen ticks
}

-- Access when DevMode = false.
--   'all' = everyone can use every power
--   'ace' = player needs ACE `obtenebration.use` (or `obtenebration.power.<Id>` per power)
Config.Access = {
    mode   = 'all',
    devAce = 'obtenebration.dev',   -- ACE that unlocks dev commands when DevMode = false
}

-- Optional integration hooks (default: none). Each runs on the side noted.
-- Return false from server onActivate to veto an activation.
--   onActivate(info)   info = { side='client'|'server', source=?, id=powerId, data=? }
--   onDeactivate(info) info = { side, source, id, reason }
Config.Hooks = {
    -- onActivate   = function(info) end,
    -- onDeactivate = function(info) end,
}

-- Powers listed here are removed from the menu and refused by the server.
Config.DisabledPowers = {
}

-------------------------------------------------------------------------------
-- Controls (GTA control indices – https://docs.fivem.net/docs/game-references/controls/)
-------------------------------------------------------------------------------
Config.Menu = {
    command = 'obt',      -- /obt toggles the wheel
    key     = 'F6',       -- default keyboard binding (rebind in Settings > Key Bindings > FiveM)
}

Config.Keys = {
    confirm  = 38,   -- E            confirm target / exit camera powers
    confirm2 = 24,   -- Left mouse   also confirms a target
    cancel   = 194,  -- Backspace    cancel targeting / leave camera powers
    cancel2  = 200,  -- Esc          also cancels (pause menu is suppressed while targeting)
    move     = 47,   -- G (hold)     Shroud of Night: drag the cloud toward your crosshair
    release  = 73,   -- X            Arms of the Abyss: release every grabbed victim
    lash     = 74,   -- H            Black Metamorphosis: tentacle lash
    struggle = 22,   -- Space        victims mash this to break free
}

-- Number-key hotbar (rebindable: Settings > Key Bindings > FiveM > "Obtenebration slot N").
Config.Hotbar = {
    enabled          = true,
    blockWeaponKeys  = true,   -- stop 1-9 from also switching weapons while the hotbar is on
    slots = {
        'ShadowPlay', 'Shadowstep', 'ShroudOfNight', 'ArmsOfAbyss', 'TenebrousForm',
        'DarknessWithin', 'Oubliette', 'ShadowTwin', 'AhrimansDemesne',
    },
}

Config.Targeting = {
    timeout       = 20,      -- seconds before an unconfirmed target selection cancels itself
    pedConeDeg    = 7.0,     -- how close to the crosshair a ped must be to be picked
}

-------------------------------------------------------------------------------
-- UI
-------------------------------------------------------------------------------
Config.UI = {
    reducedEffects = false,  -- lighter NUI animation, softer screen effects and shakes
    volume         = 0.5,    -- NUI synth sound volume 0..1 (game sounds use game volume)
    showHotbar     = true,
    showTray       = true,
    accent         = '#7b1fa2', -- accent colour used by the NUI
}

-------------------------------------------------------------------------------
-- Network sync
-------------------------------------------------------------------------------
Config.Sync = {
    radius = 200.0,          -- other players within this radius of the caster see the visuals
}

-- Server-side sanity limits for client-reported data.
Config.Security = {
    rangeTolerance  = 8.0,   -- extra metres allowed on top of a power's range (latency)
    maxActionRange  = 150.0, -- max caster->victim distance for any damage/control action
    maxDamage       = 250,   -- clamp per damage action
    maxHoldSeconds  = 30,    -- clamp for freeze / grab durations
    actionsPerSec   = 40,    -- per-player rate limit for damage/control actions
    relaysPerSec    = 25,    -- per-player rate limit for visual relays
    recentCastGrace = 10,    -- seconds after a power ends during which actions are still accepted
}

-------------------------------------------------------------------------------
-- Visual effects
-------------------------------------------------------------------------------
-- Every effect "slot" is a chain of candidates tried in order. The first pair that
-- loads AND starts is cached. Names were checked against the GTA V ptfx dump; the
-- `scr_sum2_hal` / `scr_srr_hal` / `scr_xt_trip` assets are from newer DLC and need a
-- recent `sv_enforceGameBuild` – on older builds they fail and the next candidate wins.
-- If every candidate fails a DrawMarker fallback is used, so something is always visible.
-- Use /obt_fx in game to test pairs.
--   tint = true → recoloured with Config.FX.tint (only works on some effects)
Config.FX = {
    tint      = { 0.06, 0.0, 0.10 },  -- r,g,b 0..1 for tintable smoke (near-black violet)
    maxLooped = 64,                   -- hard cap on simultaneous looped handles
    maxScale  = 4.0,
    loadTimeout = 1500,               -- ms to wait for an asset before trying the next candidate
    slots = {
        -- small wisps bound to bones (Shadow Play)
        wisp = { looped = true, list = {
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_weak_greyblack', scale = 0.6 },
            { 'core', 'ent_anim_cig_smoke', tint = true, scale = 2.5 },
            { 'core', 'ent_amb_generator_smoke', tint = true, scale = 0.25 },
        } },
        -- body aura (Black Metamorphosis, twin, remote auras)
        aura = { looped = true, list = {
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_weak_greyblack', scale = 1.0 },
            { 'core', 'ent_amb_generator_smoke', tint = true, scale = 0.45 },
            { 'core', 'exp_grd_bzgas_smoke', tint = true, scale = 0.2 },
        } },
        -- dense cloud (Tenebrous Form body, Shroud core, Watchtower body)
        cloud = { looped = true, list = {
            { 'scr_srr_hal', 'scr_srr_hal_ghost_haze', scale = 1.0 },
            { 'core', 'ent_amb_fbi_smoke_linger_hvy', tint = true, scale = 0.35 },
            { 'core', 'exp_grd_bzgas_smoke', tint = true, scale = 0.4 },
        } },
        -- trailing smoke (Tenebrous Form feet)
        trail = { looped = true, list = {
            { 'scr_sum2_hal', 'scr_sum2_hal_bike_wheel_flame_greyblack', scale = 1.0 },
            { 'scr_ba_bb', 'scr_ba_bb_plane_smoke_trail', tint = true, scale = 0.6 },
            { 'scr_ar_planes', 'scr_ar_trail_smoke', tint = true, scale = 0.6 },
            { 'core', 'veh_exhaust_truck_rig', tint = true, scale = 1.5 },
        } },
        -- low black flames (Arms of the Abyss anchor)
        flame = { looped = true, list = {
            { 'scr_sum2_hal', 'scr_sum2_hal_bike_flames_greyblack', scale = 1.0 },
            { 'scr_ba_bb', 'scr_ba_bb_plane_smoke_trail', tint = true, scale = 0.8 },
            { 'core', 'veh_exhaust_truck_rig', tint = true, scale = 2.0 },
        } },
        -- creeping ground mist (Arms anchor, Lair, Oubliette floor)
        mist = { looped = true, list = {
            { 'core', 'ent_amb_fbi_smoke_creep', tint = true, scale = 1.0 },
            { 'core', 'ent_amb_dry_ice_area', tint = true, scale = 1.0 },
            { 'core', 'ent_amb_cold_air_floor', tint = true, scale = 1.0 },
        } },
        -- rising column (Oubliette, Ahriman channel)
        column = { looped = true, list = {
            { 'core', 'ent_amb_smoke_foundry', tint = true, scale = 0.6 },
            { 'core', 'ent_amb_generator_smoke', tint = true, scale = 1.0 },
            { 'core', 'exp_grd_bzgas_smoke', tint = true, scale = 0.5 },
        } },
        -- one-shot puff (vanish)
        burst = { looped = false, list = {
            { 'scr_xt_trip', 'scr_xt_vanish_smoke', scale = 1.0 },
            { 'scr_powerplay', 'scr_powerplay_beast_vanish', tint = true, scale = 1.0 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 1.0 },
        } },
        -- one-shot puff (appear)
        appear = { looped = false, list = {
            { 'scr_xt_trip', 'scr_xt_appear_smoke', scale = 1.0 },
            { 'scr_powerplay', 'scr_powerplay_beast_appear', tint = true, scale = 1.0 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 1.0 },
        } },
        -- small hit puff
        hit = { looped = false, list = {
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_death_greyblack', scale = 0.5 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 0.35 },
        } },
        -- huge detonation (Ahriman)
        blast = { looped = false, list = {
            { 'scr_xm_orbital', 'scr_xm_orbital_blast', tint = true, scale = 0.6 },
            { 'scr_powerplay', 'scr_powerplay_beast_appear', tint = true, scale = 4.0 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 4.0 },
        } },
    },
}

-- DrawMarker colours (r, g, b, a) used for procedural visuals.
Config.Draw = {
    shadow    = { 6, 2, 10, 215 },     -- tentacles, spheres
    shadowSoft= { 10, 4, 16, 120 },
    accent    = { 110, 20, 150, 170 }, -- violet rim light
    danger    = { 170, 20, 40, 190 },  -- warnings / Ahriman ring
    target    = { 160, 60, 220, 190 }, -- targeting reticle
    sphereScale = 1.0,                 -- DrawMarker sphere (type 28) scale per metre of radius. If spheres look half-size in game, set 2.0
}

-- Native game sounds: { soundName, soundSet }. Every pair is present in the GTA V
-- sound dump; DLC sets may stay silent on some builds. Set a key to false to mute it.
-- The NUI also plays its own local synthesized cues, so there is always feedback.
Config.Sounds = {
    activate   = { 'Short_Transition_In',  'PLAYER_SWITCH_CUSTOM_SOUNDSET' },
    deactivate = { 'Short_Transition_Out', 'PLAYER_SWITCH_CUSTOM_SOUNDSET' },
    deny       = { 'ERROR',  'HUD_FRONTEND_DEFAULT_SOUNDSET' },
    select     = { 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET' },
    confirm    = { 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET' },
    teleport   = { 'Whoosh_1s_L_to_R', 'MP_LOBBY_SOUNDS' },
    hit        = { 'Hit_In', 'PLAYER_SWITCH_CUSTOM_SOUNDSET' },
    impact     = { 'MP_Impact', 'WastedSounds' },
    flash      = { 'MP_Flash', 'WastedSounds' },
    camIn      = { 'FocusIn',  'HintCamSounds' },
    camOut     = { 'FocusOut', 'HintCamSounds' },
    visionOn   = { 'Thermal_On',  'CAR_STEAL_2_SOUNDSET' },
    visionOff  = { 'Thermal_Off', 'CAR_STEAL_2_SOUNDSET' },
    tick       = { 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET' },
    lash       = { 'Beast_Attack', 'DLC_AR_Beast_Soundset' },
    land       = { 'Beast_Jump_Land', 'DLC_AR_Beast_Soundset' },
    heartbeat  = { 'Hunted_Heartbeat', 'Halloween_Adversary_Sounds' },
}

-- Screen effects. Timecycle and post-fx names were checked against the GTA V dumps.
-- If a timecycle fails to apply, an NUI vignette is used instead.
Config.Screen = {
    activatePostfx = 'FocusIn',
    teleportPostfx = 'SwitchShortNeutralIn',
    blastPostfx    = 'ExplosionJosh3',
}

-------------------------------------------------------------------------------
-- Defaults applied to every power (and to new powers you add without a config block)
-------------------------------------------------------------------------------
Config.PowerDefaults = {
    duration = 30,     -- seconds; 0 = until toggled off
    cooldown = 5,      -- seconds (ignored in DevMode)
    blood    = 1,      -- cost when Config.UseBlood (ignored in DevMode)
    range    = 50.0,   -- max target distance the server accepts
}

-------------------------------------------------------------------------------
-- Powers
-------------------------------------------------------------------------------
Config.Powers = {

    -- • Shadow Play (V20 p.188): dark wisps cling to you; you become quiet, ignored and frightening.
    ShadowPlay = {
        duration = 120, cooldown = 10, blood = 1,
        radius          = 14.0,   -- NPCs inside flee and lose accuracy
        npcAccuracy     = 5,      -- 0-100 accuracy for frightened NPCs
        fleeMs          = 8000,
        noise           = 0.05,   -- player noise multiplier (1.0 = normal)
        everyoneIgnore  = true,   -- AI ignores you entirely (strong stealth)
    },

    -- •• Shroud of Night (V20 p.189): a sphere of absolute darkness at the aimed point.
    ShroudOfNight = {
        duration = 45, cooldown = 15, blood = 1, range = 50.0,
        radius       = 7.0,
        moveSpeed    = 5.0,       -- m/s while holding the move key
        darkness     = 1.0,       -- timecycle strength inside (0..1)
        timecycle    = 'superDARK',
        npcAccuracy  = 2,
        casterImmune = false,     -- false so you can walk in and see the effect yourself
        npcsFlee     = true,      -- V20: mortals inside panic and flee
    },

    -- ••• Arms of the Abyss (V20 p.189): tentacles erupt in front of you and constrict anyone near.
    ArmsOfAbyss = {
        duration = 25, cooldown = 20, blood = 2, range = 30.0,
        anchorDistance = 3.0,     -- metres in front of you where they erupt
        tentacles      = 4,
        length         = 3.2,     -- idle tentacle height
        reach          = 9.0,     -- grab radius around the anchor
        dps            = 7,       -- constriction damage per second
        grabSeconds    = 10,
        struggleTaps   = 14,      -- presses a grabbed PLAYER needs to break free
        regrabDelay    = 4,
    },

    -- •••• Black Metamorphosis (V20 p.189-190): blackened, shadow-armoured body with tentacle lash.
    BlackMetamorphosis = {
        duration = 60, cooldown = 30, blood = 2,
        alpha         = 225,
        damageTaken   = 0.4,      -- weapon/melee defense modifier (0.4 = take 40%)
        meleeDamage   = 2.5,      -- your melee damage multiplier
        lashDamage    = 35,
        lashRange     = 6.0,
        lashConeDeg   = 70,
        lashForce     = 14.0,
        lashCooldown  = 1.2,
        tentacles     = 4,
        fearRadius    = 8.0,      -- V20: NPCs this close flee in terror (0 = off)
    },

    -- ••••• Tenebrous Form (V20 p.190): become living shadow – invulnerable, fast, unarmed.
    TenebrousForm = {
        duration = 45, cooldown = 20, blood = 3,
        alpha       = 35,
        moveRate    = 1.35,       -- animation/move rate override
        sprint      = 1.49,       -- run/sprint multiplier (GTA max 1.49)
        ghostRadius = 6.0,        -- peds/vehicles in this radius never collide with you
        everyoneIgnore = true,
        timecycle   = 'DrivingFocusDark',
    },

    -- ••••• • The Darkness Within (V20 p.191): a stream of shadow drains a target's life into you.
    DarknessWithin = {
        duration = 12, cooldown = 15, blood = 1, range = 25.0,
        breakRange = 32.0,        -- link breaks beyond this
        dps        = 12,
        healRatio  = 0.5,         -- caster heals this fraction of damage dealt (V20: half)
        breakOnDamage = false,    -- V20: the darkness returns if you are attacked (off: easier to test)
        tick       = 0.5,
    },

    -- ••••• • Shadow Perspective (Lore of the Clans p.124): shift your senses to a shadow in sight.
    ShadowPerspective = {
        duration = 60, cooldown = 10, blood = 1, range = 80.0,
        height    = 1.4,          -- camera height above the aimed point
        timecycle = 'NG_filmnoir_BW01',
        bodyAlpha = 150,
        returnOnDamage = false,   -- book: she would not feel an attack on her body. true = snap back when hurt
    },

    -- ••••• • Shadowstep (V20 p.191): step through shadow to the aimed point – or pull an aimed ped to you.
    Shadowstep = {
        duration = 0, cooldown = 4, blood = 0, range = 30.0,
        pullOnPed = true,         -- aiming at a ped pulls them to you instead
        fadeMs    = 140,
    },

    -- ••••• •• Shadow Lair (Lore of the Clans p.124): pause mid-Shadowstep in the void.
    ShadowLair = {
        duration = 30, cooldown = 15, blood = 1, range = 30.0,  -- range: where you may emerge (as Shadowstep)
        timecycle = 'LostTimeDark',
    },

    -- ••••• •• Shadow Twin (V20 p.191): a living shadow clone that fights for you.
    ShadowTwin = {
        duration = 90, cooldown = 30, blood = 2,
        health   = 300,
        alpha    = 170,
        weapon   = 'WEAPON_KNIFE',
        accuracy = 60,
        backlash = 30,            -- damage the caster takes when the twin dies
        leash    = 40.0,          -- twin teleports back beyond this distance
    },

    -- ••••• ••• Oubliette (V20 p.192): imprison a target inside a shadow cell; they suffocate.
    Oubliette = {
        duration = 15, cooldown = 20, blood = 2, range = 30.0,
        dps        = 4,
        cageRadius = 1.1,
        timecycle  = 'fp_vig_black', -- what the victim sees
    },

    -- ••••• ••• Shadow Watchtower (Lore of the Clans p.124): merge with a shadow; shift between shadows.
    ShadowWatchtower = {
        duration = 60, cooldown = 20, blood = 3,
        alpha      = 25,          -- "an indistinct shadow"
        shiftRange = 25.0,        -- how far away the next shadow may be
        timecycle  = 'glasses_Darkblue',
        tcStrength = 0.5,
    },

    -- ••••• •••• Ahriman's Demesne (V20 p.192): channel, then detonate a storm of shadow.
    AhrimansDemesne = {
        duration = 0, cooldown = 45, blood = 4,
        channel        = 3.0,     -- seconds of channel
        radius         = 16.0,
        damage         = 150,     -- at the centre; falls off to 50% at the edge
        vehicleDamage  = 650.0,   -- engine/body health removed from vehicles
        force          = 22.0,
        affectCaster   = false,
        explosions     = false,   -- true = also spawn real (damaging) explosions on vehicles
    },

    ---------------------------------------------------------------------------
    -- Combination Disciplines (Lore of the Clans p.124-125)
    ---------------------------------------------------------------------------

    -- Fear of the Dark (Presence ••, Obtenebration ••): shapes in the shadows terrify people nearby.
    FearOfTheDark = {
        duration = 10, cooldown = 20, blood = 1,
        radius     = 15.0,
        maxTargets = 5,           -- the book: one person per success
    },

    -- Armor of the Abyss (Obtenebration •••, Fortitude •••): a suit of hardened shadow.
    ArmorOfTheAbyss = {
        duration = 60, cooldown = 30, blood = 1,
        damageTaken = 0.35,       -- weapon/melee damage multiplier while armoured
        alpha       = 235,
    },

    -- Shroud of Absence (Obfuscate •••, Obtenebration •••): an area no one looks at.
    ShroudOfAbsence = {
        duration = 120, cooldown = 30, blood = 1, range = 30.0,
        radius    = 1.8,          -- the book: about ten feet / 3 m across
        moveSpeed = 1.4,          -- walking pace (m/s) while holding the move key
    },

    -- Shadow Mark (Dominate •••, Obtenebration ••••• •): Shadowstep to a marked person anywhere.
    ShadowMark = {
        duration = 600, cooldown = 10, blood = 1, range = 30.0,
        fadeMs       = 220,
        stepCooldown = 3.0,       -- seconds between steps (the book: no extra cost per step)
    },
}

-------------------------------------------------------------------------------
-- Dev tools
-------------------------------------------------------------------------------
Config.Dev = {
    dummyModel  = 'a_m_y_business_01',
    dummyHealth = 1000,
    maxDummies  = 3,
    selfTestHold = 1.6,        -- seconds each power stays up during /obt_all
}
