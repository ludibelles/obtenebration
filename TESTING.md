# Testing checklist

I have not run any of this in GTA V. The code was checked statically (Lua 5.4 syntax, native names, sides and argument counts, every asset name against the game data) and the scripts were run against stand-in natives: 45 client checks of the particle smoke (no polygon and no texture is ever made by default, the emitter cap, the per-frame limit, clean-up when a power ends and when the resource stops, the Shroud's ball), 139 client checks of everything else including the optional ribbon smoke, and 25 server checks. **How the particle smoke looks could not be checked at all**, so that is the first thing to look at. Keep `Config.DevMode = true` while testing: no costs, no cooldowns, all dev commands available.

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
| **Shroud of Night** (as caster) | Aim at the ground under the dummy, press E. Walk in and out. | A burst where it lands, then a faint dark ball about 14 m across with a violet ring on the ground. You can still see the dummy inside it. Walking in changes nothing on your screen: no black screen, no prompt. The ball stays where it was cast. NPCs inside run. |
| **Shroud of Night** (second player) | Have a friend cast it on the dummy; look at it from outside, walk round it, then walk in. | From outside: a solid black ball with dark smoke round its foot. **You cannot see the dummy or anyone else inside it from any side.** One step inside: the whole screen fades to black within half a second, a low drone plays, and a bar at the top reads "Shroud of Night – You stand in absolute darkness…". The hotbar stays. One step out: sight returns and the bar goes. |
| **Arms of the Abyss** | Face the dummy from about 6 m and click. Cast it a few times. | A burst 3.5 m ahead, a wide black pool on the ground, and over about a quarter of a second **six** arms of dark smoke about 4.5 m tall build up and stand, with smoke round their feet. Within 0.5 s one reaches to the dummy: smoke runs from the pool to it, it is pinned in a writhing pose and its HP drops each second. Over several casts you see all three grips: the smoke ends at the chest; it stands on the torso; it stands on the body from the knees to the neck. Press **X**: it is released and stands normally. **Look at the smoke itself:** do the arms read as separate strands? If they merge into one cloud, see *Tuning hints*. |
| **Arms of the Abyss** (ped rules) | Cast it next to a dog or a deer, and next to a parked car with a driver. | The animal and the driver are left alone. NPCs on foot nearby are taken. (Change this in `Config.Peds`.) |
| **Black Metamorphosis** | Click, then face the dummy within 6 m and press **H**. | A beast-transition flash; your body goes charred and dark with an aura, and six arms of smoke fan out behind and above your shoulders, reaching well past your head. H plays a slap animation, the arms whip forward and the dummy is thrown. Get shot by NPCs: you take much less damage. |
| **Tenebrous Form** | Click and run around. Let an NPC shoot you, walk into traffic, stand in fire. | Your body almost vanishes inside a black smoke cloud, the screen darkens and a heartbeat plays. You run faster and can't draw weapons. Bullets, cars and fire do nothing, and you pass through nearby people and cars. |
| **Shadowstep** | Aim at a point up to 30 m away, press E. Then aim at the dummy and press E. | First: the dark closes where you stood, a fast fade, and you appear at the point; a black pool is left at both ends for about 25 s. Second: the dummy vanishes and appears in front of you. |
| **Fear of the Dark** | Click near NPCs and the dummy. | Writhing shapes of smoke rise around up to 5 nearby people, and NPCs run in terror. (The dummy stands still on purpose.) On a second player: their screen darkens and sways, a heartbeat plays and shapes surround them. |
| **Armor of the Abyss** | Lose your armour first (or start with none). Click, then get shot. | **Your armour bar fills at once.** Strands of smoke rise from the ground and wrap you for about 1 s, then dark smoking plates cover your torso, arms, legs and head. The hint reads "30% less damage" and "Obtenebration 5 + Fortitude 5, 3% each". Bullets take the armour first and hurt about a third less than normal. Then `/obt_dots 2 1` and cast again: the hint reads "9% less damage". `/obt_dots 5 5` puts it back. |
| **Shroud of Absence** | Aim at the ground under the dummy, press E. Step back, then walk in. | You see a faint ring. The dummy's body **disappears** while you stand outside the ring (its debug HP label, which is drawn text, stays) and **reappears** when you step inside. NPCs ignore you while you're inside. Hold **G** to walk the area slowly. |
| **Shadow Mark** | Look at the dummy, press E. Walk 50 m away (or drive off). Press **J**. | A violet ring and arrow mark the dummy. Pressing J: a quick fade, and you step out of the shadow right beside the dummy. Click the power again to remove the mark. |

**With `werewolf-spellcraft` running and `Config.FX.streamed = true`:** the hand glow, aura, ground mist, the Shadowstep closing and opening, hit puffs and the Shroud's opening burst use that resource's violet arcane particles. `/obt_debug` lists them under *Resolved* as `rnt_mg_arcane/...` or `rnt_aw_arcane/...`. By default (`streamed = false`) they are never played and `/obt_fx` skips them.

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
* **`/obt_debug`:** with no powers active, everything should read 0 or none, `Cam -1`, `TC idx -1`, `alpha 255`, `frozen false`, `invincible false`. With Arms of the Abyss up, the *Smoke* line should read `game particles`, about 25 to 32 of 32 emitters. A few seconds after the power ends it reads 0 emitters again.
* **`/obt_smoke`:** with Arms up, `/obt_smoke off` makes the arms fade within a couple of seconds while the dummy stays held; `/obt_smoke on` brings them back. `/obt_smoke emitters 12` thins every arm alike; `/obt_smoke emitters 32` restores them. `/obt_smoke ribbons` switches you to the hand-drawn smoke, `/obt_smoke particles` back. Without arguments it prints what is in use.
* **`/obt_fx limb`:** plays each smoke the tentacles can be made of, one after another, 3 m ahead. The first one that reports OK is the one in use.
* **Breadcrumbs:** with `Config.DevMode = true` and tracing off, cast any power and press F8: `TRACE power start …` and `TRACE power stop …` are there.

## 4. Tuning hints

* Arms too thin, too faint or too sparse → raise `Config.Draw.puffScale` (0.6) or `thickness`, lower `spacing` (0.9), raise `maxEmitters` (32, at most 64).
* Arms merge into one cloud, or the smoke is the wrong kind → run `/obt_fx limb`, pick the effect that looks best and move it to the top of `Config.FX.slots.limb`; a smaller `scale` on that line makes tighter strands. `Config.FX.tint` is its colour.
* Smoke lags behind arms that move → lower `Config.Draw.respawn` (0.5 m).
* More, fewer, longer or thicker arms → `Config.Powers.ArmsOfAbyss` (`tentacles`, `length`, `thickness`, `spread`) and `Config.Powers.BlackMetamorphosis` (`tentacles`, `tentacleLength`, `tentacleThickness`).
* Victims covered more often or more fully → `cocoonChance`, `wrapChance`, `cocoonTurns`, `coilTurns` in `Config.Powers.ArmsOfAbyss`.
* The caster's view of the Shroud too faint or too heavy → `Config.Powers.ShroudOfNight.casterOpacity`.
* Frame rate dips with many casters → lower `Config.Draw.maxEmitters`.
* You want the crisp hand-drawn smoke of 2.2 back → `Config.Draw.mode = 'ribbons'` (read *If the game crashes* in the README first); its own knobs are `maxTriangles`, `detail`, `strands`, `halo`.
* The Shroud should let outsiders see in a little → lower `Config.Powers.ShroudOfNight.outsideOpacity` from 1.0.
* Armor of the Abyss too strong or too weak → `Config.Dots` (the default dots) and `reductionPerDot`.
* Want the werewolf resource's violet particles as well → `Config.FX.streamed = true`.
* Too much screen shake or darkness → `Config.UI.reducedEffects = true`.
* Powers too strong or weak → `Config.Powers.<Id>`. Every number is there.
