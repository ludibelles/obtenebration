-- config.lua
-- All tuneable values for the Obtenebration discipline.
-- Numbers match the SPEC exactly. Values marked UNSPECIFIED IN SOURCE have conservative defaults
-- chosen by the resource author; every such value is listed in README.md.

Config = {}

-- Which bridge adapter to load. Options: 'stub' | 'esx' | 'qbcore' | 'ox_lib'
-- To switch: copy the matching file from bridge/ over bridge/stub.lua,
-- or extend it and change this string.
Config.Bridge = 'stub'

Config.Debug = false   -- Enable debug prints and the /obt_grant command

-- ─── Menu ──────────────────────────────────────────────────────────────────────
Config.Menu = {
    keybind  = 'F6',
    command  = 'obtenebration',
}

-- ─── Particle Safety ──────────────────────────────────────────────────────────
Config.Particles = {
    maxHandles  = 12,    -- UNSPECIFIED IN SOURCE – hard cap of active ptfx handles per player
    maxScale    = 0.30,  -- UNSPECIFIED IN SOURCE – maximum ptfx scale (never fullscreen)
    -- Particle asset / effect pairs used for each power.
    -- Change only if the defaults are unavailable on your server.
    assets = {
        wisp        = { asset = 'scr_rcpaleo1',      effect = 'scr_mist_base' },
        darkSmoke   = { asset = 'core',              effect = 'ent_sht_steam_sm' },
        tentacleTip = { asset = 'scr_rcpaleo1',      effect = 'scr_mist_base' },
        shadowPulse = { asset = 'scr_rcpaleo1',      effect = 'scr_mist_base' },
    },
}

-- ─── UI ───────────────────────────────────────────────────────────────────────
Config.UI = {
    reducedEffects = false,   -- Disable heavy canvas animations for low-end clients
    soundVolume    = 0.4,     -- 0.0–1.0
    -- Sound names used with PlaySoundFrontend (native GTA sounds).
    -- Set to '' to disable.
    sounds = {
        menuOpen    = 'FRONTEND_DEFAULT_SOUNDSET',
        powerActivate = 'FRONTEND_DEFAULT_SOUNDSET',
        diceRoll    = 'FRONTEND_DEFAULT_SOUNDSET',
        bloodSpend  = '',
    },
}

-- ─── Power Definitions ────────────────────────────────────────────────────────
-- Each sub-table key matches the internal power identifier.
Config.Powers = {}

-- • Shadow Play
Config.Powers.ShadowPlay = {
    dots             = 1,
    bloodCost        = 1,
    -- Duration in seconds. Source says "one scene" – no FiveM equivalent.
    sceneDuration    = 3600,   -- UNSPECIFIED IN SOURCE
    -- Radius around the caster for Courage checks. Source does not specify.
    fearRadius       = 15.0,   -- UNSPECIFIED IN SOURCE (metres)
    fearCourageDiff  = 8,
    fearPoolPenalty  = -1,     -- dice penalty on failed Courage, rest of scene
    -- Radius for "relatively motionless group" concealment. Source does not specify.
    groupRadius      = 2.0,    -- UNSPECIFIED IN SOURCE (metres)
    stealthBonus     = 1,      -- +1 die to Stealth pools
    intimidBonus     = 1,      -- +1 die to Intimidation pools
    rangedDiffBonus  = 1,      -- +1 difficulty to ranged attacks vs caster
    staminaPenalty   = -1,     -- -1 die to opponents' Stamina (including soak)
    cooldown         = 0,      -- UNSPECIFIED IN SOURCE (seconds; 0 = no cooldown)
}

-- •• Shroud of Night
Config.Powers.ShroudOfNight = {
    dots             = 2,
    bloodCost        = 0,       -- 1 blood ONLY if outside line of sight (see bloodCostLoS)
    bloodCostLoS     = 1,
    rollDiff         = 7,
    rollDiffLoSAdd   = 2,       -- added to base diff when outside LoS
    baseDiameter     = 3.0,     -- metres (≈10 ft)
    maxRange         = 46.0,    -- metres (≈50 yards)
    staminaPenalty   = -2,      -- not cumulative with Shadow Play
    blindFightingAdd = 2,       -- +2 difficulty to all actions inside
    fearCourageDiff  = 8,
    -- Cloud movement speed (requires concentration). Source does not specify speed.
    moveSpeed        = 2.0,     -- UNSPECIFIED IN SOURCE (metres/sec)
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••• Arms of the Abyss
Config.Powers.ArmsOfAbyss = {
    dots             = 3,
    bloodCost        = 1,
    rollDiff         = 7,
    tentacleLengthM  = 1.83,    -- metres (6 ft)
    tentacleHealth   = 4,       -- health levels each
    breakFreeDiff    = 6,       -- Strength roll to break constriction
    constrictionBase = 1,       -- (Strength + 1) lethal/turn; +1 added in code
    upgradeCost      = 1,       -- blood per Str/Dex/length upgrade
    -- Duration. Source says "one scene".
    duration         = 3600,    -- UNSPECIFIED IN SOURCE
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- •••• Black Metamorphosis
Config.Powers.BlackMetamorphosis = {
    dots             = 4,
    bloodCost        = 2,
    rollDiff         = 7,
    -- Generations at or below this value require two turns to transition.
    -- Source says "lower-Generation vampires" without specifying the threshold.
    slowGenThreshold = 8,       -- UNSPECIFIED IN SOURCE
    tentacleCount    = 4,
    staminaPenalty   = -2,      -- on physical contact; not cumulative with other Obt powers
    fearCourageDiff  = 8,
    intimidBonus     = 3,
    botchDamage      = 2,       -- unsoakable lethal on botch
    duration         = 3600,    -- UNSPECIFIED IN SOURCE
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• Tenebrous Form
Config.Powers.TenebrousForm = {
    dots             = 5,
    bloodCost        = 3,
    rotschreckBonus  = 1,       -- +1 to Rötschreck difficulties in this form
    fearCourageDiff  = 8,       -- Courage diff for witnesses of transformation
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• • The Darkness Within
Config.Powers.DarknessWithin = {
    dots             = 6,
    bloodCost        = 1,
    rollDiff         = 6,       -- Willpower diff
    bloodDrainPerTurn = 1,
    resistDiff       = 6,       -- Stamina roll diff for target to resist
    -- Fraction of siphoned blood returned to caster when recalled (round up).
    bloodReturnRatio = 0.5,
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• • Shadow Perspective
Config.Powers.ShadowPerspective = {
    dots             = 6,
    bloodCostPerSense = 1,
    rollDiff         = 9,       -- Perception + Awareness; only for unseen but well-known area
    -- "Nearby" shadow range. Source does not define a distance.
    maxRange         = 50.0,    -- UNSPECIFIED IN SOURCE (metres)
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• • Shadow Steed
Config.Powers.ShadowSteed = {
    dots             = 6,
    bloodCost        = 1,
    rollDiff         = 7,       -- Charisma + Occult
    -- "Tenebrous Avatar" is not defined in the source material.
    -- This is a hook identifier passed to Bridge.OnTenebrousAvatarEffect(steed, hookId).
    tenebrousAvatarHook = 'none',  -- UNSPECIFIED IN SOURCE
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• • Shadowstep
Config.Powers.Shadowstep = {
    dots             = 6,
    -- No blood cost stated.
    rollDiff         = 7,       -- UNSPECIFIED IN SOURCE (explicitly unspecified in source text)
    maxRangeM        = 15.24,   -- metres (≈50 ft)
    -- When a botch occurs the caster is "trapped between shadows".
    -- This is a hook key; implement consequences in Bridge.OnShadowstepBotch(src).
    botchHook        = 'trapped_between_shadows',  -- UNSPECIFIED IN SOURCE consequence
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• •• Shadow Lair
Config.Powers.ShadowLair = {
    dots             = 7,
    bloodCostDelay   = 1,       -- to pause mid-step for up to 1 hour
    bloodCostHour    = 1,       -- per additional hour
    -- Maximum hours before automatic exit. Source sets no limit.
    maxHours         = 24,      -- UNSPECIFIED IN SOURCE
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• •• Shadow Twin
Config.Powers.ShadowTwin = {
    dots             = 7,
    bloodCost        = 1,
    rollDiff         = 8,
    hourPerSuccess   = 3600,    -- seconds (source: 1 hour per success)
    separationRangeM = 15.24,   -- metres (≈50 ft)
    rotschreckDiff   = 9,       -- if twin is killed
    fearCourageDiff  = 8,       -- Courage roll on witnessing the twin
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• ••• Oubliette
Config.Powers.Oubliette = {
    dots             = 8,
    bloodCost        = 1,
    rollDiff         = 7,       -- contested, both sides
    -- Mortal suffocation: Stamina minutes. Stored here as reference;
    -- actual value is Bridge.GetStamina(victim) at activation time.
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• ••• Shadow Watchtower
Config.Powers.ShadowWatchtower = {
    dots             = 8,
    bloodCost        = 3,
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}

-- ••••• •••• Ahriman's Demesne
Config.Powers.AhrimansDemesne = {
    dots             = 9,
    willpowerCost    = 2,
    rollDiff         = 6,
    channelTurns     = 3,
    radiusM          = 15.24,   -- metres (≈50 ft)
    -- Source says "destroys friend and foe alike".
    -- Set true to include the caster in the damage zone.
    affectCaster     = false,   -- UNSPECIFIED IN SOURCE (see README – default: exclude caster)
    cooldown         = 0,       -- UNSPECIFIED IN SOURCE
}
