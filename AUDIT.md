# Obtenebration – Audit of the original resource (v1.0.0)

Audited: every file in the uploaded `obtenebration-main` archive (46 files: 32 Lua, 4 JS, 1 HTML, 1 CSS, 1 README, plus bridge adapters).

How claims were checked:

* **Native names and signatures:** checked against the CitizenFX natives database (`citizenfx/natives`) and FiveM's own `ext/native-decls`. The checker indexed 7,055 native names, including FiveM's Lua name mangling such as `GetGroundZFor_3dCoord`.
* **Particle assets, sounds, timecycles, post-fx and models:** checked against the GTA V data dumps (`DurtyFree/gta-v-data-dumps`: `particleEffectsCompact.json`, `soundNames.json`, `timecycleModifiers.json`, `animPostFxNamesCompact.json`, `PedList.ini`, `vehicles.json`).
* **Event dispatch:** checked against the FiveM Lua runtime (`citizen/scripting/lua/scheduler.lua`).

Nothing below was observed in-game: GTA V cannot run in this environment. Each finding comes from reading the code and checking it against the reference data above.

Severity key: **BLOCKER** = the power cannot work as shipped. **MAJOR** = it works but is wrong or leaks. **MINOR** = cosmetic or hygiene.

---

## 1. Systemic problems (affect every power)

| # | Severity | Finding | Evidence |
|---|---|---|---|
| S1 | BLOCKER | **The radial menu sends no arguments.** `ui/js/app.js` sends `fetchNUI('activate', { power: power.id, args: {} })`, and `client/main.lua` forwards `args` unchanged. Every server handler that needs `args.target`, `args.x/y/z` or `args.tx/ty/tz` gets `nil`. | `app.js` `ObtRadial.onSelect`; `server/powers/*.lua` |
| S2 | BLOCKER | **Damage never lands.** Every damage path calls `Bridge.ApplyDamage`, which is a no-op in `bridge/stub.lua`: it only prints when `Config.Debug` is on. | `bridge/stub.lua` `Bridge.ApplyDamage` |
| S3 | BLOCKER | **Dice can fail any activation.** With stub stats (2 + 2 = 4 dice, difficulty 7), each die succeeds 40% of the time and rolls a 1 10% of the time. About 1 activation in 4 yields 0 net successes and a "Failed" or "Botch" toast with no effect. | `server/dice.lua`, `bridge/stub.lua` |
| S4 | BLOCKER | **Particle cleanup crashes.** `Particles.Remove` and `Particles.StopAll` call `StopParticleFxLoopedAndRemoveEntity` and `StopParticleFx`. Neither native exists in the database (the real ones are `StopParticleFxLooped` and `RemoveParticleFx`). Calling a nil global raises "attempt to call a nil value", so every per-power cleanup function throws on its first particle. Only `pcall` in `onClientResourceStop` hides it. | `client/particles.lua` |
| S5 | BLOCKER | **The configured particle names do not exist.** Asset `scr_rcpaleo1` is not in the GTA V ptfx dump at all. `core/ent_sht_steam_sm` is not an effect (`core/ent_sht_steam` is). The asset loads fail for 5 s or the effect start silently fails, so **no power shows particles**. | `config.lua` `Config.Particles.assets`; checked against `particleEffectsCompact.json` |
| S6 | MAJOR | **Particles are spawned at fixed world coordinates** (`StartParticleFxLoopedAtCoord` at the cast position). Walking away leaves them behind, and nothing ever follows the player. | every `client/powers/*.lua` |
| S7 | MAJOR | **Particle scale is capped at 0.30** (`Config.Particles.maxScale`). Most smoke effects are barely visible at that size. | `config.lua` |
| S8 | MAJOR | **Notifications from the server never show.** `Bridge.Notify` (server side) fires `obtenebration:toast`, which no client script handles. Every server-side message is lost: Shadow Lair limits, Darkness Within resist, `/obt_test` feedback. | `bridge/stub.lua`, grep shows no handler |
| S9 | MAJOR | **The sync model is inconsistent.** Some effects go to `-1` (every player on the server): ShroudOfNight, ArmsOfAbyss, BlackMetamorphosis, TenebrousForm, ShadowTwin, Oubliette, ShadowWatchtower, Ahriman. Others go only to the caster: ShadowPlay, Steed, Shadowstep, Lair, Perspective, DarknessWithin. Deactivation (`obtenebration:deactivated`) **always** goes to the caster only, so every other client keeps broadcast particles **forever**. The `-1` broadcasts also run caster-only logic on everyone: `UIBridge.SetPowerActive('ArmsOfAbyss', true)` adds the tray icon on **every player's HUD**. | `server/powers/*.lua`, `client/main.lua` |
| S10 | MAJOR | **Nothing tells the client that a power expired.** The server stores `expiry` but only checks it lazily inside `IsActivePower`. Client visuals, alpha changes and cameras stay on indefinitely. | `server/state.lua` |
| S11 | MAJOR | **No death, respawn or disconnect safety.** `playerDropped` clears server state only: an Oubliette victim stays frozen if the caster quits, and twins or steeds are orphaned. The death watcher in `particles.lua` stops particles but leaves powers "active", so alpha, collision and cameras persist. | `server/state.lua`, `client/particles.lua` |
| S12 | MAJOR | **The UI loads fonts from Google's CDN** (`fonts.googleapis.com`). It breaks offline or on firewalled servers, and leaks player IPs to Google. | `ui/index.html` |
| S13 | MINOR | `RegisterNetEvent('x', true)` passes `true` as a handler. The runtime skips non-functions (`scheduler.lua` checks `type(handlerFn) == 'function'`), so it is harmless but wrong: it adds a dead handler entry per event. | all `RegisterNetEvent(..., true)` calls |
| S14 | MINOR | Courage and Rötschreck checks only toast text, and Willpower loss is a toast. These are pure tabletop artifacts with no gameplay. | `client/main.lua`, `server/powers/shadow_twin.lua` |
| S15 | MINOR | `Config.UI.sounds` holds sound-set names in the sound-name slot and is never read. No power plays any sound. | `config.lua` |
| S16 | MINOR | The background canvas (`#bg-canvas`, 28 animated smoke wisps) and the film grain render **all the time**, even with the menu closed. That costs a CEF repaint every frame during gameplay. | `ui/js/effects.js`, `ui/css/style.css` |
| S17 | MINOR | The menu reads `Bridge.GetBloodPoints()` and similar on the **client**, where the stub returns constants. Real framework adapters would need server data, but no sync exists. | `client/main.lua` `OpenMenu` |
| S18 | MINOR | `/obt_test` monkey-patches global `Bridge.*` and `State.*` functions. If a handler errors or yields, the bypass leaks to other players' activations. | `server/main.lua` |
| S19 | MINOR | Every dev command needs ACE permissions, and `Config.Debug` gates nothing useful. Testing one power with no framework takes server-console commands with player IDs. | `server/main.lua`, `README.md` |

---

## 2. Per-power findings: why each one "does nothing"

### 1. Shadow Play (•)
* **Wrong:** It spawns 3 particles at fixed coords (S6) from a non-existent asset (S5), so nothing is visible.
* **No real effect:** The "+1 Stealth / +1 difficulty" bonuses are numbers that nothing consumes, and the Courage checks only toast (S14).
* **Toggle:** The off path works, but cleanup throws (S4).

### 2. Shroud of Night (••)
* **BLOCKER (S1):** Without `args.x/y/z` the cloud spawns **on the caster**.
* Dice can fail it (S3).
* **Wrong:** It is broadcast to `-1`, but cleanup reaches the caster only (S9), so other clients leak 5 particle handles each.
* **No real effect:** There is no darkness, no vision penalty, no movement and no drawn sphere. Particles are invalid (S5).

### 3. Arms of the Abyss (•••)
* Particles sit at fixed points with an invalid asset (S5, S6). There are no tentacle visuals, no targeting, no grab and no damage.
* `obtenebration:armUpgrade` has no UI trigger.
* **Wrong:** Broadcast to `-1`, it adds the tray icon to every player's HUD (S9).

### 4. Black Metamorphosis (••••)
* **MAJOR:** `StopVFX` calls `SetPedComponentVariation(ped, 0, 0, 0, 2)`, which **resets the caster's head/face component to default** and overwrites their character's look.
* There are no buffs, and the "tentacles" are 4 fixed-coord particles.
* The botch path calls the no-op damage (S2).
* The alpha fade runs in a thread with no cancellation, so a toggle during the fade leaves alpha at 180.

### 5. Tenebrous Form (•••••)
* **BLOCKER:** `SetEntityCollision(ped, false, false)` on a free (not frozen) ped **drops the player through the map**.
* No invincibility, proofs, speed change or weapon lock, so this is not a "shadow form".
* Broadcast to `-1` (S9). The alpha-fade thread is not cancelled on toggle.

### 6. The Darkness Within (••••• •)
* **BLOCKER (S1):** `args.target` is nil, so the result is always `invalid_target`.
* With a target given via `/obt_activate DarknessWithin target=3`:
  * It works **only on players**, not NPCs.
  * The drain loop calls `Bridge.SpendBloodPoints(target)`, which is a stub.
  * A Stamina resist roll **every second** almost always ends it within 1–3 s.
  * There is no visual link and no damage or heal.

### 7. Shadow Perspective (••••• •)
* **BLOCKER (S1):** `tx/ty/tz` default to `0,0,0`, so the distance is always above 50 m and the result is always `out_of_range`.
* With coords given:
  * The camera has no rotation or mouse look.
  * There is no `SetFocusPosAndVel`, so the world does not stream.
  * There is **no exit key**, so the player stays locked in the cam until `/obt_client_deactivate`.

### 8. Shadow Steed (••••• •) – removed in the rebuild (not in V20 or Lore of the Clans; see section 5)
* **BLOCKER:** The model `a_c_horse_rangerbrown` is a Red Dead Redemption 2 model and is not in GTA V's `PedList`, so it falls back to `a_c_boar`.
* `CreatePed(28, …)` spawns a boar the player cannot ride.
* `SetPedComponentVariation` on an animal does nothing useful.
* No warp-in, colour, speed or despawn timer.

### 9. Shadowstep (••••• •)
* **BLOCKER (S1):** With no coords, the destination is the caster's own position, so it teleports in place.
* **MAJOR:** It teleports **twice**: the server sends an `obtenebration:effect` and returns `result.dest`, and both the result handler and the effect handler call `SetEntityCoords`.
* No ground snap. `ShadowstepPull` (pull variant) needs a typed target ID and has no menu entry.

### 10. Shadow Lair (••••• ••)
* **BLOCKER:** It sets alpha to 0 but **nothing in the UI fires the exit event** (`obtenebration:shadowLairExit`). The player stays invisible until the 3,600 s expiry, which (S10) never reaches the client. The only way out is a dev command.
* There is no invulnerability while "in the lair": the invisible player can still be shot.

### 11. Shadow Twin (••••• ••)
* `CreatePed` with the player model, then `SetPedComponentVariation(ci, 0, 0, 2)` for 0–11. That resets every clothing slot to default instead of painting it black.
* The twin has **no tasks**: it stands still forever.
* `obtenebration:shadowTwinKilled` is never fired by any client.
* It is networked and only deleted by the caster's cleanup, so it is orphaned if the caster leaves (S11).
* Dice can fail it (Willpower roll, difficulty 8 → frequent failure).

### 12. Oubliette (••••• •••)
* **BLOCKER (S1):** `args.target` is nil, so the result is always `invalid_target`.
* With a target: it is players only, it is contested by two dice rolls, and the freeze is never released if the caster disconnects (S11).
* No damage (the suffocation timer is stored but unused). Particles are invalid.

### 13. Shadow Watchtower (••••• •••)
* A fixed overview cam, but the body stays unfrozen and controllable.
* No invulnerability, movement, scouting or detection.
* `obtenebration:watchtowerShift` has no trigger, and the camera cannot move.

### 14. Ahriman's Demesne (••••• ••••)
* **BLOCKER:** The client defines `RegisterNUICallback('ahrimansChannel')`, but nothing in the NUI ever calls it. The wedge fires `activate` directly, with no channel, no warning and no build-up.
* Damage goes to `Bridge.ApplyDamage` (no-op, S2). It affects players only, not NPCs or vehicles.
* VFX: 5 invalid particles (S5).

---

## 3. Other latent bugs found while grepping

* `client/main.lua` `obt_activate` parses `key=value` but types like `target=3` are server IDs, which a player rarely knows.
* `server/main.lua` `exports('GetObtenebrRating')` depends on `Bridge`, which the requested rebuild removes. The export is dropped and replaced with `IsPowerActive` and `GetActivePowers`.
* `client/particles.lua` keeps one global handle list with eviction of the "oldest" handle. Eviction can stop a different power's particle, and that power's own handle list still holds the stale ID.
* `client/powers/shadow_watchtower.lua` handles `active == 'shift'`, but `TriggerClientEvent(..., 'shift', ...)` is only sent to the caster while start/stop went to `-1`, so remote clients see a different state.
* `server/powers/darkness_within.lua` reads `d.extra.siphoned` after `State.ClearActivePower` may already have removed `d`. This is guarded by `if not d then break`, but the resist branch notifies through the broken `Bridge.Notify` (S8).
* `ui/js/app.js` `tray_update` only adds items and never removes them.
* `ui/js/radial.js` uses emoji glyphs as icons. Rendering depends on the client's system fonts.

---

## 4. Decisions taken for the rebuild

1. The bridge and dice systems are removed entirely. Every activation succeeds unless it is on cooldown, the player lacks blood (only when `Config.UseBlood`), or there is no valid target.
2. Powers gather their own targets client-side: a crosshair raycast, a ped cone search, or an aim point with E to confirm.
3. Damage is applied on the machine that owns the ped. That is the caster for locally owned NPCs, and the victim's own client (relayed by the server) for players and remotely owned NPCs.
4. There is one sync model:
   * **State bags** carry persistent per-entity looks (alpha, scorched shader, aura).
   * **Targeted relay events** go to players within `Config.Sync.radius` (never `-1`) for transient visuals.
   * The server tracks who received each relay so it can send stops to exactly those players.
5. Particle effects use verified asset/effect pairs in **candidate chains**: newer-DLC dark effects first, base-game effects as fallback, and drawn wisps of smoke last. `/obt_fx` tests any pair in-game.

---

## 5. Lore check against the source books (added after the first pass)

The owner supplied *Vampire: The Masquerade 20th Anniversary Edition* (V20) and *Lore of the Clans* (LotC) and asked that anything not in these books be removed. Every power was checked against the books' text:

| Power | Source | Outcome |
|---|---|---|
| Shadow Play, Shroud of Night, Arms of the Abyss, Black Metamorphosis, Tenebrous Form | V20 p.188-190 | Kept. Shroud of Night and Black Metamorphosis now also make mortals flee (both books say so). |
| The Darkness Within, Shadowstep, Shadow Twin | V20 p.191 | Kept. The Darkness Within now pours from the caster's mouth and heals half of what it drains (V20: "one-half"). |
| Oubliette, Ahriman's Demesne | V20 p.192 | Kept. |
| Shadow Perspective | LotC p.124 | Kept and reworked: the book says the caster does not feel attacks on her body, so the original's damage snap-back is now off by default (`returnOnDamage`). |
| Shadow Lair | LotC p.124 | Kept and reworked: the book's lair is a void outside existence where the caster "can't see anything outside the void", entered mid-Shadowstep. The original's floor-level camera that watched the world was replaced with a black void. You emerge at the marked shadow (E) or where you entered (Backspace). |
| Shadow Watchtower | LotC p.124 | Kept and reworked: the book describes merging with a shadow (almost indestructible, seen only as an indistinct shadow), with shifts between shadowed areas. The fly-cam and see-through-walls outlines are gone because the book doesn't describe them. |
| **Shadow Steed** | **Not in either book** | **Removed entirely** (file, config block, icon, menu entry). It was also the power that used the RDR2 horse model. |

Combination Disciplines with Obtenebration in LotC (p.124-125, p.270):

| Combination | Outcome |
|---|---|
| Armor of the Abyss (Obtenebration 3, Fortitude 3) | Added. |
| Fear of the Dark (Presence 2, Obtenebration 2) | Added. |
| Shroud of Absence (Obfuscate 3, Obtenebration 3) | Added. |
| Shadow Mark (Dominate 3, Obtenebration 6) | Added. The book marks Dominated minions. This resource has no Dominate, so any targeted person can be marked. |
| Bagman's Shelter (Obtenebration 2, Fortitude 3, Caitiff appendix) | **Not added**: it only works while the vampire sleeps through the day and protects against sunlight, and GTA has neither, so it would have no visible effect. |

The Abyss Mysticism rituals (LotC p.125-126) are rituals, not Obtenebration powers or combinations, and were left out.

---

## 6. Changes in 2.1.0 (owner's requests after the first release)

This audit describes the original resource and the first rebuild. Sections 2 and 5 still list all fourteen original powers because that is what was audited. The current resource differs as follows:

| Request | What changed |
|---|---|
| "Do not use set entity draw outline" on peds and players | The target highlight is markers and a crosshair state only. No entity-outline native is called anywhere. |
| Remove all elder powers except Shadowstep | The Darkness Within, Shadow Perspective, Shadow Lair, Shadow Twin, Oubliette, Shadow Watchtower and Ahriman's Demesne are gone: files, config blocks, icons, NUI layers, server action handlers and the helpers only they used (scripted-camera helpers, the "void" and channel-bar UI, freeze holds, vehicle blast). Shadow Mark stays because it only needs Shadowstep. |
| Tentacles as one piece of smoke; no balls; longer wisps | The sphere-marker chains are replaced by a ribbon renderer (`client/core/draw.lua`): one camera-facing textured strip per tentacle along the same animated curve, and long rising wisps for loose smoke. `Draw.Sphere` and `Draw.Beam` no longer exist. |
| Look uniform with the werewolf spellcasting, without the runes | Same technique (soft textured strips), same violets, pools of pitch, and that resource's arcane particles as first candidates when it is running. Its runes, circles and glyphs were left out. |
| Shroud of Night stationary, transparent to the user, complete darkness for anyone inside | It no longer moves. The caster sees an outline only and is never blinded. Everyone else inside gets a fully black screen; outsiders see a mound of smoke. (Changed again in 2.2.0.) |
| Armor of the Abyss: 35 % less damage, fill armour on cast | `damageTaken = 0.65`, `armorFill = 1.0`. (Changed again in 2.2.0.) |

## 7. Changes in 2.2.0

### Requests

| Request | What changed |
|---|---|
| Tentacles "a little more plenty and then longer and thicker" | Arms of the Abyss: 4 → 6 arms, 3.2 → 4.6 m, 40 % thicker, wider ring, reach 9 → 10 m. Black Metamorphosis: 4 → 6 arms, about 1.1 → 1.7 m, 40 % thicker. All in `config.lua`. |
| "Make the tentacles cover more of the ped in some cases" | A grabbing arm now continues round its victim as the same strand: round the torso (45 % of grabs) or from knees to neck (35 %). The rest hold at the chest as before. |
| Shroud of Night: completely dark for whoever is inside, the effect completely dark for everyone, very transparent for the caster | Inside: black screen (unchanged) plus a prompt bar. Outside: the cloud is now solid, so nobody sees in. Caster: the same cloud at 14 % instead of only an outline. |
| Armor of the Abyss: 3 % less damage per dot of Obtenebration and Fortitude, fill the armour bar | `reductionPerDot = 0.03` x (Obtenebration + Fortitude dots), capped at 75 %. Dots default to 5 + 5 and can be set per player by the server. The armour fill is unchanged. |
| "Some crashes that are pretty difficult to deal with", "some ped issues" | See below. |

### Crash and ped review

No crash could be reproduced outside the game, and the report did not say which power or situation crashed, so no single cause is proven. Reading every place where the resource touches a ped, the network or the renderer turned up the following, all fixed:

| Finding | Why it matters | Fix |
|---|---|---|
| A grabbed NPC had `SetBlockingOfNonTemporaryEvents(ped, true)` set and never cleared | After release the NPC ignored the world for good: it stood there, didn't flee, didn't react. This matches "ped issues". | Cleared whenever a hold ends, by whichever client ends it. |
| Grabs were applied to animals | Animals have no human skeleton for the writhing animation, and a frozen animal with human tasks misbehaves. | `Config.Peds.animals = false`: animals are never targeted, and a grab message for one is ignored. |
| Grabs were applied to peds in vehicles (`TaskLeaveVehicle`, then an immediate freeze) | The ped was frozen halfway out of the door, attached to the car. | `Config.Peds.inVehicles = false`. If enabled, the ped is taken out of the seat cleanly before it is pinned. |
| A lash or blast could ragdoll and push a ped that was frozen by a hold | A frozen ragdoll with a force applied is a broken physics state. | The blow releases the ped first. Force and ragdoll only on peds that are on foot, alive, loose and have physics. |
| An NPC that changed network owner while pinned stayed frozen | The new owner had no record of the hold. | The old owner asks the server to pass the release on; a release with no record still unfreezes; every client sweeps for leftovers every 4 s. |
| Numbers from the network were used as they came (`n`, radius, length, lifetime, lists) | A bad or hostile value could ask for millions of strips or a NaN position. | Every remote handler clamps what it receives; relay payloads over 2 kB are dropped by the server. |
| Positions were passed to natives unchecked | A bone read from a ped that has just been deleted, or a NaN, would go into draw, particle, force and teleport natives. | `Obt.SaneV3` / `Obt.Num` guard the renderer, particles, forces and teleports. A "limb" longer than 80 m is not drawn. |
| `RemoveNamedPtfxAsset` on resource stop, for every asset used | The assets include the game's `core` and the arcane assets another resource may be playing. | No longer removed by hand; FiveM releases them. Looped effects are checked with `DoesParticleFxLoopedExist` before being stopped. |
| Tenebrous Form scanned every ped and vehicle in the game every frame | Thousands of native calls per frame; not a crash by itself but a stall risk on busy servers. | The scan runs four times a second; only nearby entities are refreshed each frame. |
| Shadowstep moved a passenger's ped while it sat in a seat | Teleporting a seated ped desyncs it from the vehicle. | A passenger leaves the seat first. A ped that can't be taken (in a vehicle, an animal) is not dragged. |
| Modifier values were passed to the game unclamped | A config typo could feed an out-of-range multiplier to the player natives. | `Mods.Push` clamps every number to the range the game accepts. |

Added for whatever is left: `/obt_trace` (client step log) and `obt_drops.log` (server: drop reason, active powers and recent requests for any player who drops during or just after a power). README, *If the game crashes*, says how to use them.

## 8. Changes in 2.2.1: the crash dump of 24 December

The owner sent a FiveM crash dump (`CfxCrashDump_2026_12_24_04_47_46.zip`). What was read from it, and how:

| Source | Finding |
|---|---|
| `crashometry.json` | Crash signature `GTA5_b3889.exe+4E44F4`; OneSync on. |
| `CitizenFX_log` | This resource resolved the particle slots `appear`, `mist` and `hit` for the first time in the session in one tick (an Arms of the Abyss cast with an immediate grab, as caster or as a nearby viewer). The crash was captured 516 ms later. No script error from this resource. Tracing was off, so nothing more was logged; the version is not in the log (2.2.0 had been merged a few hours earlier, so most likely 2.2.0). |
| Minidump, exception record | Access violation (read of address `0xFFFFFFFFFFFFFFFF`) on the game's main thread. |
| Minidump, code at the crash address | `mov rcx,[global]; mov rax,[rcx]; call [rax+0x1A8]`: a call through the function table of a long-lived game object. The table pointer held `0xC4AE9C33413EFA0F`, which is no address; read as two 32-bit floats it is (11.94, -1396.88), the size of map coordinates. |
| Minidump, call stack | Only game code and FiveM's main-loop hook. No scripting runtime on the stack: the crash was not inside a native called from Lua. |
| Minidump, memory | The object, its neighbours and the game's data segment are not in the dump. A search of the captured memory found the value nowhere else. |
| Public reports | None for this address or its legacy hash. |

Conclusion: memory that belonged to a game object was overwritten with what look like positions, some time before the main loop next used the object. The dump does not show who wrote there. Suspects, most likely first:

1. **The volume of smoke triangles.** `DrawTexturedPoly` requests are kept by the game in space of fixed size shared by all resources. 2.2.0 asked for up to 2,740 a frame for one cast (cap 4,000); each carries three positions. This is the only thing in the resource that sends thousands of coordinates a frame to the game, and it begins at the cast. Not proven.
2. **Textures made at the moment of first use.** `CreateRuntimeTxd` and three `CreateRuntimeTextureFromImage` calls ran in the frame of the first draw, i.e. in the same half second.
3. The grab (task clear, freeze, animation on a ped) or the streamed arcane particles. Neither fits the crash site well: both would be expected to fail inside their own subsystems.
4. Another resource, by coincidence.

| Change | Reason |
|---|---|
| `Config.Draw.maxTriangles` 4,000 → 900, with four detail levels chosen per frame from the previous frame's demand (`client/core/draw.lua`) | Suspect 1. Stays below the only published figure for this engine family (1,024 script draw requests a frame in FiveM's Red Dead Redemption 2 code). Detail degrades evenly instead of cutting off the arms drawn last. |
| Ribbons can skip every second point (`stride`) | The lowest detail level: half the triangles, still one unbroken strip. |
| Textures are made by `Draw.Prepare()` from a start-up thread (`textureDelay`, 2 s), used from 500 ms later, and only if all three loaded | Suspect 2. Also removes a hitch from the first cast. |
| `Config.Draw.ribbons`, `textured`, `detail`; `/obt_smoke` for everyone | A ten-second test that separates suspect 1 and 2 from the rest, and a way for a single player to protect themselves. |
| `Obt.Crumb`: power start, stop and remote start are logged in DevMode without `/obt_trace` | The dump's log could not say which power ran or on whose client; the next one will. |
| `/obt_debug` shows peak triangles and the detail level | To see how close a scene comes to the budget. |

Not changed: the grab sequence and the particles. They were hardened in 2.2.0 and nothing in the dump points at them; README, *If the game crashes*, gives the steps to test them if the crash survives `/obt_smoke off`.

Checks after the change: 139 client checks and 25 server checks against stand-in natives pass, among them: no texture is ever created by a draw call; six cocooning arms stay within 900 triangles in every frame with all six arms and the cocoon still drawn; the coarse strip has no gaps; `ribbons = false` draws nothing. As before, none of this was run in GTA V.

## 9. Changes in 2.3.0: smoke that asks nothing unusual of the game

Request: "Just craft an obten in which the smoke will not crash anyone."

Section 8 could not prove which of several things crashed the client. Instead of narrowing it down by experiment on a live server, 2.3.0 removes every candidate from the default configuration.

| Was (2.2.1) | Is (2.3.0, default) |
|---|---|
| Tentacles, wisps and the Shroud drawn by script: up to 900 `DrawTexturedPoly` requests per frame (2,740 in 2.2.0) | **No polygon is drawn by this script.** `Draw.Tentacle` / `Draw.Wisp` place looped base-game smoke emitters along the same curves (`Config.FX.slots.limb`, first choice `scr_recartheft` / `scr_wheel_burnout`, tinted). |
| Three textures created at run time | **None created.** `Draw.Prepare` runs only if ribbon mode is chosen. |
| Third-party streamed particle files (`rnt_mg_arcane`, `rnt_aw_arcane`) played when another resource streams them | **Not played**: `Config.FX.streamed = false`. |
| The Shroud's solid cloud: three large textured discs plus 18 drawn columns | One sphere marker (`DrawMarker` type 28) the size of the blind zone: opaque for others, 14 % for the caster. Six smoke emitters round its foot for those who are not the caster. |

How the particle smoke keeps its load small and bounded (`client/core/draw.lua`):

* The k-th tentacle drawn in a frame owns the k-th group of emitters. An emitter is started once and left alone; it is re-made only when its place has moved `respawn` (0.5 m) or its size changed by 40 %. A still scene makes no particle call at all (checked in the harness).
* At most `emittersPerFrame` (3) emitters are started in a frame and `maxEmitters` (32) exist at once; when more are asked for, every tentacle is thinned alike. They also count against `Config.FX.maxLooped` (64).
* Smoke on someone who moves is attached to that ped (`StartParticleFxLoopedOnEntity`), like the resource's other looped effects, so running does not re-make it.
* A group not asked for in a frame is stopped the next frame; everything is stopped when nothing has been asked for in 250 ms, when the cap is lowered below what exists, and on resource stop. Once a second, emitters the game dropped by itself are noticed and made again.
* `Fx.Quick` never waits: the working candidate of the `limb` slot is found once, in a thread of its own.

Kept as options, off by default: `Config.Draw.mode = 'ribbons'` (the 2.2.1 renderer, unchanged, with its 900-triangle budget) and `Config.FX.streamed = true`. `/obt_smoke particles | ribbons | off | emitters <n>` switches for one player.

What this cannot promise: it was not run in GTA V, so the look of the particle smoke is unseen, and a crash caused by something else (another resource, the game, the grab) would not be touched by it. Every native now used by default for visuals is an everyday one: looped and one-shot particle effects from Rockstar's own assets, markers, decals, timecycles, post-fx, NUI.

Checks: 45 client checks of the particle smoke, 139 of the rest (ribbon mode included), 25 server checks; Lua syntax, native names and argument counts, and all asset names verified as before.

## 10. Changes in 2.4.0: the tentacles back, the fix built in, the loops put to sleep

Requests, in order: "This totally took away all of the tentacles? Give me the tentacles back." · "Let's take a few steps back and go back to the way they were when they were causing crashes." · "Let's go ahead and input the fix for the crash without having to do all of the ribbons thing." · "Our loops are not optimized at all." · "We are chugging... be careful with our calls." · "Make sure that the cool sigils and lights aren't sacrificed too."

### Smoke

| Was (2.3.0) | Is (2.4.0) |
|---|---|
| Two renderers behind `Config.Draw.mode`; particle emitters by default | **One renderer: the drawn smoke of 2.2.** The particle mode, its emitter pool, `Fx.Quick`, the `limb` slot and the `ent` option are removed. Nothing to switch on. |
| Ribbon mode: three strips per tentacle (edge, body, spine) plus two strands, every point of the curve in each | Edge and strands use every second point; the spine is baked into the body's texture (`textures/limb.png`, made by `tools/make_textures.py`). Same picture in a software render (mean difference 0.24 of 255 by day, 0.13 by night), **a third to a half fewer triangles** (table in `README.md`, *Performance*). |
| Detail chosen from last frame's total | Detail chosen from what the last frame's smoke would cost at each of the four levels, so the level that fits is picked in one step and holds steady. |
| Everything asked for was drawn | **Off-screen smoke is not drawn** (`Config.Draw.cull`): camera position, direction and field of view once per frame; a cone wide enough for a 32:9 screen plus a margin; anything within arm's reach of the camera always counts as seen. |
| `/obt_smoke <n>` could raise the cap to 6,000 | The cap can only be lowered, or raised back to `Config.Draw.maxTriangles`. |
| Shroud of Night: a sphere marker | The drawn cloud again, with 8 segments per column instead of 12 (382 triangles from outside instead of 702); the sphere stays as `look = 'dome'`. |
| `Config.FX.streamed = false` | **`true`**: the arcane lights are back. They were one of the three crash suspects of section 8; one config line turns them off. |

One alternative was tried and dropped: flattening edge, body and spine into a single coloured strip. It cost about the same as the layering above but gave scalloped edges, because a texture stretched over a quad is not interpolated in perspective and the error is largest in the middle of a wide strip, which is where the body's edge would sit.

### Loops

Every loop in the client was read and measured with a frame-by-frame scheduler that honours `Wait(ms)` and counts native calls, in a scene of 120 peds and 60 vehicles (`README.md`, *Performance*, has the table).

| Loop | Was | Is |
|---|---|---|
| Weapon keys 1-9 (`client/main.lua`) | every frame, every player, forever: 9 calls | only for players who use powers, until 10 minutes after the last one; `'always'` and `false` are options |
| HUD state (`client/main.lua`) | built and JSON-encoded 4 times a second, forever; a second loop for "death closes the wheel" | one loop; the state is not built while nothing is active, cooling down or being aimed |
| Power tick (`client/core/runner.lua`) | every frame for every active power, with death and respawn checks each frame | checks 4 times a second; `onTick` may return the milliseconds until its next call |
| Remote visuals (`client/core/remote.lua`) | every frame while any existed, plus a 2-second loop forever | one loop only while any exist; sleeps when no visual wants the next frame; a new visual or phase starts a fresh pass at once |
| Timecycle (`client/core/screen.lua`) | every frame while a tint was on | ends when the fade has settled |
| Modifiers (`client/core/mods.lua`) | every frame while any modifier was on | every frame only for move rate, no-fire, wetness and ghosting; otherwise twice a second |
| Holds (`client/core/act.lua`) | every frame while anyone was held | every frame only for the held player themselves; NPCs 5 times a second |
| Leftover-pinned-NPC sweep (`client/core/act.lua`) | every ped, every 4 s, every client, forever | only while a power is about and for a minute after |
| Aiming (`client/core/targeting.lua`) | a raycast and a scan of every ped each frame, several calls per ped | about 16 looks a second, one call per ped before anything else |
| `Act.PedsNear` | 6 to 8 calls per ped before the distance test | distance first |
| Asset waits | polled every frame | polled every 50 ms |
| Per-frame tables | option tables, control lists and victim lists rebuilt each frame | made once, refilled |

### A bug found on the way

`Runner.Activate` cleared its busy flag with `Runner.busy = (Runner.busy == id) and nil or Runner.busy`. In Lua `a and nil or b` is always `b`, so the flag was never cleared: after one cancelled aim or one refusal by the server, every further activation answered "busy" until the resource restarted. It is now a plain `if`. A check covers it.

### Checked

141 + 88 client checks and 25 server checks against stand-in natives; Lua syntax of all 28 files; every native's name, side and argument count; every asset name (the 7 arcane effects cannot be verified against game data, as before); no entity-outline native anywhere in the source or called in any test. Not run in GTA V.

---

## 11. Changes in 2.4.1: the arms catch vehicles again

**Reported:** "We have lost the functionality of Arms of the Abyss. They are no longer grabbing onto cars."

**Cause.** Not 2.4.0: the hardening of 2.2.0 (section 7). `Config.Peds.inVehicles = false` made every seizing power skip anyone sitting in a vehicle, Arms of the Abyss included, in both places it matters: `Act.PedsNear` (the arms never chose them) and the guard in `Act.Apply` / `startHold` (a grab that arrived was refused). On a street nearly everyone within reach is in a car, so the arms stood there and took nobody.

**Why it had been switched off.** Up to 2.1.0 a grab did `TaskLeaveVehicle(ped, veh, 16)` and froze the ped in the same breath. The ped was pinned before the leave task had run: half in the car, or in the seat with its tasks blocked. That was one of the "ped issues".

**Now.**

| Step | On the machine that owns the victim (`startHold` in `client/core/act.lua`) |
|---|---|
| 1 | `catchVehicle`: the vehicle is stopped (`SetVehicleForwardSpeed 0`) if this machine moves it; the engine is cut if the victim is its driver. |
| 2 | A place to stand is found beside it: the side the victim sat on, half the model's width + 0.7 m out, on the ground. A side is rejected if the ground there is more than 2.5 m above or below the vehicle (a drop, a ledge) or if world geometry lies between the seat and the spot (one line-of-sight probe). Then the other side; then none. |
| 3 | `ClearPedTasksImmediately` takes the ped out of the seat, `SetEntityCoords` puts it on that spot (if one was found), and only then is it frozen and the writhing animation started, exactly as for someone on foot. |

* `Act.Eligible(ped, fromVehicle)` and `Act.PedsNear(..., fromVehicle)`: the grab, and only the grab, passes `fromVehicle`. Fear, the lash, Shadowstep's drag and the Shroud keep the rule of `Config.Peds.inVehicles`.
* Never reached into: boats (class 14), trains (21), and any vehicle that is off the ground (`IsEntityInAir`). A helicopter standing on the ground is fair game.
* `Config.Powers.ArmsOfAbyss.vehicles` (default `true`) is the switch; it is read on both the caster's and the victim's side.
* A held player can no longer press **F** (control 23) to start entering a vehicle while pinned.
* No new loop and no new per-frame call: the extra questions are asked only about peds already inside the arms' reach, three times a second, and the vehicle work happens once per grab.
* Nothing changed on the server: it already relays `grab` to the victim's owner and remembers the hold for cleanup.

**Checked.** 29 new checks (117 in `tests_v24.lua`): who is eligible (car, boat, train, grounded and flying helicopter, car in mid-jump), driver and passenger both seized by a cast, the car stopped and its engine cut, each set down on their own side and on the ground, still within reach so the hold lasts, released when the power ends, the switch off (also for a grab sent by another player), wall on one side, walls on both, a drop on one side, a vehicle another machine moves, a passenger (engine left running), and the player dragged out of their own car. Not run in GTA V.

See README.md for the new architecture and TESTING.md for the in-game checklist.
