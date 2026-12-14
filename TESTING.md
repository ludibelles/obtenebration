# Testing checklist

None of this has been run in GTA V yet. The code was checked statically: Lua 5.4 syntax, native names, sides and argument counts, and every asset name against the game data. This list is the first in-game pass. Keep `Config.DevMode = true` while testing: no costs, no cooldowns, all dev commands available.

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
  * the power's own `verify` check, for example: alpha changed, camera rendering, invincible, body hidden, dummy frozen, moved more than 1 m, detonated
  * after stopping: no particles, modifiers or spawned entities left; alpha back to 255; no script camera; not frozen, invincible or invisible; screen not faded out
* Between powers you are moved back to your start point and healed, and the dummy is re-placed and healed.
* **A FAIL line says why.** Common causes:
  * `did not start: …` — server denial or targeting
  * `verify error` — a bug in the check itself
  * `CLEANUP: …` — something wasn't restored, which is a real leak worth reporting

`/obt_all` does not press power-specific keys (G, X, H, J, E). Test those by hand below.

## 2. Per power, by hand (about 10 seconds each)

Open the wheel with **F6**, click the power, and confirm a target with **E** where asked.

| Power | Do this | Expect to see this |
|---|---|---|
| **Shadow Play** | Click it near some NPCs (not the dummy). | Black smoke wisps on both hands, both feet and your head. A faint purple ring around you. Within 1-2 s nearby NPCs run away. Shooting near them, they miss. Click again: wisps fade and the deactivate sound plays. |
| **Shroud of Night** | Aim at the ground about 15 m away, press E. | A black, smoking sphere about 14 m across. Walk into it: the screen goes near-black, the camera sways and a low drone plays. Walk out: it all fades back. Hold **G** while aiming elsewhere: the sphere drifts to your crosshair. |
| **Arms of the Abyss** | Face the dummy from about 5 m and click. | Smoke bursts 3 m ahead and four black tentacles rise and sway. Within 0.5 s one lashes to the dummy: it is pinned in a writhing pose and its HP drops each second. Press **X**: it is released. |
| **Black Metamorphosis** | Click, then face the dummy within 6 m and press **H**. | A beast-transition flash; your body goes charred and dark with an aura, and four tentacles sway behind your back. H plays a slap animation, the tentacles whip forward and the dummy is thrown. Get shot by NPCs: you take much less damage. |
| **Tenebrous Form** | Click and run around. Let an NPC shoot you, walk into traffic, stand in fire. | Your body almost vanishes inside a black smoke cloud, the screen darkens and a heartbeat plays. You run faster and can't draw weapons. Bullets, cars and fire do nothing, and you pass through nearby people and cars. |
| **The Darkness Within** | Look at the dummy, press E. Lose some health first to see the heal. | A flowing beam of dark spheres from the dummy's chest to your mouth, and an aura on the dummy. Its HP falls (12 HP per second by default) and yours rises by half of that. Walk more than 32 m away: "link broken". |
| **Shadow Perspective** | Aim at a spot 30-60 m away, press E. | The camera glides to that spot about 1.4 m off the ground. The image turns black-and-white film-noir and the mouse looks around. Your body kneels, translucent. **E** or **Backspace**: the camera glides back. |
| **Shadowstep** | Aim at a point up to 30 m away, press E. Then aim at the dummy and press E. | First: smoke where you stood, a fast fade, and you appear at the point with smoke. Second: the dummy vanishes in smoke and appears in front of you. |
| **Shadow Lair** | Aim at a spot 10-20 m away, press E. Then press E again. | A smoke burst, then the screen becomes a drifting black void reading "THE ABYSS", and your body is gone. **E**: you appear at the spot you marked. Try again and press **Backspace**: you appear where you went in. Waiting 30 s also returns you to the entry point. |
| **Shadow Twin** | Click, walk around, then free-aim (right mouse) at the dummy. | A dark, translucent copy of you with an aura appears beside you and follows you. When you aim at the dummy it charges it with a knife. Kill the twin (shoot it): you get a hit flash, take damage and see "backlash". |
| **Oubliette** | Look at the dummy, press E. | A rotating cage of black bars and a smoke column surround the dummy. It freezes in a cowering pose and its HP drops by 4 per second. After 15 s (or clicking the power again) it is released. On a second player: their screen goes black with a heartbeat. |
| **Shadow Watchtower** | Click. Let NPCs shoot you. Press **E**, aim 10-20 m away, press E. | Your body fades into a near-invisible shadow on a dark ground smudge, and the screen tints blue-dark. You take no damage. Shifting moves you, with smoke, to the aimed spot. **Backspace** re-forms you. |
| **Ahriman's Demesne** | Stand near NPCs, the dummy and a parked car, then click. | A 3 s channel: your arms rise, a red ring grows, six shadow columns appear, a channel bar fills and the shake builds. Then a black blast, a flash and a big shake: NPCs and the dummy fly away hurt, and the car's windows burst. |
| **Fear of the Dark** | Click near NPCs and the dummy. | Writhing shadow-shapes rise around up to 5 nearby people, and NPCs run in terror. (The dummy stands still on purpose.) On a second player: their screen darkens and sways, a heartbeat plays and shapes surround them. |
| **Armor of the Abyss** | Click, then get shot. | Shadow strands rise from the ground and wrap you for about 1 s, then dark smoking plates cover your torso, arms, legs and head. Bullets do about a third of normal damage. |
| **Shroud of Absence** | Aim at the ground under the dummy, press E. Step back, then walk in. | You see a faint ring. The dummy's body **disappears** while you stand outside the ring (its debug HP label, which is drawn text, stays) and **reappears** when you step inside. NPCs ignore you while you're inside. Hold **G** to walk the area slowly. |
| **Shadow Mark** | Look at the dummy, press E. Walk 50 m away (or drive off). Press **J**. | A purple ring and arrow mark the dummy. Pressing J: a quick fade, and you step out of the shadow right beside the dummy. Click the power again to remove the mark. |

## 3. Safety and cleanup checks (5 minutes)

* **Death:** activate Tenebrous Form, Black Metamorphosis and Shadow Play, then die with `/kill` or a fall. Everything stops; after respawning you are normal alpha, not invincible, with no smoke.
* **Camera powers:** start Shadow Perspective, then type `/obt_stop`. The camera returns and the screen is normal.
* **Resource restart:** with several powers active (including the Twin and Oubliette on the dummy), run `restart obtenebration` in the server console. No leftover smoke, twin, frozen dummy, darkened screen or stuck camera.
* **Second player** (if available):
  * They see your wisps, aura, tentacles, shroud sphere, cage, beam and blast.
  * They see your body dark or translucent through the state bag.
  * They stop seeing everything when you end the power or disconnect.
* **Disconnect while holding:** grab a second player with Arms or Oubliette, then quit. They are released.
* **`/obt_fx`:** every slot should show at least one OK. If a whole slot fails, that power falls back to purple marker blobs (still visible). Report which slot failed.
* **`/obt_debug`:** with no powers active, everything should read 0 or none, `Cam -1`, `TC idx -1`, `alpha 255`, `frozen false`, `invincible false`.

## 4. Tuning hints

* Spheres look half or double the intended size → `Config.Draw.sphereScale`.
* Too much screen shake or darkness → `Config.UI.reducedEffects = true`.
* Powers too strong or weak → `Config.Powers.<Id>`. Every number is there.
