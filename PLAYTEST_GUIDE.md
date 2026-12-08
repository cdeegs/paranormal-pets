# Paranormal Pets: playtest guide

One section per batch: what was built, what to try in Studio, and which builders to (re)run. Each new batch adds a section. Details and known issues are in CHANGELOG.md. Studio steps in every section assume the earlier ones are done.

**Controls so far**

| Action | PC | Gamepad | Phone |
|---|---|---|---|
| Walk, jump | WASD, Space | stick, A | stick, Jump |
| Sprint | hold Shift | hold L2 | Sprint button (tap on/off) |
| Bark | F | X | Bark button |
| Grab / drop | E | R1 | Grab button (becomes Drop) |
| Toss | hold Q, let go | hold R2, let go | hold Toss, let go |

The phone buttons only appear on touch devices (use Studio's phone emulator).

## Batch 0: Setup
**Built:** folder layout, config files with every tunable number, the remotes list, empty services and controllers wired into the boot order, a gray placeholder dog (named parts, joints, pivots, a mouth point on the jaw), STATUS.md and CHANGELOG.md.
**Try:** nothing to play yet. In Studio, open `Workspace.PetsDev.TestDog` and rotate a leg, the head, the jaw and the tail: each should turn around its joint.
**Builders:** `kit/tools/build_remotes`, the kit UI builders, then `10_pets_layout`, `20_placeholder_dog`.

## Batch 1: Dog controller
**Built:** you spawn as the gray dog. Walk, sprint, jump, a stamina bar, a bark (sound only), a third-person camera. Stamina is predicted on your screen and corrected by the server. Out of breath: let go of sprint before you can sprint again.
**Try:** hold Shift: speed 16 to 24, stamina drains in about 5 seconds and refills after a short pause. Press F to bark (at most one per 1.5 s). The bark is silent until you put a sound id in `ReplicatedStorage > Assets > Sounds > Game > Bark`.
**Builders:** `30_dog_character`, `40_dog_hud`.

## Batch 2: Grab and dangle
**Built:** grab and drop with E, R1 or the Grab button. The nearest item you can grab glows yellow. A refused grab shows a red toast. The item hangs from the jaw and swings as you run. Heavier things slow you down and lower your jump. A full mouth can't bark or grab. The server refuses grabs from too far away, too fast, too often, or on something already taken.
**Try:** eight gray boxes sit in a row 15 studs in front of you. Small = Light (Sheet Pup, Moth Bunny, candlestick, teacup), medium = Medium (GL1TCH Kitten, music box), big = Heavy (Pumpkin Hound, grandfather clock). Grab a small one and run in circles, then a big one: you should feel slower and jump lower. Two players: one grabs, the other can't take it.
**Placeholder numbers:** speed 95% / 85% / 70%, jump 100% / 85% / 60% (Light / Medium / Heavy). Paste your spec numbers to replace them.
**Builders:** `40_dog_hud` (new Grab button), `50_kit_authored` (startup fix, so the boot doesn't wait 15 s), `60_test_items`.

## Batch 3: Toss, catch and panic
**Built:** hold Q (R2, or the Toss button), let go to throw what's in your mouth. More charge throws further (a quick tap just drops it), heavier items fly shorter. Another dog with an EMPTY mouth catches it if the item passes within 4 studs of their mouth (mouth only: walking into it does nothing). Creatures you drop or miss run back toward their home spot after 1.5 s. Loud creatures in your mouth make noise, and so does a bark: a yellow ring spreads out from the dog.
**Lob and arc:** while you hold Q (R2 / Toss) a dotted yellow arc and the power bar show the throw. Hold longer = further. Check the dots end where the item really lands, and that heavy items give a shorter arc.
**Try (2 players: Test tab, Players: 2):** player A grabs a box and holds Q, then lets go while facing player B 15 to 20 studs away. B stands with an empty mouth where it will land and the box should snap into their mouth. Then B throws it back. Try the Pumpkin Hound (loud and heavy): it makes rings while carried. Drop a creature and watch it walk back to where it started (relics stay put). Solo: throw at a wall, or catch your own toss after the 0.4 s grace.
**Builders:** `40_dog_hud` (Toss button and charge bar), `60_test_items`, `70_effects` (the noise ring). Run them in edit mode, then save.

## Batch 4: House and banking
**Built:** a yard with your spawn and the Van, a one-floor house with 6 rooms, creatures and relics scattered in the rooms each run, a squad coin pool and a Dawn timer at the top of the screen. Carry an item into the green zone by the van to bank it.
**Try:** (1) Press Play: "Get ready 0:05", then "Dawn in 10:00" and the pool at 0. (2) Walk through the front door of the house. Boxes (creatures and relics) sit in the rooms. (3) Grab one, run back to the van and into the green disc: it vanishes, "+60 Moth Bunny banked" shows and the pool goes up. (4) Try a Pumpkin Hound (heavy, loud, 150 coins). (5) Two players: both see the same pool and timer. (6) Optional: to make the timer short, set `DawnSeconds = 30` in `ReplicatedStorage.Shared.Config.Expedition` and watch the run end: everyone drops what they carry, items clear, "Run over", then a new run.
**Switch:** `Config/Expedition.Bank.Mode`: "Auto" (carry in) or "Drop" (let go or toss it into the zone and it banks after 0.5 s).
**Builders:** `45_run_hud` (top bar), `80_house` (yard, van, house, spawn markers), then save. It also switches off other spawn points.

## Coming next (from the build prompt)
- **Feel Gate** (no code): you and 3 or more friends playtest carrying and tossing on phones. If most don't say it's fun, we redo Batches 2 and 3 before anything else.
- **Batch 5 Lamplighter AI:** the monster patrols, hears barks and loud creatures, chases, loses you when you break line of sight.
- **Batch 6 Ghost and results:** caught players become ghosts who float and ping; results screen with an even coin split.
- **Batch 7 Forms and saving:** banked creatures unlock as skins; equip screen and Collection Book; saving.
- **Batch 8 GL1TCH event, Batch 9 art and sound, Batch 10 polish and exploit tests.**

For every batch I will post a short "what to test" message like the ones above, and add it here.
