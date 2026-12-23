# Testing checklist

None of this has been run in GTA V yet. The code was checked statically: Lua 5.4 syntax, native names, sides and argument counts, and every asset name against the game data. The smoke was also rendered in a software mock-up of the same maths, which shows its shape but not how the game lights it. This list is the first in-game pass. Keep `Config.DevMode = true` while testing: no costs, no cooldowns, all dev commands available.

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
| **Shroud of Night** (as caster) | Aim at the ground under the dummy, press E. Walk in and out. Try **G**. | A burst where it lands, then only a faint violet ring about 14 m across with thin wisps of smoke standing on it. You can still see the dummy inside. Walking in changes nothing on your screen. **G** does nothing: the cloud stays put. NPCs inside run. |
| **Shroud of Night** (second player) | Have a friend cast it; look at it from outside, then walk in. | From outside: a mound of thick black smoke columns with a violet edge, taller in the middle. One step inside: the whole screen fades to black within half a second (hotbar and toasts stay), a low drone plays and a toast says why. One step out: sight returns. |
| **Arms of the Abyss** | Face the dummy from about 5 m and click. | A burst 3 m ahead, a black pool on the ground, and four arms of smoke rise and sway, each one unbroken from root to tip, with thin wisps round their feet. Within 0.5 s one reaches to the dummy: it is pinned in a writhing pose and its HP drops each second. Press **X**: it is released. No balls anywhere. |
| **Black Metamorphosis** | Click, then face the dummy within 6 m and press **H**. | A beast-transition flash; your body goes charred and dark with an aura, and four arms of smoke sway behind your back. H plays a slap animation, the arms whip forward and the dummy is thrown. Get shot by NPCs: you take much less damage. |
| **Tenebrous Form** | Click and run around. Let an NPC shoot you, walk into traffic, stand in fire. | Your body almost vanishes inside a black smoke cloud, the screen darkens and a heartbeat plays. You run faster and can't draw weapons. Bullets, cars and fire do nothing, and you pass through nearby people and cars. |
| **Shadowstep** | Aim at a point up to 30 m away, press E. Then aim at the dummy and press E. | First: the dark closes where you stood, a fast fade, and you appear at the point; a black pool is left at both ends for about 25 s. Second: the dummy vanishes and appears in front of you. |
| **Fear of the Dark** | Click near NPCs and the dummy. | Writhing shapes of smoke rise around up to 5 nearby people, and NPCs run in terror. (The dummy stands still on purpose.) On a second player: their screen darkens and sways, a heartbeat plays and shapes surround them. |
| **Armor of the Abyss** | Lose your armour first (or start with none). Click, then get shot. | **Your armour bar fills at once.** Strands of smoke rise from the ground and wrap you for about 1 s, then dark smoking plates cover your torso, arms, legs and head. The hint reads "35% less damage". Bullets take the armour first and hurt about a third less than normal. |
| **Shroud of Absence** | Aim at the ground under the dummy, press E. Step back, then walk in. | You see a faint ring. The dummy's body **disappears** while you stand outside the ring (its debug HP label, which is drawn text, stays) and **reappears** when you step inside. NPCs ignore you while you're inside. Hold **G** to walk the area slowly. |
| **Shadow Mark** | Look at the dummy, press E. Walk 50 m away (or drive off). Press **J**. | A violet ring and arrow mark the dummy. Pressing J: a quick fade, and you step out of the shadow right beside the dummy. Click the power again to remove the mark. |

**With `werewolf-spellcraft` running too:** the hand glow, aura, ground mist, the Shadowstep closing and opening, hit puffs and the Shroud's opening burst use that resource's violet arcane particles. `/obt_debug` lists them under *Resolved* as `rnt_mg_arcane/...` or `rnt_aw_arcane/...`. Without it, the same slots use the game's smoke, and `/obt_fx` reports those candidates as SKIP.

## 3. Safety and cleanup checks (5 minutes)

* **Death:** activate Tenebrous Form, Black Metamorphosis and Shadow Play, then die with `/kill` or a fall. Everything stops; after respawning you are normal alpha, not invincible, with no smoke.
* **Blinded, then the power ends:** stand in a friend's Shroud of Night until it runs out (45 s) or they turn it off. Your sight returns at that moment. `/obt_stop` also clears the darkness.
* **Resource restart:** with several powers active (Arms holding the dummy, a Shroud up, Armor on), run `restart obtenebration` in the server console. No leftover smoke, pools, frozen dummy or darkened screen.
* **Second player** (if available):
  * They see your hand glow, aura, arms of smoke, the Shroud's smoke and the Shadowstep bursts and pools.
  * They see your body dark or translucent through the state bag.
  * They stop seeing everything when you end the power or disconnect.
* **Disconnect while holding:** grab a second player with Arms, then quit. They are released.
* **`/obt_fx`:** every slot should show at least one OK. If a whole slot fails, that effect is drawn as wisps of smoke instead (still visible). Report which slot failed.
* **`/obt_debug`:** with no powers active, everything should read 0 or none, `Cam -1`, `TC idx -1`, `alpha 255`, `frozen false`, `invincible false`. With Arms of the Abyss up, the *Smoke* line should read a few hundred triangles and `textured`. If it says `plain strips`, the textures in `textures/` did not load.

## 4. Tuning hints

* Smoke too thin or too heavy → `Config.Draw.thickness` (wider or narrower), `Config.Draw.smoke` alpha (4th number), `Config.Draw.halo` alpha for the violet edge.
* Tentacles too busy → `Config.Draw.strands = 0`.
* Frame rate dips with many casters → lower `Config.Draw.maxTriangles`, or set `strands = 0`.
* The Shroud looks too solid or too thin from outside → `Config.Powers.ShroudOfNight.outsideOpacity`.
* Don't want the werewolf resource's particles → `Config.FX.streamed = false`.
* Too much screen shake or darkness → `Config.UI.reducedEffects = true`.
* Powers too strong or weak → `Config.Powers.<Id>`. Every number is there.
