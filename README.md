# Obtenebration – standalone Lasombra shadow powers for FiveM

Thirteen Obtenebration powers from *Vampire: The Masquerade 20th Anniversary Edition* and *Lore of the Clans*, plus four Obtenebration combination disciplines from *Lore of the Clans*. Every power has a visible, audible effect in GTA V using game natives only. No framework, character data, dice, database or setup is needed.

> **Honesty note:** this resource was written and statically checked outside the game: Lua 5.4 syntax, every native name, side and argument count, and every particle, sound, timecycle, post-fx, animation, camera-shake, model and weapon name were checked against the CitizenFX and GTA V data. It has **not** been run inside GTA V. Use `TESTING.md` and `/obt_all` for the first in-game pass.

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
| • | **Shadow Play** | V20 p.188 | self, toggle | Black wisps on your hands, feet and head; a faint ring around you. Nearby NPCs panic, flee and can't aim. You are near-silent and the AI ignores you. |
| •• | **Shroud of Night** | V20 p.189 | aim at ground | A black smoking sphere. Inside it the screen goes pitch dark and sways, NPCs can't aim and mortals flee. Hold **G** to drift it toward your crosshair. |
| ••• | **Arms of the Abyss** | V20 p.189 | self | Four animated tentacles erupt 3 m ahead and grab anyone within 9 m: victims writhe, are pinned and take damage. Grabbed players mash **Space** to escape. **X** releases everyone. |
| •••• | **Black Metamorphosis** | V20 p.189-190 | self, toggle | Your body turns charred and dark with an aura, and four tentacles sway from your back. You take 40 % damage and deal 2.5x melee damage. **H** lashes everything in front of you; nearby mortals flee. |
| ••••• | **Tenebrous Form** | V20 p.190 | self, toggle | You become a near-transparent smoke cloud: invulnerable to everything, faster, unarmed and ignored, and you pass through people and cars. |
| ••••• • | **The Darkness Within** | V20 p.191 | target a ped | A flowing beam of shadow links your mouth to the target. Their health drains and you heal by half of it. |
| ••••• • | **Shadow Perspective** | LotC p.124 | aim at a point | The camera moves to the aimed shadow and the image turns film-noir. Look around with the mouse; your body kneels, translucent. **E/Backspace** returns. As in the book, you don't feel blows to your body. |
| ••••• • | **Shadowstep** | V20 p.191 | aim at a point **or** a ped | A quick fade with smoke at both ends: you step to the aimed point. Aim at a person and they are dragged to you instead. |
| ••••• •• | **Shadow Lair** | LotC p.124 | aim at a point | Mid-step, you vanish into a black void outside existence: unseen, untouchable and unseeing. **E** emerges at the marked shadow, **Backspace** emerges where you entered. |
| ••••• •• | **Shadow Twin** | V20 p.191 | self, toggle | A dark, translucent clone with an aura follows you and attacks whoever you free-aim at. If it dies, the backlash hurts you. |
| ••••• ••• | **Oubliette** | V20 p.192 | target a ped | A rotating cage of shadow bars and a smoke column. The target is pinned, cowers and suffocates. A trapped player's screen goes black with a heartbeat. |
| ••••• ••• | **Shadow Watchtower** | LotC p.124 | self, toggle | You dissolve into a dark smudge on the ground, almost indestructible. **E** lets you aim and shift to another shadow; **Backspace** re-forms you. |
| ••••• •••• | **Ahriman's Demesne** | V20 p.192 | self (channel) | A 3 s channel with a growing red ring, shadow columns and rising shake, then a black blast: everything within 16 m is hurled and hurt, and vehicles are wrecked with their windows burst. |

### Combination Disciplines (Lore of the Clans)

| Combination | Requires | Use | What you see |
|---|---|---|---|
| **Fear of the Dark** | Presence ••, Obtenebration •• (p.125) | self | Writhing shadow-shapes rise around up to 5 nearby people. NPCs flee and can't aim. A player victim's screen darkens and sways, with a heartbeat and shapes around them. |
| **Armor of the Abyss** | Obtenebration •••, Fortitude ••• (p.124-125) | self, toggle | Strands of shadow rise and wrap you, then harden into dark smoking plates. You take 35 % damage. |
| **Shroud of Absence** | Obfuscate •••, Obtenebration ••• (p.125) | aim at ground | An area nobody looks at. People and cars inside are **not rendered** for anyone standing outside, and the AI ignores a player inside. Only the caster sees its faint outline. Hold **G** to walk it. |
| **Shadow Mark** | Dominate •••, Obtenebration ••••• • (p.125) | target a ped, toggle | Marks a person with a purple ground sigil. While the mark lasts, press **J** to Shadowstep to their side from any distance. |

Not included, by your instruction or because there's nothing to see in GTA:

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
| **E** / **Left mouse** | Confirm a target, leave a camera power, or emerge from the Shadow Lair. |
| **Backspace** / **Esc** | Cancel targeting, leave a camera power, or return from the Lair to where you entered. |
| **G** (hold) | Move Shroud of Night or Shroud of Absence toward your crosshair. |
| **X** | Arms of the Abyss: release everyone. |
| **H** | Black Metamorphosis: tentacle lash. |
| **J** | Shadow Mark: step to your mark. |
| **Space** (mash) | Break free of a tentacle grab (as the victim). |

F6, 1-9 and J are FiveM key mappings, so each player can rebind them in *Settings > Key Bindings > FiveM*. The other keys are GTA control indices in `Config.Keys`.

Pressing a power that is already active turns it off.

---

## Commands

| Command | Who | What it does |
|---|---|---|
| `/obt` | everyone | Toggles the wheel. |
| `/obt_stop` | everyone | Emergency stop: ends all powers and resets every screen effect, camera, modifier and hold. |
| `/obt_all` | dev | Self-test: fires every power in turn with automatic targets. It checks each power's effect, then checks its cleanup (alpha, camera, freeze, invincibility, visibility, fade, particles, entities), and prints PASS/FAIL to chat, F8 and an on-screen panel. It spawns a test dummy if there isn't one. |
| `/obt_tp [clear]` | dev | Spawns a stand-still test dummy 5 m ahead (1000 HP, HP label overhead, max 3). `clear` removes them. |
| `/obt_fx [slot \| asset effect [once]]` | dev | Plays every particle candidate 3 m ahead and reports OK/FAIL for each. Pass a slot name (`wisp`, `cloud`, ...) to test one slot, or an asset and effect pair to test any particle. |
| `/obt_debug` | dev | Toggles an overlay: active powers with time left and particle/entity/camera counts, resolved particle slots, holds, remote visuals, camera and timecycle state, and recent errors. |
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
* `Config.FX`: particle candidate chains per slot. `Config.Sounds`: game sound names. `Config.Draw`: marker colours.
* `Config.Powers.<Id>`: every number for every power (duration, cooldown, blood, range, damage, radius, speed...). Power defaults come from `Config.PowerDefaults`.
* `Config.Hooks`: optional `onActivate` / `onDeactivate` callbacks, empty by default. A server `onActivate` that returns `false` vetoes an activation.

Exports for other resources (optional; nothing needs them):

* Client: `Activate(id)`, `Stop(id)`, `StopAll()`, `IsActive(id)`, `GetActive()`.
* Server: `IsPowerActive(src, id)`, `GetActivePowers(src)`, `GetBlood(src)`, `SetBlood(src, n)`, `StopPower(src, id)`.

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

To show the effect to other players, call `ctx:relay('start', data)` and add `remote = { start, tick, stop }`. One-shot bursts (`ctx:burst`) are relayed automatically. Use `ctx:act(ped, 'damage'|'blast'|'freeze'|'grab'|'release'|'pull'|'flee'|'blind'|'terror', params)` for anything that changes another ped: it runs on whichever machine owns that ped.

---

## Architecture

```
config.lua, shared/util.lua        settings, helpers (cooldown/blood rules, logging, hooks)
server/state.lua, server/main.lua  authority: permissions, cooldowns, blood, validation, relays, cleanup
client/core/                       ui · sfx · screen · fx · draw · mods · shade · act · targeting · remote · runner
client/powers/*.lua                one file per power (13 + 4 combination disciplines)
client/main.lua, client/dev.lua    wheel, hotbar, HUD state, exports · dev commands
ui/                                NUI (HTML/CSS/JS), local fonts (SIL OFL), synthesized sounds
```

* **Server owns:** active powers, cooldowns, blood, expiry (`obt:forceStop`), `playerDropped` cleanup, and relaying visuals. It validates all client data:
  * power id and permission
  * coordinates clamped to range plus tolerance
  * target players and network ids must exist and be in range
  * action parameters sanitised and capped
  * rate limits on actions and relays
* **Client owns:** targeting, camera, particles, screen effects, animations, its own spawned entities and its own ped.
* **Actions on other peds** (damage, freeze, grab, pull, flee, blind, terror) run on the machine that owns the ped. The server forwards them to the victim player, or to the NPC's network owner.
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
| Disconnect | `playerDropped` relays `stop` to the audience and releases every freeze or grab the player caused. Victims also time out their own holds locally. |
| Resource stop | Every module stops its own state: powers, particles and assets, holds, remote visuals, modifiers, timecycles, cameras, screen fade, state bags and test dummies. |
| `/obt_stop` | All of the above, client-side, at once. |

Per power, beyond the shared path:
* **Shroud of Night / Absence:** leave the darkness or stop hiding entities; pop the "inside" modifier.
* **Arms:** release every grab.
* **Oubliette:** release the victim.
* **Shadowstep / Shadow Mark:** fade the screen back in.
* **Lair:** emerge at the entry point and hide the void.
* **Twin:** delete the twin and clear its look.
* **Perspective / Watchtower:** stop the kneel animation and close the shift picker.
* **Ahriman:** stop the shake and the channel bar.

---

## Decisions

* **No dice, Willpower, generations or clans.** Every activation succeeds unless it is on cooldown, short of blood (opt-in) or has no valid target, as requested. Book numbers became fixed, configurable values: one blood point is a config cost, and "per success" became a config count (Arms tentacles, Fear of the Dark targets).
* **"Must stand in shadow" / "line of sight" rules:** line of sight is honoured through raycast targeting. GTA has no per-pixel light query, so "standing in shadow" is not checked.
* **Shadow Mark** marks any targetable person, because there is no Dominate in this resource.
* **Shadow Lair** emerges at a shadow marked when you enter (the book's "different shadow" after Shadowstep), since you can't see out of the void to choose one later. It lasts 30 s instead of an hour so it can be tested; change `duration` in config.
* **Shadow Watchtower** takes damage from nothing (the book exempts only sunlight, which GTA lacks). It is a toggle that lasts 60 s by default.
* **Tenebrous Form** lets you pass through people and vehicles near you (`SetEntityNoCollisionEntity`), but never turns off world collision, so you can't fall through the map. Climbing walls is not included.
* **Ahriman's Demesne** spares the caster by default (`affectCaster = false`); the book says it destroys "friend and foe alike". Real explosions on vehicles are off by default (`explosions = false`) because they can chain-kill bystanders.
* **The Darkness Within** heals half of what it drains (book). `breakOnDamage` (book: the darkness returns if you're attacked) is off by default to make testing easy.
* **Shadow Perspective** doesn't return you when you're hurt (book). Set `returnOnDamage = true` to change that.
* **Target highlight never touches the ped.** Locking onto someone shows a bobbing chevron above them, two counter-rotating rings and a faint column at their feet (all `DrawMarker`), plus a "locked" crosshair in the NUI. Entity draw-outline natives are deliberately not used on peds or players: they proved unstable and crashed servers.
* **Hotbar keys 1-9** override weapon-slot keys by default. NUI sounds are synthesized with WebAudio, and game sounds use verified native sound names. Fonts are bundled locally (Cinzel, Inter; SIL OFL, licences in `ui/fonts/`).

---

## Uncertain until tested in game

These were checked statically but can only be confirmed in GTA:

* **Sphere marker size:** `DrawMarker` type 28 scale may read as radius or diameter depending on build. If shroud and cage spheres look half or double size, set `Config.Draw.sphereScale` (2.0 or 0.5).
* **DLC particles:** the first candidates (`scr_sum2_hal`, `scr_srr_hal`, `scr_xt_trip`) need a recent game build. Each slot falls back to base-game smoke, then to a marker. `/obt_fx` shows which ones load on your server.
* **Timecycle fallback:** "invalid timecycle" detection uses `GetTimecycleModifierIndex() == -1`. If a modifier silently does nothing, the NUI vignette still darkens the screen.
* **Alpha sync:** `SetEntityAlpha` on player peds is applied on every client through the `obtShade` state bag. The exact blend of alpha with the charred shader may look different from what is described here.
* **NPC ownership migration:** an NPC that changes network owner during a grab or Oubliette is released by the new owner's local timeout, not instantly.
* **Shroud of Absence:** relies on `SetEntityLocallyInvisible` every frame for entities inside. Vehicles with occupants hide their occupants too, but attached props of other resources may still render.
* **Feel of the modifier natives** (`SetPlayerMeleeWeaponDamageModifier`, `SetPlayerWeaponDefenseModifier`, `SetPedMoveRateOverride`, `SetRunSprintMultiplierForPlayer`): names and argument counts are verified, but how much faster, stronger or tougher you feel needs tuning in game.

No native used by this resource is missing from the CitizenFX natives database. The checker covers names, client/server side and argument counts, so there is no "unverified natives" list beyond the behavioural items above.
