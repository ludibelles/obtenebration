# Obtenebration

A complete FiveM resource implementing the **Obtenebration** Discipline (Lasombra Clan, *Vampire: The Masquerade*, World of Darkness) with a liquid-glass gothic-noir NUI.

- **Server-authoritative** — dice rolls, blood/WP spending and damage are validated server-side.
- **Framework-agnostic** — ships with a stub bridge; drop-in adapters for ESX, QBCore, and ox_lib are included in `bridge/`.
- **14 powers** (• through ••••• ••••) all implemented per SPEC.

---

## Quick Start

1. Drop the `obtenebration` folder into your FiveM `resources/` directory.
2. Add `ensure obtenebration` to your `server.cfg`.
3. Set `Config.Bridge` in `config.lua` to match your framework (`'esx'`, `'qbcore'`, `'ox_lib'`), then copy the matching file from `bridge/` over `bridge/stub.lua`.
4. Implement the 15 bridge functions in your chosen adapter to hook into your character data system (see **Bridge API** below).
5. Open the menu in-game with **F6** (default) or `/obtenebration`.

> **Fonts:** The UI uses Cinzel and IM Fell English SC via Google Fonts CDN. For offline / production use, download the `.woff2` files and place them in `ui/fonts/`, then add `@font-face` declarations in `ui/css/style.css`.

---

## Developer Testing Commands

All commands are always registered. **Server-side commands** require the ACE permission `command.<name>` — add these lines to your `server.cfg` for your admin group:

```
add_ace group.admin command.obt_test         allow
add_ace group.admin command.obt_powers       allow
add_ace group.admin command.obt_grant        allow
add_ace group.admin command.obt_state        allow
add_ace group.admin command.obt_deactivate   allow
add_ace group.admin command.obt_deactivate_all allow
```

### Server-side (server console or RCON)

| Command | Usage | Description |
|---|---|---|
| `/obt_powers` | `/obt_powers` | List every registered power and its dot cost |
| `/obt_test` | `/obt_test <Power> [targetSrc]` | **Bypass all resource checks** and activate a power. Blood, WP, cooldown and dot-rating are all skipped. The roll still runs (dice may fail naturally). Prints result to console. |
| `/obt_grant` | `/obt_grant [src] [dots]` | Stores a debug dot-rating (1–9) in the player’s state. Used by the stub bridge. |
| `/obt_state` | `/obt_state [src]` | Print all active powers and their time-remaining for a player. |
| `/obt_deactivate` | `/obt_deactivate <Power> [src]` | Force-deactivate a single power for a player (cleanup). |
| `/obt_deactivate_all` | `/obt_deactivate_all [src]` | Clear **all** active powers and cooldowns for a player in one shot. |

### Client-side (in-game chat)

| Command | Usage | Description |
|---|---|---|
| `/obtenebration` | `/obtenebration` | Toggle the radial power wheel (normal flow, resources required). Also mapped to **F6** by default. |
| `/obt_activate` | `/obt_activate <Power> [key=value ...]` | Activate a power directly without opening the menu. Goes through **normal** server validation (blood/WP required). Pass optional `key=value` pairs for powers that need args. |
| `/obt_client_deactivate` | `/obt_client_deactivate <Power>` | Ask the server to deactivate a power. |

#### `/obt_activate` examples

```
/obt_activate ShadowPlay
/obt_activate Shadowstep
/obt_activate ShroudOfNight outsideLoS=false
/obt_activate Oubliette target=3
/obt_activate ShadowPerspective senses=2 tx=100.0 ty=200.0 tz=30.0
/obt_activate DarknessWithin target=5
```

#### Typical dev workflow (no framework installed)

```
# In server console — grant yourself 9 dots and test Shadow Play:
obt_grant 1 9
obt_test ShadowPlay 1

# Test a power that needs a second player as target (src 2):
obt_test DarknessWithin 1 2

# Clean up everything:
obt_deactivate_all 1

# Roll a specific power and read the dice output in the console:
obt_test AhrimansDemesne 1
# → [Obtenebration:Test] AhrimansDemesne → SUCCESS (src=1)
# →   Pool 4 / Diff 6 → 2 success(es), 0 one(s)
```

---

## Powers Reference

| Dots | Power | Blood | WP | Roll |
|------|-------|-------|----|------|
| • | Shadow Play | 1 | — | None |
| •• | Shroud of Night | 0 (1 outside LoS) | — | Manipulation + Occult, diff 7 (+2 outside LoS) |
| ••• | Arms of the Abyss | 1 | — | Manipulation + Occult, diff 7 |
| •••• | Black Metamorphosis | 2 | — | Manipulation + Courage, diff 7 |
| ••••• | Tenebrous Form | 3 | — | None |
| ••••• • | The Darkness Within | 1 | — | Willpower, diff 6 |
| ••••• • | Shadow Perspective | 1/sense | — | Perception + Awareness, diff 9 (unseen area only) |
| ••••• • | Shadow Steed | 1 | — | Charisma + Occult, diff 7 |
| ••••• • | Shadowstep | 0 | — | Dexterity + Occult |
| ••••• •• | Shadow Lair | 1 (entry) | — | Dexterity + Occult (exit to different shadow) |
| ••••• •• | Shadow Twin | 1 | — | Willpower, diff 8 |
| ••••• ••• | Oubliette | 1 | — | Contested Wits+Larceny vs Dex+Occult, diff 7 |
| ••••• ••• | Shadow Watchtower | 3 | — | None |
| ••••• •••• | Ahriman’s Demesne | 0 | 2 | Manipulation + Occult, diff 6 |

---

## UNSPECIFIED IN SOURCE — Complete List

All values below were absent from the source text. Conservative defaults have been chosen and
each is flagged with `-- UNSPECIFIED IN SOURCE` in `config.lua`.

| Config Key | Default | Rationale |
|---|---|---|
| `Config.Powers.ShadowPlay.sceneDuration` | `3600` s | “One scene” has no digital duration; 1 hour is conservative |
| `Config.Powers.ShadowPlay.fearRadius` | `15.0` m | Radius for Courage check not stated |
| `Config.Powers.ShadowPlay.groupRadius` | `2.0` m | “Relatively motionless group” size not stated |
| `Config.Powers.ShadowPlay.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ShroudOfNight.moveSpeed` | `2.0` m/s | Cloud movement speed not stated |
| `Config.Powers.ShroudOfNight.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ArmsOfAbyss.duration` | `3600` s | “One scene” has no digital duration |
| `Config.Powers.ArmsOfAbyss.cooldown` | `0` | No cooldown stated |
| `Config.Powers.BlackMetamorphosis.slowGenThreshold` | `8` | “Lower-Generation” vampires unquantified |
| `Config.Powers.BlackMetamorphosis.duration` | `3600` s | “One scene” has no digital duration |
| `Config.Powers.BlackMetamorphosis.cooldown` | `0` | No cooldown stated |
| `Config.Powers.TenebrousForm.cooldown` | `0` | No cooldown stated |
| `Config.Powers.DarknessWithin.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ShadowPerspective.maxRange` | `50.0` m | “Nearby” shadow undefined in metres |
| `Config.Powers.ShadowPerspective.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ShadowSteed.tenebrousAvatarHook` | `'none'` | *Tenebrous Avatar* not defined in source |
| `Config.Powers.ShadowSteed.cooldown` | `0` | No cooldown stated |
| `Config.Powers.Shadowstep.rollDiff` | `7` | **Explicitly unspecified in source text** |
| `Config.Powers.Shadowstep.botchHook` | `'trapped_between_shadows'` | Consequence is a hook, not an invented rule |
| `Config.Powers.Shadowstep.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ShadowLair.maxHours` | `24` | No maximum stated |
| `Config.Powers.ShadowLair.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ShadowTwin.cooldown` | `0` | No cooldown stated |
| `Config.Powers.Oubliette.cooldown` | `0` | No cooldown stated |
| `Config.Powers.ShadowWatchtower.cooldown` | `0` | No cooldown stated |
| `Config.Powers.AhrimansDemesne.affectCaster` | `false` | Source says “friend and foe alike”; default excludes caster |
| `Config.Powers.AhrimansDemesne.cooldown` | `0` | No cooldown stated |
| `Config.Particles.maxHandles` | `12` | Safety cap per particle safety rules |
| `Config.Particles.maxScale` | `0.30` | Safety scale per particle safety rules |

---

## Bridge API

All bridge functions must be implemented in `bridge/stub.lua` (or your chosen adapter).  
Server-side functions are gated with `IsDuplicityVersion() == true`.

```lua
Bridge.GetObtenebrRating(src)         → number (0–9)
Bridge.GetBloodPoints(src)            → number
Bridge.GetMaxBloodPoints(src)         → number
Bridge.SpendBloodPoints(src, n)       → bool
Bridge.AddBloodPoints(src, n)         → void
Bridge.GetWillpower(src)              → current, max
Bridge.SpendWillpower(src, n)         → bool
Bridge.GetGeneration(src)             → number (7 = elder, 13 = thin-blood)
Bridge.GetAttribute(src, attr)        → number
Bridge.GetAbility(src, ability)       → number
Bridge.GetStamina(src)                → number
Bridge.GetCourage(src)                → number
Bridge.GetPotence(src)                → number
Bridge.GetCelerity(src)               → number
Bridge.GetFortitude(src)              → number
Bridge.GetCharName(src)               → string
Bridge.ApplyDamage(src, n, type, unsoakable) → void
Bridge.TriggerCourageRoll(src, diff, context)
Bridge.TriggerRotschreck(src, diff, context)
Bridge.OnTenebrousAvatarEffect(src, hookId)  -- UNSPECIFIED hook
Bridge.OnShadowstepBotch(src, hookId)        -- UNSPECIFIED hook
Bridge.Notify(src, msg, style)
```

---

## Server Exports

```lua
exports.obtenebration:HasShadowPlay(src)         → bool
exports.obtenebration:HasShroudOfNight(src)      → bool
exports.obtenebration:HasArmsOfAbyss(src)        → bool
exports.obtenebration:IsBlackMetamorphosis(src)  → bool
exports.obtenebration:IsInTenebrousForm(src)     → bool
exports.obtenebration:IsInShadowLair(src)        → bool
exports.obtenebration:HasShadowTwin(src)         → bool
exports.obtenebration:HasOubliette(src, target)  → bool
exports.obtenebration:IsInShadowWatchtower(src)  → bool
exports.obtenebration:GetActivePowers(src)       → table
exports.obtenebration:GetPowerDuration(src, p)   → seconds remaining (nil = indefinite)
exports.obtenebration:GetObtenebrRating(src)     → number
```

---

## Events

### Client → Server
| Event | Args | Description |
|---|---|---|
| `obtenebration:activate` | `powerName, args` | Activate a power (validated server-side) |
| `obtenebration:deactivate` | `powerName` | Dismiss an active power |
| `obtenebration:darknessWithinRecall` | — | Recall Darkness Within cloud |
| `obtenebration:darknessWithinInterrupt` | — | Interrupt Darkness Within by attack |
| `obtenebration:shadowLairExtend` | — | Spend 1 blood to extend Shadow Lair by 1 hour |
| `obtenebration:shadowLairExit` | `destCoords` | Exit Shadow Lair (nil = return to entry) |
| `obtenebration:oublietteRelease` | — | Release an Oubliette target |
| `obtenebration:armUpgrade` | `tentacleId, stat` | Upgrade an Arms of the Abyss tentacle |
| `obtenebration:shadowTwinKilled` | — | Notify server the Shadow Twin died |
| `obtenebration:watchtowerShift` | `destCoords` | Shift to another shadow in Watchtower mode |

### Server → Client
| Event | Args | Description |
|---|---|---|
| `obtenebration:result` | `result` | Result of an activation attempt |
| `obtenebration:effect` | `power, active, data` | Broadcast power VFX to nearby clients |
| `obtenebration:deactivated` | `powerName` | Power has been deactivated |
| `obtenebration:toast` | `msg, style` | Show a notification |
| `obtenebration:courageCheck` | `diff, context` | Trigger a Courage roll on the client |
| `obtenebration:rotschreckCheck` | `diff, context` | Trigger Rötschreck on the client |
| `obtenebration:darknessWithinEnd` | `voluntary, returned` | Darkness Within ended |
| `obtenebration:willpowerLoss` | `amount` | Shadow Twin was destroyed |

---

## Dice System

Standard World of Darkness d10 pool mechanic implemented in `server/dice.lua`:

```
RollPool(pool, difficulty) → { successes, botch, rolls, ones, pool, difficulty }
```

- Each die **≥ difficulty** = 1 success
- Each die **= 1** cancels one success
- **Zero successes + at least one 1** = Botch
- Pool is clamped to a minimum of 1 die

---

## Particle Safety

- All effects obey `Config.Particles.maxHandles` (default 12) and `Config.Particles.maxScale` (default 0.30).
- No fire, explosion, electric, blood-splatter or damage-flagged ptfx are used.
- No screen-space post-processing is applied to the caster.
- Gameplay impairments (Stamina penalties, blindness, Courage checks) are applied only to valid targets per SPEC, never as a side-effect of rendering.
- All particle handles are removed on resource stop, player death, and disconnect.

---

## UI: Liquid-Glass Gothic Noir

Pure vanilla JS/CSS — no build step, no npm.

| Feature | Implementation |
|---|---|
| Gothic-noir palette | CSS variables: `#050507` → `#14141a`, silver `#c8d0e0`, crimson `#7a0e1a` |
| Frosted glass panels | `backdrop-filter: blur(18px) saturate(140%)` + specular inner glow |
| Liquid-glass edge | SVG `feTurbulence` + `feDisplacementMap` displacement filter |
| Rose-window wheel | Canvas-drawn radial segments with pointed-arch borders |
| Hover lens | Glass disk zooming in on selected power sigil |
| Blood vial | SVG vial with sloshing wave CSS animation |
| WP gauge | Thin gradient bar |
| d10 dice | CSS 3D-perspective divs with tumble, success-glow, crack, and shatter animations |
| Active-power tray | SVG stroke-dashoffset countdown rings |
| Toasts | Gothic-framed slide-in notifications |
| Ink smoke | Canvas radial-gradient wisps |
| Parallax tilt | Mouse-driven `perspective()` transform + specular shift |
| Tendril borders | CSS animation on `#menu-container` when Arms/Metamorphosis active |
| Reduced FX toggle | `Config.UI.reducedEffects = true` stops canvas animation |

---

## License

MIT — see [LICENSE](LICENSE). This resource is a fan-made tool for FiveM roleplay servers; it is not affiliated with or endorsed by Paradox Interactive or White Wolf.
