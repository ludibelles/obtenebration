# Obtenebration – standalone Lasombra shadow powers for FiveM

The five core Obtenebration powers and Shadowstep from *Vampire: The Masquerade 20th Anniversary Edition*, plus four Obtenebration combination disciplines from *Lore of the Clans*. Every power has a visible, audible effect in GTA V. No framework, character data, dice, database or setup is needed.

The darkness is drawn as smoke: every tentacle is one continuous strand of black smoke, and loose smoke rises in long wisps. The look matches the `werewolf-spellcraft` resource (same violet, same soft strips, same pools of pitch), so the two sit together on one server.

> **Honesty note:** this resource was written and statically checked outside the game: Lua 5.4 syntax, every native name, side and argument count, and every particle, sound, timecycle, post-fx, animation, camera-shake, model and weapon name were checked against the CitizenFX and GTA V data. The smoke was also drawn in a software mock-up of the same maths to judge its shape. It has **not** been run inside GTA V. Use `TESTING.md` and `/obt_all` for the first in-game pass.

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
| ••• | **Arms of the Abyss** | V20 p.189 | self | Six tall, thick arms of black smoke rise from a pool of pitch 3.5 m ahead and seize anyone within 10 m: victims writhe, are pinned and take damage. An arm either holds on at the chest, coils round the torso, or winds round the victim from knees to neck. Grabbed players mash **Space** to escape. **X** releases everyone. |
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
| `/obt_smoke [off \| on \| plain \| textured \| <number> \| detail <0-3>]` | everyone | Shows or changes how the smoke is drawn for you, until you leave: off or on, plain strips or textured, the triangle budget per frame, the highest detail level. Made for crash testing; see *If the game crashes*. |
| `/obt_all` | dev | Self-test: fires every power in turn with automatic targets. It checks each power's effect, then checks its cleanup (alpha, camera, freeze, invincibility, visibility, fade, particles, entities), and prints PASS/FAIL to chat, F8 and an on-screen panel. It spawns a test dummy if there isn't one. |
| `/obt_tp [clear]` | dev | Spawns a stand-still test dummy 5 m ahead (1000 HP, HP label overhead, max 3). `clear` removes them. |
| `/obt_fx [slot \| asset effect [once]]` | dev | Plays every particle candidate 3 m ahead and reports OK/FAIL for each (the optional streamed ones report SKIP when no resource streams them). Pass a slot name (`wisp`, `cloud`, ...) to test one slot, or an asset and effect pair to test any particle. |
| `/obt_dots [obtenebration] [fortitude]` | dev | Shows your dots and what Armor of the Abyss gives you for them. With numbers, sets your own dots (for testing). |
| `/obt_trace` | dev | Toggles crash tracing: every power start/stop and every action on a ped is printed to F8, and so to FiveM's log file. See *If the game crashes*. |
| `/obt_debug` | dev | Toggles an overlay: active powers with time left and particle/entity/camera counts, resolved particle slots, smoke triangles drawn, holds, remote visuals, camera and timecycle state, and recent errors. |
| `obt_admin_stop <id> [powerId]` | server console / ACE | Stops a player's powers. |

"dev" means anyone while `Config.DevMode = true`; otherwise players with the ACE `obtenebration.dev`.

---

## Configuration (`config.lua`)

Everything is in `config.lua` and commented. The main switches:

* `Config.DevMode` (default **true**): all powers unlocked, no blood cost, no cooldowns, dev commands for everyone.
* `Config.UseBlood` (default **false**): optional built-in Blood pool. The server holds and validates it, the HUD shows pips, and it regenerates slowly (`Config.Blood`). Costs apply only when DevMode is off.
* `Config.Access.mode`: `'all'` or `'ace'` (`obtenebration.use`, or `obtenebration.power.<Id>` per power) when DevMode is off.
* `Config.DisabledPowers`: list power ids here to remove them from the wheel and the server.
* `Config.Hotbar.slots`: which power is on keys 1-9.
* `Config.UI`: `reducedEffects` (softer shakes, vignettes and post-fx; no NUI animation), `volume`, HUD toggles, accent colour.
* `Config.Sync.radius`: how far away other players see your effects (default 200 m).
* `Config.Security`: server sanity limits (range tolerance, maximum damage per action, hold duration, rate limits).
* `Config.FX`: particle candidate chains per slot, and `streamed` (whether to use the arcane particles of `werewolf-spellcraft` when that resource is running). `Config.Sounds`: game sound names.
* `Config.Dots`: how many dots of `Obtenebration` and `Fortitude` everyone has unless your server says otherwise (default 5 and 5, at most `max`). See *Dots* below.
* `Config.Peds`: which peds the powers may seize, throw, drag or frighten. `animals` (default **false**), `inVehicles` (default **false**), `scripted` (default true; peds other resources created).
* `Config.Draw`: the smoke. `smoke` and `halo` are its colours (body and violet edge), `thickness` and `strands` shape every tentacle, `pools` turns the pools of pitch on or off. `maxTriangles` (default **900**) is how many triangles of smoke all powers together may draw in one frame; the renderer keeps inside it by dropping fine detail first (`detail` sets the highest level it ever uses, 3 to 0). `ribbons = false` draws no smoke at all, `textured = false` draws plain strips without our own textures, `textureDelay` is how long after the resource starts the textures are made. `sight` and `detailRange` limit distance (beyond `detailRange` metres a tentacle is drawn without its fine strands).
* `Config.Powers.ArmsOfAbyss`: `tentacles` (how many), `length`, `thickness`, `spread`, `reach`; `wrapChance` and `cocoonChance` set how often an arm coils round its victim or winds round all of them; `coilTurns` and `cocoonTurns` set how tightly.
* `Config.Powers.BlackMetamorphosis`: `tentacles`, `tentacleLength`, `tentacleThickness`.
* `Config.Powers.ShroudOfNight`: `radius`, `darkness` (1.0 = complete), `outsideOpacity` (1.0 = nobody sees in), `casterOpacity` (0.14 = a faint ghost; 0 = the caster sees only the ring), `casterSees`, `prompt`.
* `Config.Powers.ArmorOfTheAbyss`: `reductionPerDot` (0.03 = 3 % per dot), `maxReduction` (the cap, 0.75) and `armorFill` (1.0 = fill the armour bar on cast, 0 = leave it).
* `Config.Dev.trace`: start with crash tracing on (same as `/obt_trace`).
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

Smoke is drawn per frame from `onTick`: `Draw.Tentacle(base, tip, t, opts)` for one strand of smoke between two points, `Draw.Wisp(base, t, opts)` for a rising wisp, `Draw.Wisps(center, t, opts)` for a ring of them, and `Draw.Pool(pos, size, seconds)` for a pool of pitch on the ground.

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
textures/                          smoke.png, wisp.png, puff.png – the smoke textures (made by tools/make_textures.py)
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
* **Smoke, not balls.** Tentacles used to be chains of sphere markers. Each is now one continuous strip of smoke along the same moving curve (so they behave exactly as before): a wide violet edge, a frayed black body and a dense spine, with thin strands winding round it. Loose smoke is long rising wisps. No sphere markers are left anywhere.
* **Uniform with `werewolf-spellcraft`.** Taken from it: the camera-facing soft textured strips, the violet (`70, 40, 120` and `150, 80, 255`), pools of pitch on the ground, and the rule that nothing is ever drawn *on* a ped. Its arcane particles (hand glow, aura, mist, collapse, dash, hit, blast) are the first choice for the matching effects here. Its runes, circles and glyphs are **not** used.
* **The arcane particles are not bundled.** They are a third-party pack that `werewolf-spellcraft` streams. This resource plays them when that resource is running and falls back to the game's own smoke when it isn't, in whichever order the two start. Copying the files here would stream the same particle names twice. `Config.FX.streamed = false` turns this off.
* **Shroud of Night stays put and looks different to each person.** It doesn't move. For everyone but the caster: inside, the whole screen is black, with the HUD kept on top so the prompt and the wheel still show; outside, the cloud is solid (`outsideOpacity`). It is made solid by stacking soft black discs between the viewer and the middle of the cloud, behind a wall of smoke columns, so people in the near half are hidden as well. The caster gets the same cloud at `casterOpacity` and is never blinded. "Shroud of night prompt" in the request was read as: people inside should be told what is happening, so they get a prompt bar for as long as they are inside (`prompt = false` removes it).
* **Armor of the Abyss scales with dots.** Reduction = `reductionPerDot` x (Obtenebration dots + Fortitude dots), capped at `maxReduction`. This resource has no character sheets, so the dots come from `Config.Dots` unless your server sets them (see *Dots*). 5 + 5 was chosen as the default so the power is worth casting out of the box. The armour bar is filled to the player's maximum on cast and never lowered; the armour is not taken back when the power ends. The reduction applies to weapon and melee damage.
* **More, longer, thicker tentacles.** Arms of the Abyss went from 4 arms of 3.2 m to 6 arms of 4.6 m, 40 % thicker, standing on a wider ring. Black Metamorphosis went from 4 short arms to 6 that reach about 1.7 m. `thickness` is per power; `Config.Draw.thickness` still scales all smoke.
* **Tentacles that cover the victim.** Each grab rolls once: 35 % wind round the victim from knees to neck, 45 % coil round the torso, 20 % hold on at the chest as before. The coil is the same strand of smoke carried on round the body, laid flat on it like a bandage, so it has no seam. Everyone sees the same style on the same victim.
* **Which peds are touched.** By default animals and peds sitting in vehicles are left alone (`Config.Peds`). Pinning an animal or freezing a ped half out of a car door were the likeliest sources of the "ped issues", and animals have no skeleton for the writhing animation or the coil.
* **A pinned ped is never thrown.** A blast or lash that hits a pinned ped lets it go first. A ragdoll or a push is only applied to a ped that is on foot, alive and loose.
* **Target highlight never touches the ped.** Locking onto someone shows a bobbing chevron above them, two counter-rotating rings and a faint column at their feet (all `DrawMarker`), plus a "locked" crosshair in the NUI. Entity draw-outline natives are deliberately not used on peds or players: they proved unstable and crashed servers.
* **A cautious smoke budget.** After the crash dump of 24 December the default went from 4,000 to 900 triangles a frame, and the renderer lowers its detail by itself to stay inside it. The busiest scenes lose their finest strands; that is the working effect chosen over the fuller look. Raise `Config.Draw.maxTriangles` if your server proves stable with more.
* **Hotbar keys 1-9** override weapon-slot keys by default. NUI sounds are synthesized with WebAudio, and game sounds use verified native sound names. Fonts are bundled locally (Cinzel, Inter; SIL OFL, licences in `ui/fonts/`).

---

## If the game crashes

### What the crash dump of 24 December showed

* The game crashed **half a second after an Arms of the Abyss cast that seized someone straight away**. The log shows this resource's first three particle effects of that cast, then the crash 516 ms later.
* The crash was **not inside a script call**. The game's main loop called one of its own objects and found that object's memory overwritten. What had been written there reads as two decimal numbers in the range of map coordinates. That pattern is memory corruption: something wrote positions beyond the space it owned.
* The dump does not include the memory around that object or the game's own code, so it **cannot name what did the writing**. The crash address (`GTA5_b3889.exe+4E44F4`) matches no public report I could find.
* The log does not say which version was running or whether the crashed player was the caster or a bystander. 2.2.0 had been merged a few hours before, so it was most likely 2.2.0.

The leading suspect is the amount of smoke. Every triangle of smoke is one request to the game, and the game keeps what all scripts ask it to draw in a store of fixed size. Version 2.1.0 asked for about 700 triangles a frame, 2.2.0 for 940 to 2,740 with six arms, and other resources that draw (for example `werewolf-spellcraft`'s pillars and beams) use the same store. It is by far the largest stream of positions this resource sends to the game, and it starts at the moment of the cast. This is a suspicion, not a proof. No limit is published for GTA V; FiveM's own code for Red Dead Redemption 2, a sister engine, accepts at most 1,024 such requests a frame.

### What 2.2.1 changes

* **A budget of 900 triangles a frame** for all smoke together (`Config.Draw.maxTriangles`, was 4,000). The renderer chooses a detail level every frame so that a busy scene loses its dense spine and winding strands first, then half its points. Whole tentacles are cut only if even that does not fit. Six idle arms now draw about 600 triangles, six arms all cocooning victims about 770.
* **The smoke textures are made two seconds after the resource starts**, not at the first cast, and are not used until half a second after that. A texture that fails to load now means plain strips instead of drawing with an incomplete set.
* **`/obt_smoke`** changes the smoke for one player while the game runs (see the test below).
* **Breadcrumbs.** With `Config.DevMode = true`, every power start, power stop and remote power is printed as a `TRACE` line even when `/obt_trace` is off, so the next crash log names the power without preparation.

### The test, if it still crashes

1. Cast Arms of the Abyss next to a `/obt_tp` dummy a few times. If the crash is gone, the budget was the fix.
2. If it crashes: rejoin, type **`/obt_smoke off`**, cast again. Tentacles are invisible now; particles, pools, sounds and the grab still happen.
   * No crash with the smoke off: the drawing is the cause. Use `/obt_smoke 400` or `/obt_smoke detail 1` to find a level that holds, then put it in `config.lua` (`maxTriangles`, `detail`). `/obt_smoke plain` separates the textures from the triangles.
   * Still a crash with the smoke off: it is not the drawing. Try `Config.FX.streamed = false` (no arcane particles from the other resource), and cast once with nobody in reach (no grab).
3. Send me the new crash zip. With 2.2.1 its log says which power ran; the more of the steps above you have tried, the fewer suspects remain.

### The two logs

1. **`obt_drops.log`** (server, automatic). When a player drops while a power is up or within 30 s of casting, one line is written to the server console and to `obt_drops.log` in this resource's folder: the drop reason FiveM reports (for a crash it contains the crash signature), the powers that were active, and the last dozen things that player's client asked for.
2. **`/obt_trace`** (client). Turn it on before testing, or set `Config.Dev.trace = true`. Every power start and stop, every hold, and every action on a ped (with its model and type) is printed to F8. FiveM writes the same lines to `CitizenFX.log` in `%localappdata%\FiveM\FiveM.app\logs`, so after a crash the last `TRACE` lines say what this resource was doing.

---

## Uncertain until tested in game

These were checked statically but can only be confirmed in GTA:

* **The smoke itself:** tentacles, wisps and the Shroud are drawn with `DrawTexturedPoly` and three textures made from `textures/*.png` two seconds after the resource starts. Until they exist, and if they fail to load, plain dark strips are drawn instead (thinner and flatter, but still continuous). How dense the smoke reads against a bright sky or at night needs a look in game: tune `Config.Draw.smoke`, `halo` and `thickness`.
* **Pools of pitch** use the game's splash decals tinted black (`AddDecal`). Some surfaces don't take decals; nothing breaks if one doesn't show.
* **Complete darkness** is a black NUI layer. It covers the game and the minimap but not this resource's own HUD. Whether a blinded player can still be guided by game audio is up to GTA.
* **Streamed arcane particles:** their names and scales were read from the `werewolf-spellcraft` source, not seen in game. They keep their own violet colour (they can't be tinted).
* **DLC particles:** the game's own first candidates (`scr_sum2_hal`, `scr_srr_hal`, `scr_xt_trip`) need a recent game build. Each slot falls back to base-game smoke, then to drawn wisps. `/obt_fx` shows which ones load on your server.
* **Timecycle fallback:** "invalid timecycle" detection uses `GetTimecycleModifierIndex() == -1`. If a modifier silently does nothing, the NUI vignette still darkens the screen.
* **Alpha sync:** `SetEntityAlpha` on player peds is applied on every client through the `obtShade` state bag. The exact blend of alpha with the charred shader may look different from what is described here.
* **NPC ownership migration:** an NPC that changes network owner during a grab is released through the server or by the 4-second sweep, so it can stay pinned a few seconds longer than the grab lasted.
* **The solid Shroud:** it is built from see-through layers, so "solid" depends on how the game blends them. If people inside can still be made out from some angle, raise `radius` slightly or tell me the angle. From directly above (a helicopter) the discs are thinnest.
* **Coils:** they are placed from the victim's pelvis, neck and calf bones with a fixed radius, so on a very large or crouching ped a coil can clip the body or stand off it. An arm that points almost straight at your camera is drawn end-on and can look ragged.
* **Triangle count and the game's limit:** the budget is `Config.Draw.maxTriangles` (900). At full detail six idle arms would draw about 940 triangles and six cocooning arms about 2,740; inside the budget they draw about 600 and 770. How many the game really tolerates is not published, and other drawing resources share the same room, so 900 is a cautious guess: lower it if crashes continue, raise it if you want the full look and it proves stable. `/obt_debug` and `/obt_smoke` show the live count, the peak and the detail level.
* **Shroud of Absence:** relies on `SetEntityLocallyInvisible` every frame for entities inside. Vehicles with occupants hide their occupants too, but attached props of other resources may still render.
* **Feel of the modifier natives** (`SetPlayerMeleeWeaponDamageModifier`, `SetPlayerWeaponDefenseModifier`, `SetPedMoveRateOverride`, `SetRunSprintMultiplierForPlayer`): names and argument counts are verified, but how much faster, stronger or tougher you feel needs tuning in game. `GetPlayerMaxArmour` is used for the armour fill; if it reports 0, 100 is used.

No native used by this resource is missing from the CitizenFX natives database. The checker covers names, client/server side and argument counts, so there is no "unverified natives" list beyond the behavioural items above.
