# Testing checklist

I have not run any of this in GTA V. The code was checked statically (Lua 5.4 syntax, native names, sides and argument counts, every asset name against the game data) and the scripts were run against stand-in natives: 141 client checks of the powers and the smoke renderer, 117 of what 2.4 changed (Arms of the Abyss catching vehicles, nothing runs every frame while idle, loops that sleep and wake at once when needed, off-screen culling, the triangle cap and the detail levels, the textures made at start-up, `/obt_smoke`, the arcane particles in use, no entity-outline native ever called) and 25 server checks. This list is what you verify in game.

## 0. Setup (1 minute)

1. Start the server with the resource, join, and stand somewhere open, such as Legion Square.
2. Open F8 so you can watch for `[obtenebration]` errors. Every power callback is wrapped in `pcall`, so an error shows its power name in chat, F8 and a red toast.
3. Run `/obt_tp` to spawn a test dummy 5 m ahead. It stands still, has 1000 HP and shows an HP label.

## 1. The automatic pass: `/obt_all`

* **Do this:** stand still with the dummy nearby and type `/obt_all`. Don't touch the controls for about a minute.
* **Expect to see this:**
  * Each power fires in wheel order with automatic targets. Aim and ground powers pick a point 8 m ahead; ped powers pick the nearest ped, which is usually the dummy.
  * Each power stays up for 1.6 s, then is checked and stopped.
  * A panel on the left fills with PASS/FAIL per power, and chat and F8 get one line each.
* **What it checks, per power:**
  * the power started (the server approved it and `onStart` didn't error)
  * the power's own `verify` check, for example: alpha changed, invincible, dummy grabbed, moved more than 1 m, armour bar filled
  * after stopping: no particles, modifiers or spawned entities left; alpha back to 255; no script camera; not frozen, invincible or invisible; screen not faded out
* Between powers you are moved back to your start point and healed, and the dummy is re-placed and healed.
* **A FAIL line says why.** Common causes:
  * `did not start: …` — server denial or targeting
  * `verify error` — a bug in the check itself
  * `CLEANUP: …` — something wasn't restored, which is a real leak worth reporting

`/obt_all` does not press power-specific keys (G, X, H, J). Test those by hand below.

## 2. Per power, by hand (about 10 seconds each)

Open the wheel with **F6**, click the power, and confirm a target with **E** where asked.

| Power | Do this | Expect to see this |
|---|---|---|
| **Shadow Play** | Click it near some NPCs (not the dummy). | Darkness curling in both hands, smoke wisps at both feet and your head. A faint violet ring around you. Within 1-2 s nearby NPCs run away. Shooting near them, they miss. Click again: it fades and the deactivate sound plays. |
| **Shroud of Night** (as caster) | Aim at the ground under the dummy, press E. Walk in and out. | A burst where it lands, then a faint grey ghost of a cloud about 14 m across with a violet ring on the ground. You can still see the dummy inside it. Walking in changes nothing on your screen: no black screen, no prompt. The cloud stays where it was cast. NPCs inside run. |
| **Shroud of Night** (second player) | Have a friend cast it on the dummy; look at it from outside, walk round it, then walk in. | From outside: a solid black mass with a ragged violet edge, taller in the middle. **You cannot see the dummy or anyone else inside it from any side.** One step inside: the whole screen fades to black within half a second, a low drone plays, and a bar at the top reads "Shroud of Night – You stand in absolute darkness…". The hotbar stays. One step out: sight returns and the bar goes. |
| **Arms of the Abyss** | Face the dummy from about 6 m and click. Cast it a few times. | A burst 3.5 m ahead, a wide black pool on the ground, and **six** arms of smoke about 4.5 m tall rise and sway, each one unbroken from root to tip, with thin wisps round their feet. Within 0.5 s one reaches to the dummy: it is pinned in a writhing pose and its HP drops each second. Over several casts you see all three grips: the arm ends at the chest; it winds two or three times round the torso; it winds from the knees to the neck so little of the dummy shows. Press **X**: it is released and stands normally. |
| **Arms of the Abyss** (vehicles) | Stand at the side of a road with traffic and cast it so the arms rise near the lane. Then sit in a car yourself and have a friend cast it beside you. | A car that comes within 10 m stops dead with a burst of darkness; its driver (and any passenger, one arm each) is pulled out, stands beside the car on the side they sat on, writhes and takes damage like anyone on foot. The engine of a car whose driver was taken is off. As the victim: you are out of your car and pinned beside it, **Space** frees you, and **F** does nothing until you are free. Boats, trains and aircraft in the air are left alone. `Config.Powers.ArmsOfAbyss.vehicles = false`: traffic is ignored again. |
| **Arms of the Abyss** (ped rules) | Cast it next to a dog or a deer. Use Black Metamorphosis' lash (**H**) on a parked car with a driver. | The animal is left alone, and the lash does not throw the driver out of the car. NPCs on foot nearby are taken. (Change this in `Config.Peds`.) |
| **Black Metamorphosis** | Click, then face the dummy within 6 m and press **H**. | A beast-transition flash; your body goes charred and dark with an aura, and six arms of smoke fan out behind and above your shoulders, reaching well past your head. H plays a slap animation, the arms whip forward and the dummy is thrown. Get shot by NPCs: you take much less damage. |
| **Tenebrous Form** | Click and run around. Let an NPC shoot you, walk into traffic, stand in fire. | Your body almost vanishes inside a black smoke cloud, the screen darkens and a heartbeat plays. You run faster and can't draw weapons. Bullets, cars and fire do nothing, and you pass through nearby people and cars. |
| **Shadowstep** | Aim at a point up to 30 m away, press E. Then aim at the dummy and press E. | First: the dark closes where you stood, a fast fade, and you appear at the point; a black pool is left at both ends for about 25 s. Second: the dummy vanishes and appears in front of you. |
| **Fear of the Dark** | Click near NPCs and the dummy. | Writhing shapes of smoke rise around up to 5 nearby people, and NPCs run in terror. (The dummy stands still on purpose.) On a second player: their screen darkens and sways, a heartbeat plays and shapes surround them. |
| **Armor of the Abyss** | Lose your armour first (or start with none). Click, then get shot. | **Your armour bar fills at once.** Strands of smoke rise from the ground and wrap you for about 1 s, then dark smoking plates cover your torso, arms, legs and head. The hint reads "30% less damage" and "Obtenebration 5 + Fortitude 5, 3% each". Bullets take the armour first and hurt about a third less than normal. Then `/obt_dots 2 1` and cast again: the hint reads "9% less damage". `/obt_dots 5 5` puts it back. |
| **Shroud of Absence** | Aim at the ground under the dummy, press E. Step back, then walk in. | You see a faint ring. The dummy's body **disappears** while you stand outside the ring (its debug HP label, which is drawn text, stays) and **reappears** when you step inside. NPCs ignore you while you're inside. Hold **G** to walk the area slowly. |
| **Shadow Mark** | Look at the dummy, press E. Walk 50 m away (or drive off). Press **J**. | A violet ring and arrow mark the dummy. Pressing J: a quick fade, and you step out of the shadow right beside the dummy. Click the power again to remove the mark. |

**With `werewolf-spellcraft` running** (the default, `Config.FX.streamed = true`): the hand glow, aura, ground mist, the Shadowstep closing and opening, hit puffs and the Shroud's opening burst use that resource's violet arcane particles. `/obt_debug` lists them under *Resolved* as `rnt_mg_arcane/...` or `rnt_aw_arcane/...`. Without that resource the same slots resolve to the game's own effects and nothing else changes.

## 3. Safety and cleanup checks (5 minutes)

* **Death:** activate Tenebrous Form, Black Metamorphosis and Shadow Play, then die with `/kill` or a fall. Everything stops; after respawning you are normal alpha, not invincible, with no smoke.
* **Blinded, then the power ends:** stand in a friend's Shroud of Night until it runs out (45 s) or they turn it off. Your sight returns at that moment. `/obt_stop` also clears the darkness.
* **Resource restart:** with several powers active (Arms holding the dummy, a Shroud up, Armor on), run `restart obtenebration` in the server console. No leftover smoke, pools, frozen dummy or darkened screen.
* **Second player** (if available):
  * They see your hand glow, aura, arms of smoke, the Shroud's smoke and the Shadowstep bursts and pools.
  * They see your body dark or translucent through the state bag.
  * They stop seeing everything when you end the power or disconnect.
* **Disconnect while holding:** grab a second player with Arms, then quit. They are released. The server console and `obt_drops.log` get one line naming your active powers.
* **Lash a held ped:** hold the dummy with Arms, turn on Black Metamorphosis and press **H** at it. It is let go and thrown; it must not stay frozen in mid-air or lie stuck.
* **NPCs after a grab:** let Arms hold a street NPC until the power ends. The NPC walks or runs off and reacts to gunfire again.
* **Tracing:** `/obt_trace`, cast Arms next to the dummy, press F8. You see `TRACE power start ArmsOfAbyss`, `TRACE act grab on ped …`, `TRACE hold start …` and, on release, `TRACE hold end`.
* **`/obt_fx`:** every slot should show at least one OK. If a whole slot fails, that effect is drawn as wisps of smoke instead (still visible). Report which slot failed.
* **`/obt_debug`:** with no powers active, everything should read 0 or none, `Cam -1`, `TC idx -1`, `alpha 255`, `frozen false`, `invincible false`. With Arms of the Abyss up and in view, the *Smoke* line should read about `520 / 900 triangles`, `detail 3`, `textured`. Turn your back on the arms: the count falls to 0 and `off screen` rises. With three or more victims wrapped the count comes close to 900 and the detail may drop to 2, 1 or 0; it must never read more than 900.
* **`/obt_smoke`:** with Arms up, `/obt_smoke off` makes the arms vanish while the dummy stays held; `/obt_smoke on` brings them back. `/obt_smoke 300` thins every arm alike (fewer strands, then coarser) without removing any; `/obt_smoke 900` restores them; `/obt_smoke 5000` still says 900. `/obt_smoke detail 1` removes the winding strands; `/obt_smoke plain` draws hard-edged strips. None of this affects other players.
* **Nothing runs while idle:** join, do not touch any power, and look at `resmon`: the resource should sit at or next to 0.00 ms. Cast and end one power: it reads about 0.01 ms for the next ten minutes (the weapon-key block for keys 1-9), then 0.00 again.
* **Keys 1-9:** with a pistol in hand, press **1** (Shadow Play). The power starts; note whether the weapon changes on this first press. Press **1** again and other number keys: the weapon must not change now.
* **Breadcrumbs:** with `Config.DevMode = true` and tracing off, cast any power and press F8: `TRACE power start …` and `TRACE power stop …` are there.

## 4. Tuning hints

* Arms too thin or too faint → `Config.Draw.thickness` (all smoke), `thickness` under the power, or a higher alpha (4th number) in `Config.Draw.smoke`. The violet edge is `Config.Draw.halo`.
* More, fewer, longer or thicker arms → `Config.Powers.ArmsOfAbyss` (`tentacles`, `length`, `thickness`, `spread`) and `Config.Powers.BlackMetamorphosis` (`tentacles`, `tentacleLength`, `tentacleThickness`).
* Victims covered more often or more fully → `cocoonChance`, `wrapChance`, `cocoonTurns`, `coilTurns` in `Config.Powers.ArmsOfAbyss`.
* The caster's view of the Shroud too faint or too heavy → `Config.Powers.ShroudOfNight.casterOpacity`.
* Frame rate dips with many casters → `Config.Draw.detail = 2` (or 1, or 0), then a lower `maxTriangles` (600), then `strands = 0`, then `Config.Powers.ShroudOfNight.look = 'dome'`. Try each with `/obt_smoke` first.
* Smoke vanishes at the edge of the screen → `Config.Draw.cull = false`, and tell me your screen's shape.
* The Shroud should let outsiders see in a little → lower `Config.Powers.ShroudOfNight.outsideOpacity` from 1.0.
* Armor of the Abyss too strong or too weak → `Config.Dots` (the default dots) and `reductionPerDot`.
* No violet lights or sigils → they need the `werewolf-spellcraft` resource running; `/obt_fx` shows whether its particles load.
* Keys 1-9 still switch weapons on the first press → `Config.Hotbar.blockWeaponKeys = 'always'`.
* Too much screen shake or darkness → `Config.UI.reducedEffects = true`.
* Powers too strong or weak → `Config.Powers.<Id>`. Every number is there.
