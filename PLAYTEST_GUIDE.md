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
| Send loot to the boat | R | Y | Send button (near the boat) |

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

## Batch 5: Lamplighter AI
**Built:** a monster that patrols the house, comes to check on barks and loud creatures, chases you if he sees you, loses you if you break line of sight for 2.5 seconds, and catches you within 4 studs. Caught: you drop what you carry, a poof plays, and you're sent back to the yard. A red warning shows at the top while he is hunting.
**Try:** (1) Press Play and wait for the run. A gray tall monster with a lantern walks room to room. (2) Stay quiet at the front door, then bark (F) in the yard or hall: the top says "He heard something..." and he walks to the spot. (3) Stand in front of him in the open: "RUN! The Lamplighter sees you!" and he chases (he's faster than a walk, slower than a sprint: hold Shift). (4) Break line of sight behind a wall for a few seconds: "He's looking for you...", then he goes back to patrolling. (5) Let him catch you while holding something: you appear in the yard with an empty mouth and the item stays where you were caught. (6) Carry the Pumpkin Hound (loud): he comes to check even when you don't bark. (7) At dawn he disappears with the run.
**Tune:** `Config/Lamplighter` (speeds, vision range and angle, SearchTime, CatchDistance).
**Builders:** `90_lamplighter` (his model), `80_house` (patrol markers), `45_run_hud` (warning label), then save.

## Batch 6: Ghost and results
**Built:** being caught turns you into a see-through floating ghost who can ping. The run ends at dawn or when every player is a ghost, and a results screen shows the pool and your share before the next run.
**Try:** (1) Let the Lamplighter catch you: a white puff, you turn see-through and float, and whatever you carried drops. (2) As a ghost, click (or tap, or R2) on the floor: a blue marker appears for 5 seconds. Pings repeat at most every 2 seconds. (3) As a ghost, try E (grab) and F (bark): nothing happens, and the Lamplighter ignores you. (4) Two players: one caught, one free: the free one sees the ping markers and the ghost floating. (5) Get everyone caught: the results screen says "Everyone was caught!" at once. (6) Wait out a run (set `DawnSeconds = 30` to speed it up): "Dawn! You made it!" with the pool and "Your share" (pool split evenly). (7) After "Next run in 0" everyone is back in the yard as a normal dog.
**Builders:** `45_run_hud` (Results panel), `70_effects` (ping marker), then save.

## Batch 7: Forms and saving
**Built:** banking a creature unlocks its Form for the whole squad. Press B (or the Book button) for the Collection Book: unlock status, how many you banked, and Equip. Your unlocked Forms, your equipped Form, your coins and your Book counts are saved.
**Try:** (1) Press Play, start a run, bank a Sheet Pup: a big "New Form! Sheet Pup" pop-up. (2) Press B: Sheet Pup says Unlocked and Banked 1, the others say Locked. (3) Press Equip: your dog turns gray (rarity colors: Sheet Pup gray, Moth Bunny blue, Pumpkin Hound purple). Equip again to take it off. (4) Let the run end (set `DawnSeconds = 30`): the Book's Coins go up by your share. (5) Leave the game and rejoin in the published game: your Forms, equipped color and coins are still there. (6) Two players: the other player gets the same New Form! pop-up when you bank, and sees your color.
**Saving needs:** the published game, or Studio with Game Settings > Security > Enable Studio Access to API Services turned on. Otherwise Studio uses a throwaway store.
**Builders:** `55_forms_ui` (the Book), then save.

## Batch 8: GL1TCH event and Reduce Flashing
**Built:** a black Kitten in the Nursery. Grab it and the front door locks, a glowing portal opens in the Library, you have 45 seconds, and the Lamplighter gets faster. Carry it into the portal to escape with 500 coins and its Form. Run out of time and whoever holds it becomes a ghost. A Settings button has a Reduce Flashing switch.
**Try:** (1) Press Play, walk to the Nursery (the far right back room) and grab the black box (GL1TCH Kitten). (2) The screen tints purple and flickers, the top shows "GL1TCH! Carry the Kitten into the portal", a glowing disc appears in the Library (left back room), and a red barrier appears at the front door. (3) The Lamplighter comes quickly. Carry the Kitten to the portal disc: "The Kitten escaped! +500 coins", the door opens, and its Form is in the Book. (4) Next run, grab it and wait 45 seconds: "The glitch swallowed the Kitten..." and you become a ghost. (5) Settings button (under Book): turn on Reduce Flashing, then do the event again: the tint stays steady and the portal doesn't pulse. (6) Rejoin: the switch is still on.
**Tune:** `Config/Expedition.Glitch` (PortalSeconds, SpawnChance, AlertRadius), `Config/Lamplighter.GlitchSpeedMultiplier`.
**Builders:** `10_pets_layout`, `45_run_hud`, `56_settings_ui`, `60_test_items`, `80_house`, then save.

## Batch 9: Art and sound
**Built:** the dog, the 4 creatures, the 4 relics, the Lamplighter and the house furniture all have blocky looks now (no gray boxes). Sound slots and a sound player exist, but the sounds aren't made yet. Fix: a highlighted item is never "too far".
**Try:** (1) Press Play: your dog is tan with a red collar. (2) Walk to the test row: Sheet Pup (white), Moth Bunny (blue with wings), Pumpkin Hound (orange), candlestick, teacup, music box, grandfather clock: each looks different. (3) The Lamplighter has a tall hat and glowing eyes. (4) The house rooms have furniture and you can still get through every door. (5) Walk toward an item: it only glows when you're close, and when it glows, E always grabs it. Try it while running at it and while a creature is running home. (6) The bark is still silent: there are no sounds until we make them.
**Builders:** `10_pets_layout`, then `20_placeholder_dog` AND `30_dog_character` (the new dog), `45_run_hud`, `55_forms_ui`, `56_settings_ui`, `60_test_items`, `70_effects`, `80_house`, `90_lamplighter`, then save.

## Batch 10: Polish and exploit tests
**Built:** the server now catches speed hacks and teleports, drops items that get far from the mouth, and caps jump power. Remote spam limits are tested.
**Try:** (1) Play normally on PC and phone: walking, sprinting, jumping, tossing and chasing creatures should never snap you back. If you get yanked back during normal play, tell me. (2) In Studio's command bar while playing, run `game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame += Vector3.new(80,0,0)` : you should be put back where you were within half a second. (3) Run `game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = 100` : you still walk at normal speed. (4) Same with `JumpPower = 200`: jump height stays normal. (5) Carry an item and teleport yourself to the van as in (2): you are snapped back and nothing banks.
**Tune:** `Config/AntiCheat` (SpeedSlack, StrikesToAct, StrikesToKick).
**Builders:** none new. Just install the scripts, then save.

## Lighthouse Island map
**Built:** the plain house is now a lighthouse island with a cottage and a tall red and white Lighthouse to match the Lamplighter. Everything works as before.
**Try:** (1) Press Play: you start on the island by the path, the lamp posts glow, the pier and the beached boat are on the south side, and the Lighthouse beam shows above the cottage. (2) Carry something to the green disc by the boat: it banks. (3) Walk through the cottage, out the Bedroom's back door, along the walkway into the Lighthouse's Lamp Room: it has items and the Lamplighter patrols it. (4) You can't walk into the sea or off the island. (5) GL1TCH still works: Kitten in the Nursery, portal in the Library, front door locks.
**Tune:** change room numbers in builder `80_house`.
**Builders:** just `80_house`, then save.

## Lighthouse Tower map
**Built:** the whole map is one tall Lighthouse. Loot gets better floor by floor, the best at the top. Hide in closets and behind crates to lose the Lamplighter.
**Try:** (1) Press Play: walk up the path and into the tower door. (2) Take the ramps up (west lane, then east lane, and so on). (3) Ground floor has cheap loot (Sheet Pup, candlestick), the top floors have Pumpkin Hounds and the clock. (4) Hide in a closet (open to the south) when the Lamplighter comes. (5) Carry loot back down the ramps to the boat. (6) Throw while walking forward: the item flies ahead of you and lands where the arc shows. (7) The Kitten is on floor 3, the portal on the ground floor back room.
**Builders:** just `80_house`, then save.

## Stilt Lighthouse, boat bank, dark mood
**Built:** the level is over water. You spawn on a pier; the Lighthouse is on stilts at the end of it. The bank is a boat you drive.
**Try:** (1) Press Play: it is night, the inside of the tower is dark with warm lamps. (2) Walk onto the boat's deck. (3) Go to the wheel (back of the boat) and hold G to take the helm. W/S move, A/D steer. Space gets off. (4) Park the boat anywhere, carry loot onto the deck (inside the green disc): it banks. Try driving to the tower dock and loading there. (5) F2 shows the Admin bar (Studio only): press a creature name to wear its color. (6) Climb all 5 floors: roofs, red eaves and windows outside.
**Tune:** `Config/Boat` (MaxSpeed, TurnRate, Accel).
**Builders:** run `build_remotes` once, then `80_house` and `85_lighting`, save.

## Coming next (from the build prompt)
- **Feel Gate** (no code): you and 3 or more friends playtest carrying and tossing on phones. If most don't say it's fun, we redo Batches 2 and 3 before anything else.

For every batch I will post a short "what to test" message like the ones above, and add it here.

## Lighthouse, lobby and boat (latest)
**Built:** a 3-story screwpile lighthouse like the reference photo with a spinning lamp; a lobby with one portal; a far start dock; a boat that drives the right way.
**Try:** spawn in the lobby and walk into the glowing portal. You arrive on the start dock; the boat is next to it. Walk to the wheel and hold G, then drive with W A S D (W goes toward the bow, the way the boat points). Sail north to the lighthouse dock and climb the stairs. Look up: the lamp and its two beams should turn. Climb the ramps (3 stories), grab loot, carry it back down onto the boat deck to bank it.
**Builders:** copy the scripts, then run `75_lobby`, `80_house`, `85_lighting`. Save and publish.

## Lighthouse round 2
**Built:** the lamp spins in the top lantern room; the Lamplighter is an old man with a lantern; z-fighting fixes; a furnished interior; two vents.
**Try:** look up from the boat: the lamp and beams should turn in the black lantern room. Inside story 1, walk to the north-west corner (behind the bookshelves): a dark vent opening leads up a duct to the terrace outside story 2. In story 2, the vent near the north-west corner leads up to the gallery beside the lantern room. Check the boat deck, stairs and floors for flickering surfaces.
**Builders:** copy scripts, then run `75_lobby` (unchanged), `80_house`, `90_lamplighter`, `85_lighting`. Save and publish.

## Boat and docks
**Try:** drive the boat into both docks: it should slide through them without sticking. Near the lighthouse dock, press X at the dock post to climb onto the dock from the boat, C to hop back; at the start dock press C to hop on the boat. Builder: re-run `80_house`.

## Round 3 fixes
**Try:** the vents are gone; the inside of the lighthouse is dimmer; park the boat beside the lighthouse dock and just jump onto the dock (and back); drive straight at the dock or the stairs: the boat should stop short. Watch the Lamplighter: he should not stay stuck on furniture. Builders: `80_house` (the Lamplighter and loot art stay).

## Throws, R, sparkle and hiding
**Try:** carry loot toward the boat and hold Q to throw it at the boat: it should bank the moment it touches the boat area (sparkle burst, coins go up) and never bounce away. Carry something and stand about 10 studs from the boat: "R: send it to the boat" shows; press R and it banks. Loose loot should twinkle, the Golden Bone glows gold. A "Hop!" arrow bobs over the bow when you are near the boat on foot. Stand inside a closet (story 1 near the east side, story 2 east side) while the Lamplighter walks by: he should not see you unless he is right next to it. When he does spot you his lantern flares red.
**Builders:** copy scripts, then run `80_house` only. Save and publish.

## Quota stars and the Doghouse
**Try:** in the lobby, press H (or the Doghouse button): your coins, stars, 4 perks and the maps list. Buy a perk if you have coins. Start a run: the top bar shows "Pool X / 200 [stars]". Bank loot; at 200 you have 1 star, 300 = 2, 400 = 3. After the run the results screen shows the stars and your coins; the Doghouse shows your best stars per map. Try Fast Paws (a little faster), Strong Jaw (heavy loot slows you less), Golden Collar (more coins next run). New remote: run build_remotes. No 80_house needed.

## Party, streak, contracts, shop
**Try:** in the lobby the top bar says "Night starting! Enter the portal" during the 20 s countdown; with a friend, both enter before it ends; entering mid-run is refused. Clear a night (200 coins) then start another: the quota is higher and the results say "Night 2". Fail a night: the streak resets but stars, perks and coins stay. Open the Doghouse (H): Today shows 3 contracts and your login streak; finish one and get its coins. Shop: 2x Coins, VIP, Forms (free "Test" purchases in Studio). Get caught in a run: a "Revive me" button shows; buying it stands you back up and the Lamplighter pauses a few seconds. Closets are gone: check he never gets stuck in story 1/2. Builders: 80_house (then re-apply the Blender art).

## Replay round (rare nights, book, push luck, friends, cosmetics, weekly)
**Try:** in the lobby toggle "Push your luck" (only counts if most of the squad votes yes); on the night the bar shows the higher quota and a banner. Play several nights: sometimes a Blood Moon (red tint, faster Lamplighter), Fog Night (fog) or Golden Night banner appears; the results line names it. Bank things: the Doghouse Collection book fills (rewards at 25/50/100%). The Weekly line shows its progress. Wardrobe: buy (free test in Studio) or wear a collar, hat or trail, check it shows on the dog and survives respawn. With a friend the results say "Squad bonus +10%". New remotes: run build_remotes. No 80_house needed.

## Lobby: haunted pet shelter
**Try:** spawn in front of the shelter, walk through the front door (dog must fit easily), look at the kennels, rug and benches, the Doghouse counter and portrait wall (press H opens the shop/book), then walk into the glowing arch at the back to start the night. Builder: run `75_lobby` only (not 80_house).

## New players hooked fast (2026-12-11)
**Built:** side systems unlock one night at a time, "NEW" cards, one-time tips, a big first catch, phone Send button, phone lobby layout.
**Try:** best on a fresh account (see NEW_PLAYER_TEST.md). On your own account everything is unlocked, so to see night 1 set your Pets.Runs to 0 and Pets.Banked to {} in a Studio test save. Grab a heavy item (tip), get seen (tip), get caught (tip), bank once (FIRST CATCH!). Finish the night: Doghouse, Shop and Pet Book cards in the lobby. Phone emulator: Send button near the boat, lobby buttons on the left.
**Builders:** none.


## Fun pass (2026-12-11)
**Built:** the gold jackpot creature, mid-air catch bonus, star bonus pay, flying coins on bank, "?" and "!" over the Lamplighter, hiding barrels, Lamplighter footsteps/hum (once sound ids are in).
**Try:**
1. Start a night: a note says a gold jackpot pet is loose. Find the gold creature, walk up: it runs. Sprint to catch it and bank it: "Jackpot banked!", x3 coins.
2. Bank anything: coins fly from the boat to the pool at the top, the number pops, the screen shakes a little.
3. Bark near the Lamplighter: a "?" over him. Let him see you: a red "!" and the red edges. Run into a barrel lying on its side: "Hidden" shows, and he loses you.
4. With a friend: throw something to them, they catch it mid-air: both get "Nice catch! +15".
5. End a night with a star: your coins include the star bonus (and x1.5 on your first 3 nights).
