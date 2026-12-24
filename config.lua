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
    -- Server side. Return a player's dots, or nil to use Config.Dots. Called when they join and
    -- whenever exports.obtenebration:RefreshDots(playerId) is called.
    -- getDots = function(playerId) return { Obtenebration = 4, Fortitude = 2 } end,
}

-- Powers listed here are removed from the menu and refused by the server.
Config.DisabledPowers = {
}

-- Discipline dots. This resource keeps no character sheet, so these are the dots every player
-- is taken to have. Armor of the Abyss scales with them.
-- To give each player their own dots from your character system, call from a server script:
--     exports.obtenebration:SetDots(playerId, { Obtenebration = 4, Fortitude = 2 })
-- or fill in Config.Hooks.getDots below. /obt_dots <obtenebration> <fortitude> sets your own (dev).
Config.Dots = {
    Obtenebration = 5,
    Fortitude     = 5,
    max           = 10,   -- no discipline counts for more than this
}

-- Which peds the area powers may touch (tentacles, fear, the Shroud, the lash).
-- These exist to prevent glitches: human animations break on animals, and frightening or
-- throwing someone who is sitting in a moving vehicle leaves them in a broken state.
Config.Peds = {
    animals    = false,   -- false = animals are ignored
    inVehicles = false,   -- false = fear, the lash, the Shroud and Shadowstep's drag leave people sitting in
                          -- vehicles alone. Arms of the Abyss has its own switch: Config.Powers.ArmsOfAbyss.vehicles
    scripted   = true,    -- peds spawned by other resources (shopkeepers, job NPCs). false = they are ignored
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
    move     = 47,   -- G (hold)     Shroud of Absence: walk the area toward your crosshair
    release  = 73,   -- X            Arms of the Abyss: release every grabbed victim
    lash     = 74,   -- H            Black Metamorphosis: tentacle lash
    struggle = 22,   -- Space        victims mash this to break free
}

-- Number-key hotbar (rebindable: Settings > Key Bindings > FiveM > "Obtenebration slot N").
Config.Hotbar = {
    enabled          = true,
    blockWeaponKeys  = true,   -- stop 1-9 from also switching weapons. true = only for players who use their
                               -- powers (from their first power until blockMinutes after the last; the very
                               -- first key press may still switch weapon once). 'always' = for everyone, all
                               -- the time (costs every player a few calls every frame). false = never.
    blockMinutes     = 10,
    slots = {
        'ShadowPlay', 'Shadowstep', 'ShroudOfNight', 'ArmsOfAbyss', 'BlackMetamorphosis',
        'TenebrousForm', 'ArmorOfTheAbyss', 'FearOfTheDark', 'ShroudOfAbsence',
    },
}

Config.Targeting = {
    timeout       = 20,      -- seconds before an unconfirmed target selection cancels itself
    pedConeDeg    = 7.0,     -- how close to the crosshair a ped must be to be picked
    scanMs        = 60,      -- ms between two looks at what is under the crosshair while aiming (0 = every frame)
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
    maxHoldSeconds  = 30,    -- clamp for how long a grab can hold someone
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
-- If every candidate fails, wisps of smoke are drawn instead, so something is always visible.
-- Use /obt_fx in game to test pairs.
--   tint = true     → recoloured with Config.FX.tint (only works on some effects)
--   streamed = true → the "arcane" particles the werewolf-spellcraft resource streams
--                     (rnt_mg_arcane / rnt_aw_arcane: the violet lights, sigils and void).
--                     They are NOT part of this resource: they play while a resource on your
--                     server streams them, and every slot falls back to the game's own effects
--                     when none does. Config.FX.streamed = false never uses them.
Config.FX = {
    tint      = { 0.06, 0.0, 0.10 },  -- r,g,b 0..1 for tintable smoke (near-black violet)
    streamed  = true,                 -- use the arcane lights and sigils another resource streams (see above)
    maxLooped = 64,                   -- hard cap on simultaneous looped handles
    maxScale  = 4.0,
    loadTimeout = 1500,               -- ms to wait for an asset before trying the next candidate
    slots = {
        -- small wisps bound to bones (feet, head, a marked person)
        wisp = { looped = true, list = {
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_weak_greyblack', scale = 0.6 },
            { 'core', 'ent_anim_cig_smoke', tint = true, scale = 2.5 },
            { 'core', 'ent_amb_generator_smoke', tint = true, scale = 0.25 },
        } },
        -- darkness curling in a hand (Shadow Play, Black Metamorphosis, Fear of the Dark)
        hand = { looped = true, list = {
            { 'rnt_mg_arcane', 'arcane_grip', streamed = true, scale = 0.4 },
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_weak_greyblack', scale = 0.6 },
            { 'core', 'ent_anim_cig_smoke', tint = true, scale = 2.5 },
            { 'core', 'ent_amb_generator_smoke', tint = true, scale = 0.25 },
        } },
        -- body aura (Black Metamorphosis, Armor of the Abyss, remote auras)
        aura = { looped = true, list = {
            { 'rnt_aw_arcane', 'arcane_aura', streamed = true, scale = 0.85 },
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_weak_greyblack', scale = 1.0 },
            { 'core', 'ent_amb_generator_smoke', tint = true, scale = 0.45 },
            { 'core', 'exp_grd_bzgas_smoke', tint = true, scale = 0.2 },
        } },
        -- dense cloud (Tenebrous Form body, the heart of the Shroud)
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
        -- creeping ground mist (the foot of the tentacles, the edge of the Shroud)
        mist = { looped = true, list = {
            { 'rnt_aw_arcane', 'arcane_mist', streamed = true, scale = 0.7 },
            { 'core', 'ent_amb_fbi_smoke_creep', tint = true, scale = 1.0 },
            { 'core', 'ent_amb_dry_ice_area', tint = true, scale = 1.0 },
            { 'core', 'ent_amb_cold_air_floor', tint = true, scale = 1.0 },
        } },
        -- one-shot: something is swallowed by the dark (vanish)
        burst = { looped = false, list = {
            { 'rnt_mg_arcane', 'arcane_collapse', streamed = true, scale = 0.38 },
            { 'scr_xt_trip', 'scr_xt_vanish_smoke', scale = 1.0 },
            { 'scr_powerplay', 'scr_powerplay_beast_vanish', tint = true, scale = 1.0 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 1.0 },
        } },
        -- one-shot: something steps out of the dark (appear)
        appear = { looped = false, list = {
            { 'rnt_mg_arcane', 'arcane_dash', streamed = true, scale = 0.65 },
            { 'scr_xt_trip', 'scr_xt_appear_smoke', scale = 1.0 },
            { 'scr_srr_hal', 'scr_srr_hal_appear_smoke_pug', scale = 0.8 },
            { 'scr_powerplay', 'scr_powerplay_beast_appear', tint = true, scale = 1.0 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 1.0 },
        } },
        -- small hit puff
        hit = { looped = false, list = {
            { 'rnt_mg_arcane', 'arcane_hit', streamed = true, scale = 0.7 },
            { 'scr_sum2_hal', 'scr_sum2_hal_rider_death_greyblack', scale = 0.5 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 0.35 },
        } },
        -- the Shroud unfolding
        blast = { looped = false, list = {
            { 'rnt_aw_arcane', 'arcane_blast', streamed = true, scale = 0.45 },
            { 'scr_powerplay', 'scr_powerplay_beast_appear', tint = true, scale = 3.0 },
            { 'scr_rcbarry2', 'scr_clown_appears', tint = true, scale = 3.0 },
        } },
    },
}

-- The smoke (client/core/draw.lua): tentacles, wisps and clouds, drawn by this script as strips
-- of soft-edged smoke (textures/*.png). Colours are r, g, b, a (0-255). The violets are the
-- "shadow" and "uv" colours of the werewolf-spellcraft resource, so both read as one family.
Config.Draw = {
    enabled = true,                   -- false = no drawn smoke at all (particles, pools, sounds and effects remain)

    -- the look
    smoke   = { 6, 2, 10, 235 },      -- the body of every tentacle, wisp and column: near-black
    halo    = { 70, 40, 120, 110 },   -- soft violet edge round the smoke (what you see at night)
    pitch   = { 20, 16, 26 },         -- pools of pitch on the ground
    accent  = { 150, 80, 255, 150 },  -- thin rings only the caster sees
    target  = { 150, 80, 255, 190 },  -- targeting reticle
    thickness    = 3.6,               -- smoke width per metre of tentacle radius: raise for fatter tentacles
    strands      = 2,                 -- thin strands winding round each tentacle (0 = none, cheaper)
    pools        = true,              -- black pools on the ground under tentacles and where you step out
    maxPools     = 12,

    -- what it may cost. Every triangle of smoke is one request to the game per frame, and the
    -- game has only so much room for what ALL scripts ask it to draw. The renderer keeps inside
    -- maxTriangles by itself: a busy scene first loses the winding strands, then the edge round
    -- coils, then half its points – never whole tentacles, unless even that is not enough.
    maxTriangles = 900,               -- smoke triangles per frame, all powers together (six arms want about 520)
    detail       = 3,                 -- most detail ever used: 3 = everything, 2 = one strand, 1 = edge + body,
                                      -- 0 = coarse (half the points). Lower it on a server full of casters.
    cull         = true,              -- smoke that is off screen is not drawn at all (allows for screens up to 32:9;
                                      -- set false if players use three monitors side by side)
    detailRange  = 35.0,              -- farther than this, tentacles lose their strands; twice as far, half their points
    sight        = 160.0,             -- no smoke farther than this from the camera
    textured     = true,              -- false = plain hard-edged strips; none of our own textures are created
    textureDelay = 2000,              -- ms after the resource starts before the smoke textures are made
                                      -- (never at the moment of a cast)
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
    visionOn   = { 'Thermal_On',  'CAR_STEAL_2_SOUNDSET' },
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

    -- •• Shroud of Night (V20 p.189): a cloud of absolute darkness at the aimed point. It stays where
    -- it is cast.
    --   Anyone inside (except the caster) sees nothing at all: the screen is black.
    --   Anyone outside (except the caster) sees a solid black cloud and cannot see into it.
    --   The caster sees the same cloud, but faint, and sees through it from outside and inside.
    ShroudOfNight = {
        duration = 45, cooldown = 15, blood = 1, range = 50.0,
        radius         = 7.0,
        darkness       = 1.0,     -- how black the screen is for anyone inside (1.0 = complete darkness)
        timecycle      = 'superDARK', -- also applied inside, so the dark fades in instead of snapping
        outsideOpacity = 1.0,     -- how solid the cloud is for OTHER people looking at it (1.0 = nothing shows through)
        casterOpacity  = 0.14,    -- how solid the same cloud is for the caster (0 = only the ring on the ground)
        casterSees     = true,    -- false = the caster is blinded inside like everyone else
        look           = 'smoke', -- 'smoke' = a mass of drawn columns of smoke (about 370 triangles a frame)
                                  -- 'dome'  = one solid ball of black with smoke round its foot (about 50): the
                                  --           cheap look, for servers where many Shrouds stand at once
        prompt         = true,    -- people inside get an on-screen prompt telling them what is happening
        npcAccuracy    = 2,
        npcsFlee       = true,    -- V20: mortals inside panic and flee
    },

    -- ••• Arms of the Abyss (V20 p.189): tentacles erupt in front of you and constrict anyone near.
    ArmsOfAbyss = {
        duration = 25, cooldown = 20, blood = 2, range = 30.0,
        anchorDistance = 3.5,     -- metres in front of you where they erupt
        tentacles      = 6,       -- how many arms rise (each can hold one victim)
        length         = 4.6,     -- idle tentacle height
        thickness      = 1.4,     -- 1.0 = the old girth; applies to these arms only
        spread         = 0.9,     -- radius of the ring the arms rise from
        reach          = 10.0,    -- grab radius around the anchor
        vehicles       = true,    -- true = the arms catch vehicles as well: a car, bike or truck that comes within
                                  -- reach is stopped dead and whoever sits in it is dragged out and held like
                                  -- anyone on foot (one arm per person). false = people in vehicles are left alone.
                                  -- Boats, trains and anything that is off the ground are never reached into.
        dps            = 7,       -- constriction damage per second
        grabSeconds    = 10,
        struggleTaps   = 14,      -- presses a grabbed PLAYER needs to break free
        regrabDelay    = 4,
        -- How much of the victim a grabbing arm covers. Each grab rolls once:
        --   below cocoonChance  -> the arm winds from the knees to the neck (most of the body hidden)
        --   below wrapChance    -> it coils round the torso
        --   otherwise           -> it just holds on at the chest
        wrapChance     = 0.80,
        cocoonChance   = 0.35,
        coilTurns      = 2.5,      -- times round the torso (1-5)
        cocoonTurns    = 5.0,      -- times round the body, knees to neck (1-5; 5 hides nearly all of it)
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
        tentacles     = 6,
        tentacleLength    = 1.7,  -- how far the arms on your back reach (metres)
        tentacleThickness = 1.4,  -- 1.0 = the old girth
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

    -- ••••• • Shadowstep (V20 p.191): step through shadow to the aimed point – or pull an aimed ped to you.
    -- The only elder power kept.
    Shadowstep = {
        duration = 0, cooldown = 4, blood = 0, range = 30.0,
        pullOnPed = true,         -- aiming at a ped pulls them to you instead
        fadeMs    = 140,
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
    -- You take less weapon and melee damage for every dot of Obtenebration AND every dot of Fortitude
    -- you have (see Config.Dots), and your armour bar is filled when you cast it.
    -- Example: Obtenebration 5 + Fortitude 5 = 10 dots x 3% = 30% less damage.
    ArmorOfTheAbyss = {
        duration = 60, cooldown = 30, blood = 1,
        reductionPerDot = 0.03,   -- 0.03 = 3% less damage per dot
        maxReduction    = 0.75,   -- never more than this, whatever the dots
        armorFill       = 1.0,    -- on cast, your armour bar is filled to this share of its maximum (1.0 = full, 0 = leave it)
        alpha           = 235,
    },

    -- Shroud of Absence (Obfuscate •••, Obtenebration •••): an area no one looks at.
    ShroudOfAbsence = {
        duration = 120, cooldown = 30, blood = 1, range = 30.0,
        radius    = 1.8,          -- the book: about ten feet / 3 m across
        moveSpeed = 1.4,          -- walking pace (m/s) while holding the move key
    },

    -- Shadow Mark (Dominate •••, Obtenebration ••••• •): Shadowstep to a marked person anywhere.
    -- It builds on Shadowstep. To drop it, add ShadowMark = true to Config.DisabledPowers.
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
    -- Crash hunting. true = every power stage and every action on a ped is printed to F8, which
    -- FiveM also writes to its log file, so the last line before a crash names what was running.
    -- /obt_trace switches it on and off in game.
    trace        = false,
}
