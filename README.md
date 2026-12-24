# Obtenebration – standalone Lasombra shadow powers for FiveM

The five core Obtenebration powers and Shadowstep from *Vampire: The Masquerade 20th Anniversary Edition*, plus four Obtenebration combination disciplines from *Lore of the Clans*. Every power has a visible, audible effect in GTA V. No framework, character data, dice, database or setup is needed.

The darkness is drawn as smoke: every tentacle is one continuous strand of black smoke with a soft violet edge, and loose smoke rises in long wisps. The violet lights and sigils are the arcane particles of the `werewolf-spellcraft` resource, used whenever that resource is running, so the two sit together on one server.

> **Honesty note:** this resource was written and statically checked outside the game: Lua 5.4 syntax, every native name, side and argument count, and every particle, sound, timecycle, post-fx, animation, camera-shake, model and weapon name were checked against the CitizenFX and GTA V data. The client and server scripts were run against stand-in natives (283 checks), and the smoke was drawn in a software mock-up of the same maths to judge its shape. It has **not** been run inside GTA V. Use `TESTING.md` and `/obt_all` for the first in-game pass.

---

## Install (3 steps)

1. Copy the `obtenebration` folder into your server's `resources/` folder.
2. Add `ensure obtenebration` to `server.cfg`.
3. Join and press **F6** (or type `/obt`), then click a power.

**Requirements:** a current FiveM server artifact with **OneSync** enabled (the default on modern servers). The server reads player and entity positions to validate targets, and it routes effects to the client that owns each victim.

`Config.DevMode = true` is the default: everything is unlocked, free, and has no cooldowns. Set it to `false` for a live server (see Configuration).

---

## The powers

| # | Power | Source | Use | What you see within ~10 s |
|---|---|---|---|---|
| • | **Shadow Play** | V20 p.188 | self, toggle | Darkness curling in your hands, wisps at your feet and head; a faint ring around you. Nearby NPCs panic, flee and can't aim. You are near-silent and the AI ignores you. |
| •• | **Shroud of Night** | V20 p.189 | aim at ground | A cloud of darkness that stays where you cast it. **Anyone inside sees nothing at all**: a black screen and a prompt telling them to walk out. **Anyone outside sees a solid black cloud** and can't make out who is in it. **You, the caster,** see the same cloud as a faint ghost and look straight through it, from outside and from inside. NPCs inside can't aim and mortals flee. |
| ••• | **Arms of the Abyss** | V20 p.189 | self | Six tall, thick arms of black smoke rise from a pool of pitch 3.5 m ahead and seize anyone within 10 m: victims writhe, are pinned and take damage. **They catch vehicles too:** a car, bike or truck that comes within reach is stopped dead, and everyone in it is dragged out and held beside it. An arm either holds on at the chest, coils round the torso, or winds round the victim from knees to neck. Grabbed players mash **Space** to escape. **X** releases everyone. |
| •••• | **Black Metamorphosis** | V20 p.189-190 | self, toggle | Your body turns charred and dark with an aura, and six long arms of smoke fan out from your back. You take 40 % damage and deal 2.5x melee damage. **H** lashes everything in front of you; nearby mortals flee. |
| ••••• | **Tenebrous Form** | V20 p.190 | self, toggle | You become a near-transparent smoke cloud: invulnerable to everything, faster, unarmed and ignored, and you pass through people and cars. |
| ••••• • | **Shadowstep** | V20 p.191 | aim at a point **or** a ped | A quick fade, the dark closing where you left and opening where you arrive, a pool of pitch at both ends: you step to the aimed point. Aim at a person and they are dragged to you instead. |

Shadowstep is the only elder power (six dots or more) in this resource. The others were removed on request: The Darkness Within, Shadow Perspective, Shadow Lair, Shadow Twin, Oubliette, Shadow Watchtower and Ahriman's Demesne.

### Combination Disciplines (Lore of the Clans)

| Combination | Requires | Use | What you see |
|---|---|---|---|
| **Fear of the Dark** | Presence ••, Obtenebration •• (p.125) | self | Writhing shapes of smoke rise around up to 5 nearby people. NPCs flee and can't aim. A player victim's screen darkens and sways, with a heartbeat and shapes around them. |
| **Armor of the Abyss** | Obtenebration •••, Fortitude ••• (p.124-125) | self, toggle | **Your armour bar is filled on cast.** Strands of smoke rise and wrap you, then harden into dark smoking plates. While it lasts you take **3 % less damage for every dot of Obtenebration and every dot of Fortitude** you have (5 + 5 dots = 30 %). The hint shows your dots and the percentage. |
| **Shroud of Absence** | Obfuscate •••, Obtenebration ••• (p.125) | aim at ground | An area nobody looks at. People and cars inside are **not rendered** for anyone standing outside, and the AI ignores a player inside. Only the caster sees its faint outline. Hold **G** to walk it. |
| **Shadow Mark** | Dominate •••, Obtenebration ••••• • (p.125) | target a ped, toggle | Marks a person with a violet ring only you see. While the mark lasts, press **J** to Shadowstep to their side from any distance. It builds on Shadowstep, so it was kept; add `ShadowMark = true` to `Config.DisabledPowers` to drop it. |

Not included, by your instruction or because there's nothing to see in GTA:

* **The elder powers other than Shadowstep** (listed above) were removed on request.
* **Shadow Steed** is in neither book, so it was removed.
* **Bagman's Shelter** only works while sleeping through the day, against sunlight, and GTA has neither.
* **Abyss Mysticism** rituals are rituals, not powers or combinations.

Where a book rule would remove the visible effect (for example dice rolls, Willpower, or "must stand in shadow"), the working effect was kept. Each such choice is listed under *Decisions*.

---

## Controls

| Key | Action |
|---|---|
| **F6** / `/obt` | Open or close the power wheel. Click a wedge to invoke it at once. Right-click an active power to end it. **1-9** in the wheel are hotbar slots. **Esc** closes. |
| **1 - 9** | Hotbar slots (configurable). By default this also stops 1-9 from switching weapons; set `Config.Hotbar.blockWeaponKeys = false` to keep that. |
| **E** / **Left mouse** | Confirm a target. |
| **Backspace** / **Esc** | Cancel targeting. |
| **G** (hold) | Walk Shroud of Absence toward your crosshair. (Shroud of Night does not move.) |
| **X** | Arms of the Abyss: release everyone. |
| **H** | Black Metamorphosis: lash with the arms of smoke. |
| **J** | Shadow Mark: step to your mark. |
| **Space** (mash) | Break free of an Arms of the Abyss grab (as the victim). |

F6, 1-9 and J are FiveM key mappings, so each player can rebind them in *Settings > Key Bindings > FiveM*. The other keys are GTA control indices in `Config.Keys`.

Pressing a power that is already active turns it off.

---

## Commands

| Command | Who | What it does |
|---|---|---|
| `/obt` | everyone | Toggles the wheel. |
| `/obt_stop` | everyone | Emergency stop: ends all powers and resets every screen effect, camera, modifier and hold. |
| `/obt_smoke [off \| on \| <number> \| detail <0-3> \| cull off/on \| plain \| textured]` | everyone | Shows what the smoke costs right now, or changes it for you until you leave: off or on, fewer triangles per frame (never more than the server's `maxTriangles`), the highest detail level, whether off-screen smoke is skipped, plain strips or textured. |
| `/obt_all` | dev | Self-test: fires every power in turn with automatic targets. It checks each power's effect, then checks its cleanup (alpha, camera, freeze, invincibility, visibility, fade, particles, entities), and prints PASS/FAIL to chat, F8 and an on-screen panel. It spawns a test dummy if there isn't one. |
| `/obt_tp [clear]` | dev | Spawns a stand-still test dummy 5 m ahead (1000 HP, HP label overhead, max 3). `clear` removes them. |
| `/obt_fx [slot \| asset effect [once]]` | dev | Plays every particle candidate 3 m ahead and reports OK/FAIL for each (the optional streamed ones report SKIP when no resource streams them). Pass a slot name (`wisp`, `cloud`, ...) to test one slot, or an asset and effect pair to test any particle. |
| `/obt_dots [obtenebration] [fortitude]` | dev | Shows your dots and what Armor of the Abyss gives you for them. With numbers, sets your own dots (for testing). |
| `/obt_trace` | dev | Toggles crash tracing: every power start/stop and every action on a ped is printed to F8, and so to FiveM's log file. See *If the game crashes*. |
| `/obt_debug` | dev | Toggles an overlay: active powers with time left and particle/entity/camera counts, resolved particle slots, smoke triangles drawn this frame against the cap (with the detail level, the peak and how many pieces were off screen), holds, remote visuals, camera and timecycle state, and recent errors. |
| `obt_admin_stop <id> [powerId]` | server console / ACE | Stops a player's powers. |

"dev" means anyone while `Config.DevMode = true`; otherwise players with the ACE `obtenebration.dev`.

---

## Configuration (`config.lua`)

Everything is in `config.lua` and commented. The main switches:

* `Config.DevMode` (default **true**): all powers unlocked, no blood cost, no cooldowns, dev commands for everyone.
* `Config.UseBlood` (default **false**): optional built-in Blood pool. The server holds and validates it, the HUD shows pips, and it regenerates slowly (`Config.Blood`). Costs apply only when DevMode is off.
* `Config.Access.mode`: `'all'` or `'ace'` (`obtenebration.use`, or `obtenebration.power.<Id>` per power) when DevMode is off.
* `Config.DisabledPowers`: list power ids here to remove them from the wheel and the server.
* `Config.Hotbar`: `slots` (which power is on keys 1-9), `blockWeaponKeys` (`true` = keys 1-9 stop picking weapons for players who use their powers, from their first power until `blockMinutes` after the last; `'always'` = for everyone all the time; `false` = never).
* `Config.UI`: `reducedEffects` (softer shakes, vignettes and post-fx; no NUI animation), `volume`, HUD toggles, accent colour.
* `Config.Sync.radius`: how far away other players see your effects (default 200 m).
* `Config.Security`: server sanity limits (range tolerance, maximum damage per action, hold duration, rate limits).
* `Config.FX`: particle candidate chains per slot (the first pair that loads and starts is used; `/obt_fx` plays them all). `streamed` (default **true**) uses the arcane lights and sigils of `werewolf-spellcraft` while that resource is running; `false` never uses them. `tint` is the colour of tintable smoke. `Config.Sounds`: game sound names.
* `Config.Dots`: how many dots of `Obtenebration` and `Fortitude` everyone has unless your server says otherwise (default 5 and 5, at most `max`). See *Dots* below.
* `Config.Peds`: which peds the powers may seize, throw, drag or frighten. `animals` (default **false**), `inVehicles` (default **false**; fear, the lash, the Shroud and Shadowstep's drag leave people in vehicles alone, Arms of the Abyss has its own switch below), `scripted` (default true; peds other resources created).
* `Config.Draw`: the smoke. `smoke` and `halo` are its colours (body and violet edge), `thickness` and `strands` shape every tentacle, `pools` turns the pools of pitch on or off. `maxTriangles` (default **900**) is how many triangles of smoke all powers together may draw in one frame; a busy scene first loses its winding strands, then the edge round coils, then half its points, and `detail` (3 to 0) sets the most it ever uses. `cull` (default true) skips smoke that is off screen. `enabled = false` draws no smoke at all, `textured = false` draws plain strips without our own textures, `textureDelay` is how long after the resource starts the textures are made. `sight` and `detailRange` limit distance. See *Performance* for what each costs.
* `Config.Powers.ArmsOfAbyss`: `tentacles` (how many), `length`, `thickness`, `spread`, `reach`; `vehicles` (default **true**: the arms stop vehicles and drag out whoever sits in them; `false` leaves people in vehicles alone); `wrapChance` and `cocoonChance` set how often an arm coils round its victim or winds round all of them; `coilTurns` and `cocoonTurns` set how tightly.
* `Config.Powers.BlackMetamorphosis`: `tentacles`, `tentacleLength`, `tentacleThickness`.
* `Config.Powers.ShroudOfNight`: `radius`, `darkness` (1.0 = complete), `outsideOpacity` (1.0 = nobody sees in), `casterOpacity` (0.14 = a faint ghost; 0 = the caster sees only the ring), `casterSees`, `prompt`, `look` (`'smoke'` = a mass of drawn columns of smoke, about 380 triangles a frame; `'dome'` = one ball of black with smoke round its foot, about 70, for servers where many Shrouds stand at once).
* `Config.Powers.ArmorOfTheAbyss`: `reductionPerDot` (0.03 = 3 % per dot), `maxReduction` (the cap, 0.75) and `armorFill` (1.0 = fill the armour bar on cast, 0 = leave it).
* `Config.Dev.trace`: start with crash tracing on (same as `/obt_trace`).
* `Config.Targeting`: `timeout`, `pedConeDeg`, `scanMs` (how often the world is looked at while you aim; 60 ms).
* `Config.Powers.<Id>`: every number for every power (duration, cooldown, blood, range, damage, radius, speed...). Power defaults come from `Config.PowerDefaults`.
* `Config.Hooks`: optional `onActivate` / `onDeactivate` callbacks, empty by default. A server `onActivate` that returns `false` vetoes an activation. A server `getDots(playerId)` that returns `{ Obtenebration = n, Fortitude = n }` supplies each player's dots.

Exports for other resources (optional; nothing needs them):

* Client: `Activate(id)`, `Stop(id)`, `StopAll()`, `IsActive(id)`, `GetActive()`.
* Server: `IsPowerActive(src, id)`, `GetActivePowers(src)`, `GetBlood(src)`, `SetBlood(src, n)`, `StopPower(src, id)`, `SetDots(src, dots)`, `GetDots(src)`, `RefreshDots(src)`.

### Dots

Armor of the Abyss is the one power that reads a character's dots. Out of the box everyone has `Config.Dots` (5 and 5, so 30 % less damage). To use your own character sheets, do either of these from your own server code; nothing else needs changing:

```lua
-- when a character loads, or when their sheet changes
exports.obtenebration:SetDots(playerId, { Obtenebration = 4, Fortitude = 2 })   -- 18 % less damage
```

```lua
-- or in config.lua: asked once when a player joins, and again on exports.obtenebration:RefreshDots(playerId)
Config.Hooks.getDots = function(playerId) return { Obtenebration = 4, Fortitude = 2 } end
```

The server keeps the numbers and sends them to that player in a state bag (`obtDots`). A change applies the next time the armour is cast.

---

## How to add a new power (one file)

Create `client/powers/my_power.lua`. The manifest picks it up automatically:

```lua
RegisterPower({
    id = 'MyPower', label = 'My Power', dots = 3, icon = 'wisps',
    description = 'What the wheel shows.',
    targeting = 'none',      -- 'none' | 'aim' | 'ground' | 'ped' | 'aimOrPed'
    toggle = true,           -- optional; instant = true for one-shot powers

    onStart = function(ctx)
        ctx:fxBone('aura', ctx.ped, Bones.spine, 1.0)   -- auto-cleaned particle
        ctx:mods({ alpha = 180, defense = 0.5 })        -- auto-restored modifiers
        ctx:tc('superDARK', 0.6)                        -- auto-faded timecycle
    end,
    onTick = function(ctx, dt) end,                     -- return false to end
    onStop = function(ctx, reason) end,                 -- optional
    verify = function(ctx) return true, 'ok' end,       -- used by /obt_all
})
```

Optionally add `Config.Powers.MyPower = { duration = 30, cooldown = 10, blood = 1, range = 30 }`. Everything registered through `ctx` is cleaned up automatically on toggle-off, expiry, death, respawn, `/obt_stop`, resource stop and disconnect. That covers `fxBone`/`fxAt`, `entity`, `cam`, `mods`, `tc`, `vignette`, `postfxLoop`, `loopSound`, `hint` and `on(fn)`.

Smoke is asked for per frame from `onTick`: `Draw.Tentacle(base, tip, t, opts)` for one strand of smoke between two points, `Draw.Wisp(base, t, opts)` for a rising wisp, `Draw.Wisps(center, t, opts)` for a ring of them, `Draw.Puff(center, w, h, alpha)` for a round cloud, and `Draw.Pool(pos, size, seconds)` for a pool of pitch on the ground (once, not per frame). Keep the options in one table outside the function and refill it, as the shipped powers do, instead of building a new table every frame.

`onTick` runs every frame. When it has nothing to draw or block this frame, let it **return a number: the milliseconds until it wants to be called again** (`return 250`). Tenebrous Form and Armor of the Abyss do this. A remote `tick` may do the same (`return 500` while the caster is out of sight). Returning `false` from `onTick` still ends the power.

To show the effect to other players, call `ctx:relay('start', data)` and add `remote = { start, tick, stop }`. One-shot bursts (`ctx:burst`) are relayed automatically. Use `ctx:act(ped, 'damage'|'blast'|'grab'|'release'|'pull'|'flee'|'blind'|'terror', params)` for anything that changes another ped: it runs on whichever machine owns that ped.

---

## Architecture

```
config.lua, shared/util.lua        settings, helpers (cooldown/blood rules, logging, hooks)
server/state.lua, server/main.lua  authority: permissions, cooldowns, blood, validation, relays, cleanup
client/core/                       ui · sfx · screen · fx · draw · mods · shade · act · targeting · remote · runner
client/powers/*.lua                one file per power (6 + 4 combination disciplines)
client/main.lua, client/dev.lua    wheel, hotbar, HUD state, exports · dev commands
ui/                                NUI (HTML/CSS/JS), local fonts (SIL OFL), synthesized sounds
textures/                          smoke.png, limb.png, wisp.png, puff.png – the smoke textures (made by tools/make_textures.py)
```

* **Server owns:** active powers, cooldowns, blood, expiry (`obt:forceStop`), `playerDropped` cleanup, and relaying visuals. It validates all client data:
  * power id and permission
  * coordinates clamped to range plus tolerance
  * target players and network ids must exist and be in range
  * action parameters sanitised and capped
  * rate limits on actions and relays
* **Client owns:** targeting, camera, particles, drawn smoke, screen effects, animations, its own spawned entities and its own ped.
* **Actions on other peds** (damage, grab, pull, flee, blind, terror) run on the machine that owns the ped. The server forwards them to the victim player, or to the NPC's network owner.
* **Sync model:**
  * Persistent looks (alpha, charred shader, aura) travel in one replicated state bag key, `obtShade`, on the player or entity.
  * Transient visuals travel as targeted relays (`obt:rfx`) to players within `Config.Sync.radius`, never to everyone (`-1`).
  * The server remembers who received each relay, so a `stop` reaches exactly those players.
  * Players who arrive later are sent the `start` (checked every 2 s).
  * Every remote visual also expires by itself, so a lost message can't leave anything behind.

### Cleanup paths

| Trigger | What happens |
|---|---|
| Toggle off / expiry | `Runner.Stop` runs the power's `onStop`, then its `ctx:on` cleanups, then stops particles, deletes entities, blends cameras back, clears focus, pops modifiers, releases timecycle/vignette/post-fx and sounds, and removes hints. The server relays `stop` to the audience and releases holds. |
| Death / respawn | The tick loop notices a dead ped or a new ped and runs the same stop. |
| Server expiry | The server sends `obt:forceStop` 3 s after the duration, as a safety net if the client tick never ran. |
| Disconnect | `playerDropped` relays `stop` to the audience and releases every grab the player caused. Victims also time out their own holds locally. If a power was up, the drop reason and what the player was doing are written to the console and to `obt_drops.log`. |
| A pinned NPC changes owner | The client that pinned it asks the server to pass the release to the new owner. Every client also checks every 4 s for an NPC it owns that is still pinned with nothing holding it, and lets it go. |
| Resource stop | Every module stops its own state: powers, particles, pools of pitch, holds, remote visuals, modifiers, timecycles, the darkness layer, cameras, screen fade, state bags and test dummies. Particle assets are left for FiveM to release. |
| `/obt_stop` | All of the above, client-side, at once. |

Per power, beyond the shared path:
* **Shroud of Night:** lift the darkness from anyone it blinded and take their prompt away.
* **Shroud of Absence:** stop hiding entities; pop the "inside" modifier.
* **Arms:** release every grab; take the pool of pitch away.
* **Shadowstep / Shadow Mark:** fade the screen back in.

---

## Decisions

* **No dice, Willpower, generations or clans.** Every activation succeeds unless it is on cooldown, short of blood (opt-in) or has no valid target, as requested. Book numbers became fixed, configurable values: one blood point is a config cost, and "per success" became a config count (Arms tentacles, Fear of the Dark targets).
* **"Must stand in shadow" / "line of sight" rules:** line of sight is honoured through raycast targeting. GTA has no per-pixel light query, so "standing in shadow" is not checked.
* **Shadow Mark** marks any targetable person, because there is no Dominate in this resource. It is kept although it needs Obtenebration 6, because it only builds on Shadowstep.
* **Tenebrous Form** lets you pass through people and vehicles near you (`SetEntityNoCollisionEntity`), but never turns off world collision, so you can't fall through the map. Climbing walls is not included.
* **Smoke, not balls.** Tentacles used to be chains of sphere markers. Each is now one unbroken strand of smoke drawn along the same moving curve (so they behave exactly as before): a frayed black body, a soft violet edge, and thin strands winding round it. Loose smoke rises in wisps. No sphere marker is used for smoke, unless you choose the Shroud's `look = 'dome'`.
* **Uniform with `werewolf-spellcraft`.** Taken from it: the camera-facing soft textured strips, the violet (`70, 40, 120` and `150, 80, 255`), pools of pitch on the ground, and the rule that nothing is ever drawn *on* a ped. Its arcane particles (hand glow, aura, mist, collapse, dash, hit, blast) are the first choice for the matching effects here. Its runes, circles and glyphs drawn on the ground are **not** used.
* **The arcane lights are on, but not bundled.** They are a third-party particle pack that `werewolf-spellcraft` streams; this resource plays them while that resource is running and uses the game's own effects when it is not. 2.3.0 had switched them off as one of three crash suspects. You asked for them back, so `Config.FX.streamed` is `true` again. If a crash ever returns, setting it to `false` is the first thing to try (see *If the game crashes*).
* **Shroud of Night stays put and looks different to each person.** It doesn't move. For everyone but the caster: inside, the whole screen is black, with the HUD kept on top so the prompt and the wheel still show; outside, the cloud is solid (`outsideOpacity`). It is made solid by stacking soft black discs between the viewer and the middle of the cloud, behind a wall of smoke columns, so people in the near half are hidden as well. The caster gets the same cloud at `casterOpacity` and is never blinded. "Shroud of night prompt" in the request was read as: people inside should be told what is happening, so they get a prompt bar for as long as they are inside (`prompt = false` removes it).
* **Armor of the Abyss scales with dots.** Reduction = `reductionPerDot` x (Obtenebration dots + Fortitude dots), capped at `maxReduction`. This resource has no character sheets, so the dots come from `Config.Dots` unless your server sets them (see *Dots*). 5 + 5 was chosen as the default so the power is worth casting out of the box. The armour bar is filled to the player's maximum on cast and never lowered; the armour is not taken back when the power ends. The reduction applies to weapon and melee damage.
* **More, longer, thicker tentacles.** Arms of the Abyss went from 4 arms of 3.2 m to 6 arms of 4.6 m, 40 % thicker, standing on a wider ring. Black Metamorphosis went from 4 short arms to 6 that reach about 1.7 m. `thickness` is per power; `Config.Draw.thickness` still scales all smoke.
* **Tentacles that cover the victim.** Each grab rolls once: 35 % wind round the victim from knees to neck, 45 % coil round the torso, 20 % hold on at the chest as before. The coil is the same strand of smoke carried on round the body, laid flat on it like a bandage, so it has no seam. Everyone sees the same style on the same victim.
* **Which peds are touched.** By default animals are left alone, and fear, the lash, the Shroud and Shadowstep's drag leave peds sitting in vehicles alone (`Config.Peds`). Animals have no skeleton for the writhing animation or the coil, and frightening or throwing someone in a moving car breaks them.
* **The arms catch vehicles (2.4.1).** 2.2.0 made Arms of the Abyss ignore everyone in a vehicle, because the first versions froze a ped that was still half inside the car. That took away the arms snatching at traffic, which is most of what they do on a street. It is back, done differently: the vehicle is stopped (and its engine cut if its driver is taken), the victim is taken out of the seat at once, set on the ground beside the vehicle on the side they sat on, and only then pinned. If that side is a wall or a drop the other side is used; with no room on either, they are held where the seat was. Boats, trains and anything that is off the ground are not reached into. `Config.Powers.ArmsOfAbyss.vehicles = false` turns it off.
* **A pinned ped is never thrown.** A blast or lash that hits a pinned ped lets it go first. A ragdoll or a push is only applied to a ped that is on foot, alive and loose.
* **Target highlight never touches the ped.** Locking onto someone shows a bobbing chevron above them, two counter-rotating rings and a faint column at their feet (all `DrawMarker`), plus a "locked" crosshair in the NUI. Entity draw-outline natives are deliberately not used on peds or players: they proved unstable and crashed servers.
* **Drawn tentacles, with the crash fix built in (2.4.0).** 2.3.0 made the smoke out of game particles; it lost the tentacles, so that mode is gone and the drawn smoke of 2.2 is the only smoke again. What 2.2 lacked is now part of the renderer rather than a mode: a cap on how much it may ask the game to draw per frame, textures made at start-up instead of at the first cast, a third to a half fewer triangles for the same picture, and nothing drawn off screen. See *If the game crashes* and *Performance*.
* **Loops only run when they have work.** Nothing in this resource runs every frame while no power is in use. See *Performance* for each loop and what it costs.
* **Hotbar keys 1-9** override weapon-slot keys, which has to be done every frame, so it is only done for players who use their powers: from the first power (or the first time the wheel opens) until ten minutes after the last. NUI sounds are synthesized with WebAudio, and game sounds use verified native sound names. Fonts are bundled locally (Cinzel, Inter; SIL OFL, licences in `ui/fonts/`).

---

## Performance

Measured by running the client scripts frame by frame against stand-in natives, in a "town" of 120 peds and 60 vehicles, and counting. These are counts of script threads woken and native calls made per frame, **not** in-game `resmon` readings; they compare versions fairly, but your own numbers will differ.

| Situation | Threads woken per frame (before → 2.4) | Native calls per frame (before → 2.4) |
|---|---|---|
| Nothing active, player never used a power | 1.19 → **0.09** | 9.8 → **0.1** |
| Shadow Play | 3.17 → 2.14 | 34 → 18 |
| Aiming a power at a person | 2.19 → 2.12 | 403 → **65** |
| Tenebrous Form | 4.19 → 3.19 | 48 → 43 (22 of them block the fire and weapon keys) |
| Armor of the Abyss, once formed | 3.18 → 1.16 | 14 → 10 |
| Arms of the Abyss, six idle arms | 3.72 → 2.33 | see the next table |

What was changed, loop by loop:

* **Weapon-key block** (keys 1-9): was the one loop that ran every frame for every player, forever. Now it runs only for players who use their powers (see *Decisions*).
* **HUD state**: was built and encoded four times a second for everyone; now only while a power, a cooldown or an aim is in progress. The separate "death closes the wheel" loop was folded into it.
* **Each active power** has one loop. Death and respawn are checked four times a second instead of every frame, and a power that only needs an occasional look says so and sleeps in between (Tenebrous Form 200 ms, Armor of the Abyss 500 ms once it has formed).
* **Other players' powers**: one loop while any exist, none otherwise. It sleeps when the caster is out of sight, and who an arm holds is looked up twice a second instead of every frame.
* **Screen tint**: the loop ends as soon as a fade has settled (it used to run every frame for as long as the tint was on).
* **Modifiers** (speed, damage taken, alpha...): renewed every frame only while one of them needs it (move rate, no firing, wetness, walking through things); otherwise twice a second.
* **Holds**: every frame only for a player who is held themselves (their keys must be blocked each frame); held NPCs are looked at five times a second.
* **The search for NPCs left pinned by mistake** scanned every ped every four seconds on every client, forever. It now runs only while a power is about, and for a minute after.
* **Looking for people** (aiming, who is in reach): one question per ped first (where is it?), the rest only for the few that are close. Aiming looks at the world about 16 times a second instead of every frame; the marker is still drawn and the keys still read every frame.
* **Per-frame tables**: the option tables handed to the renderer, the control lists and the lists of held victims were built anew every frame; they are now made once and refilled.
* **Waiting for a file to load** (animation, particles) polls every 50 ms, not every frame.

What still runs every frame, because the game forgets it after one frame: drawing smoke and markers while a power shows them, blocking keys while you aim, are held, or are in Tenebrous Form, and hiding what stands in a Shroud of Absence.

### What the smoke costs

Every triangle of smoke is one request to the game per frame. The same picture now takes a third to a half fewer:

| Scene, full detail | 2.2 | 2.4 |
|---|---|---|
| Arms of the Abyss, six idle arms | 936 | **516** |
| Arms of the Abyss, three victims (one held, one coiled, one cocooned) | 1,536 | **876** |
| Black Metamorphosis | 840 | **420** |
| Shroud of Night, seen from outside | 702 | **382** |
| Shroud of Night, the caster's view | 434 | **290** |

How: the frayed body keeps every point of its curve, but the soft violet edge and the thin winding strands, which have no sharp features, use every second point, and the dense spine that used to be a strip of its own is part of the body's picture (`textures/limb.png`). In a software render of the same scene the two versions differ by less than a quarter of one brightness step per pixel. On top of that, smoke that is off screen is not drawn at all (`Config.Draw.cull`).

If you need it cheaper still: `Config.Draw.detail = 2` (one winding strand instead of two), `1` (none) or `0` (half the points); `Config.Draw.maxTriangles = 600` makes busy scenes thin out sooner; `strands = 0`; fewer `tentacles` for Arms of the Abyss or Black Metamorphosis; `look = 'dome'` for the Shroud. `/obt_smoke` tries all of these live for one player, and `/obt_debug` shows the count.

---

## If the game crashes

### What the crash dump of 24 December showed

* The game crashed **half a second after an Arms of the Abyss cast that seized someone straight away**, most likely on 2.2.0.
* The crash was **not inside a script call**. The game's main loop used one of its own objects and found that object's memory overwritten with what read as two map coordinates. That is memory corruption: something wrote positions beyond the space it owned.
* The dump **cannot name what did the writing**.

The leading suspect is the amount of smoke. Every triangle of smoke is a request made of positions, and the game keeps what all scripts ask it to draw in a store of fixed size. 2.2.0 asked for 940 to 2,740 triangles a frame with six arms. No limit is published for GTA V; FiveM's own code for Red Dead Redemption 2, a sister engine, accepts at most 1,024 such requests a frame. This is a suspicion, not a proof.

### What 2.4.0 does about it

| Suspect | In 2.2.0 | In 2.4.0 |
|---|---|---|
| Too many polygons asked for in one frame | up to about 2,740 | **never more than 900** (`Config.Draw.maxTriangles`), for all powers together. The same look needs a third to a half fewer triangles than before, so six idle arms (516) and most grabs fit at full detail; a scene that would not fit loses fine detail evenly instead of whole tentacles. Players cannot raise the cap with `/obt_smoke`; only `config.lua` can. |
| Textures created at the moment of the first cast | yes | **made two seconds after the resource starts**, not used until half a second later, and not used at all if one of them fails to load |
| Third-party particle files (`rnt_*_arcane`) | played | **played again**, at your request: these are the lights and sigils |

So two of the three suspects are dealt with and the third is back on purpose. I think the polygon count is by far the most likely cause, but I cannot prove it, and nothing here has been run in GTA V.

### If a client still crashes

1. Set `Config.FX.streamed = false` and restart the resource. The lights fall back to the game's own effects. If the crashes stop, the particle pack was the cause.
2. If not: `/obt_smoke off` (any player, lasts until they leave) removes every bit of drawn smoke; particles, pools, sounds and the grab still happen. No crash with the smoke off means the drawing is the cause: use `/obt_smoke 400` or `/obt_smoke detail 1` to find a level that holds, then put it in `config.lua`. `/obt_smoke plain` separates the textures from the triangles.
3. Send me the crash zip. With `Config.DevMode = true` its log names every power that started and stopped, so no preparation is needed.

### The two logs

1. **`obt_drops.log`** (server, automatic). When a player drops while a power is up or within 30 s of casting, one line is written to the server console and to `obt_drops.log` in this resource's folder: the drop reason FiveM reports (for a crash it contains the crash signature), the powers that were active, and the last dozen things that player's client asked for.
2. **`/obt_trace`** (client). Turn it on before testing, or set `Config.Dev.trace = true`. Every power start and stop, every hold, and every action on a ped (with its model and type) is printed to F8. FiveM writes the same lines to `CitizenFX.log` in `%localappdata%\FiveM\FiveM.app\logs`, so after a crash the last `TRACE` lines say what this resource was doing.

---

## Uncertain until tested in game

These were checked statically but can only be confirmed in GTA:

* **Arms of the Abyss on vehicles (2.4.1):** taking someone out of a seat with `ClearPedTasksImmediately` and moving them in the same frame is a common pattern, but I have not watched it in game. A car driven by another player is stopped by that player's own game, so it may roll a little further on your screen. If victims end up in odd places, `Config.Powers.ArmsOfAbyss.vehicles = false` is the switch.
* **The smoke itself:** tentacles, wisps and the Shroud are drawn with `DrawTexturedPoly` and four textures made from `textures/*.png` two seconds after the resource starts. Until they exist, and if they fail to load, plain dark strips are drawn instead (thinner and flatter, but still continuous). How dense the smoke reads against a bright sky or at night needs a look in game: tune `Config.Draw.smoke`, `halo` and `thickness`.
* **Pools of pitch** use the game's splash decals tinted black (`AddDecal`). Some surfaces don't take decals; nothing breaks if one doesn't show.
* **Complete darkness** is a black NUI layer. It covers the game and the minimap but not this resource's own HUD. Whether a blinded player can still be guided by game audio is up to GTA.
* **Streamed arcane particles:** their names and scales were read from the `werewolf-spellcraft` source, not seen in game. They keep their own violet colour (they can't be tinted). They were one of the three crash suspects (see *If the game crashes*).
* **DLC particles:** the game's own first candidates (`scr_sum2_hal`, `scr_srr_hal`, `scr_xt_trip`) need a recent game build. Each slot falls back to base-game smoke, then to drawn wisps. `/obt_fx` shows which ones load on your server.
* **Timecycle fallback:** "invalid timecycle" detection uses `GetTimecycleModifierIndex() == -1`. If a modifier silently does nothing, the NUI vignette still darkens the screen.
* **Alpha sync:** `SetEntityAlpha` on player peds is applied on every client through the `obtShade` state bag. The exact blend of alpha with the charred shader may look different from what is described here.
* **NPC ownership migration:** an NPC that changes network owner during a grab is released through the server or by the 4-second sweep, so it can stay pinned a few seconds longer than the grab lasted.
* **The solid Shroud:** it is made solid by soft black discs stacked toward the viewer behind a wall of smoke columns. I expect it to hide everything inside from every side, but have not seen it in game. With `look = 'dome'` it is the game's sphere marker instead: certainly solid, but with a hard edge.
* **The triangle cap and the game's limit:** the cap is `Config.Draw.maxTriangles` (900). How many the game really tolerates is not published, and other drawing resources share the same room, so 900 is a cautious guess below the one number that is known for a sister engine (1,024). Six arms that all cocoon their victims want about 1,660 triangles at full detail and are drawn with 768 inside the cap (half the points along each limb, no winding strands). `/obt_debug` and `/obt_smoke` show the live count, the peak and the detail level.
* **Off-screen culling:** whether smoke can be on screen is worked out from the camera's position, direction and field of view, with a wide margin (it covers screens up to 32:9; three monitors side by side are wider than that). If smoke ever vanishes at the edge of the picture, `Config.Draw.cull = false` (or `/obt_smoke cull off`) draws everything again.
* **The first hotbar key press:** keys 1-9 are blocked from picking weapons from the moment a player first uses a power or opens the wheel. Whether that already catches the very first key press depends on the order in which the game handles a key and this script hears of it; if not, that one press may also switch weapon. `Config.Hotbar.blockWeaponKeys = 'always'` avoids it at the cost of a small loop for every player.
* **Performance numbers:** the figures under *Performance* are counts from the test harness, not `resmon` readings.
* **Shroud of Absence:** relies on `SetEntityLocallyInvisible` every frame for entities inside. Vehicles with occupants hide their occupants too, but attached props of other resources may still render.
* **Feel of the modifier natives** (`SetPlayerMeleeWeaponDamageModifier`, `SetPlayerWeaponDefenseModifier`, `SetPedMoveRateOverride`, `SetRunSprintMultiplierForPlayer`): names and argument counts are verified, but how much faster, stronger or tougher you feel needs tuning in game. `GetPlayerMaxArmour` is used for the armour fill; if it reports 0, 100 is used.

No native used by this resource is missing from the CitizenFX natives database. The checker covers names, client/server side and argument counts, so there is no "unverified natives" list beyond the behavioural items above.
