# Changelog

## 2026-12-16: playtest fixes, fun-review build installed and PUBLISHED (place v237)
- Installed the fun-review build (claude/project-thread-etkrvy) in Studio. Greenhouse map, lobby portal and art moved to ServerStorage.Removed_Greenhouse_20261216 (move back to restore). Tide flats built (TideFlats apply()).
- Fixes from the live playtest: E by an open cage grabs the pet before a toy (Carry.PetFirst); carried pets no longer wriggle free on the docks (Water.NearY -0.5); the coach card waits for the monster card and sits under the HUD message line; shorter toasts that fit.
- Tide chip moved top right (was hidden behind the night bar); only 1 tide-flat spot is filled first (a first night put 4 of 6 pets out on the far flats).
- Carnival: the prize bar is on screen (it sat behind the night bar); cages ride the carousel (all cages were too big for the size check, so none rode); tutorial, guide and tip say "Tap ... on the gold" there, not "Hold".

## 2026-12-13 (report card): squads go in together, Wick's memories and the ending, a clearer lobby
- Squad Ready button: the leader picks the map, and when everyone is ready the squad counts down 3 s and goes in together.
- Wick's Memories page on the Pet Book, and an ending cutscene after the last memory.
- Lobby buttons are big picture tiles, two to a row; PLAY! floats over the portal to take next, locks show how many more pets a map needs.
- Z-fighting fixed on the shipwreck island, sea rocks and lobby; skins walk, run and jump; tutorial walks through each first action.
## 2026-12-13 (fun review, Greenhouse scrapped): Lighthouse and Carnival play differently
- Charlie: scrap the Greenhouse, don't overcomplicate the core loop. The Greenhouse portal and its Doghouse entry are gone; its 8 pets are out of the Pet Book (still known by Id so old saves load). Charlie kept the rest: carnival cages open with a tap-on-the-gold prize game, lighthouse pets get scared of the sea and wriggle free, dropped carnival pets float like balloons then go home to their cage.
- Lighthouse: a tide clock (low tide opens two sandy tide flats off the shipwreck island with the best pets; high tide floods them and slows wading dogs), a midnight storm (lightning shows every cage through walls), and the lamp beam hears a dog opening a lock out in the open.
- Carnival: cages ride the Ferris wheel and the carousel; the Ringmaster's "showtime" has a hunting light that gets faster than a walking dog by dawn plus 2-3 lights sweeping the midway; a midnight parade of floats to dodge or ride as a fast lane (not a hiding place).
- A caught dog's pet goes back into its cage.
- Code only so far (branch claude/project-thread-etkrvy): not installed in Studio, not walk-tested.

## 2026-12-13 (later): bigger Greenhouse, new Gardener rule
- Two new wings (Pond Garden, Mushroom Cellar), more pets and loot per night, vine nooks opened from lantern posts.
- The Gardener waters the garden with a visible circle instead of following a carried lantern.

## 2026-12-13: maps by pets, a real Squad tab, Greenhouse pets
- Carnival opens at 3 kinds of pet found, Greenhouse at 6 (was stars). Signs show "N/3 Pets".
- Squad tab in the lobby (Squad / Friends tabs, Invite buttons, Ready ticks, Leave); walk-up prompt removed.
- Eight new Greenhouse pets with Moonlit and Rainbow variants, built in Blender in the same voxel style; the Greenhouse stops borrowing pets.
- Checked in Studio: server 34 / client 55 modules, 0 problems; ProgressionRules spec 106 checks; a Greenhouse night spawns the new pets. Portraits are not uploaded yet.

## 2026-12-12: playtest notes
- Intro Next/Skip all, volume sliders, PC camera mode, centred pickup prompt, Pet Book, signs, pets face forward, skin animations.
- Go home by default, 1 and 2 stars open maps 2 and 3, all pets rescued starts the escape.
- Sea tentacles move, sea monster reaches the bottom floor, Lamplighter a bit faster.
- Ringmaster spotlight rule, scarier carnival music, hunted heartbeat tint, monster rule card, first-night checklist, cages from any side, lobby squads.

## 2026-12-12: The greenhouse rebuilt in the Carnival's voxel style
Charlie said the first greenhouse art did not match the other maps. It is rebuilt from scratch in Blender with the same engine, voxel size and painting as the Carnival.
- Half-stud voxels everywhere (the Gardener uses the same tiny voxels as the Lamplighter and the Ringmaster).
- Lumpy hedges on brick planters, mossy brick walls, rusty iron frame and roof ribs with hanging vines, planted beds, a pond, the old tree, an iron fence and gate, the garden cart, glowing flowers and mushrooms, a pixel ground.
- The vine walls are voxel art too and still shrink away from a lantern.
- New portal arch in the lobby and a new Gardener: straw hat, apron, watering can, glowing eyes.
- Checked in Studio play: server 33 / client 50 modules, 0 problems; all three portals start a night; the Gardener walks; a vine wall opens for a lantern.

## 2026-12-12: Overhaul batch 9, Map 3: the Overgrown Greenhouse and the Gardener
A third map with a monster that plays differently from the other two. The Lamplighter looks for you, the Ringmaster listens for you, and the Gardener does not care about you at all: she follows her lanterns.
- A green portal in the lobby (left of the Lighthouse one) opens at 8 stars. Chapter 3: "The Garden That Grew Too Much". You bring pets to a garden cart at the gate.
- Four lanterns hang on posts. Carry one in your mouth and any vine wall within 15 studs shrinks to the floor. Behind the vines are five nooks with the best pets. Lantern or pet, never both, so you have to put the light down to take the pet.
- The Gardener walks to whichever lantern has left its post. One on the floor she picks up and carries home; one in your mouth she follows, and she catches you if she reaches you. While a lantern is out she notices nobody, so a dog hiding in a nook is safe unless she walks into it. Vines never grow back while a dog is behind them.
- The screen tells you what she is doing: "She is coming for the lantern!", "Drop the lantern or run!", "She is taking the lantern back."
- She has her own lines ("A flower for every pet...", "Back on your post, little light.") and Old Wick has three new memories about her (18 in all).
- The greenhouse holds 8 pets a night, borrowed from the other maps for now (Lantern Duckling, Hermit Hamster, Fog Fox, Anchor Turtle, Cotton Candy Lamb, Ticket Bat, Starmane Cub, plus the every-map pets).
- The map, portal and Gardener are voxel parts built by a script (ServerStorage.GreenhouseArt), not Blender models yet: uploading models needs Charlie's yes.
- Under the hood: the code that knew about "the Carnival" now reads a table of land maps (Pets/MapPlaces.Land), so map 4 is a row, not a rewrite.
- Checked in Studio play: server 33 / client 50 modules, 0 problems; all three portals start a night (Lighthouse with the Lamplighter, Carnival with the Ringmaster, Greenhouse with the Gardener). In the greenhouse: grabbed a lantern, the vine wall opened and stayed open while the dog was inside, she fetched the dropped lantern and hung it back, she caught the dog when it stood still with the lantern, a caged pet was unlocked, carried out and banked ("On the cart!"), the next night started. Found and fixed on the way: her status line said "He heard something...", she chased dogs that had already dropped the lantern, nook cages had their lock facing the back wall, flowers were too big, and she was a little too fast (fetch 10, chase 13.5; a dog with a lantern does 15.2).
- Not checked: two dogs at once, a phone layout pass of this map, a full five-night week here.

## 2026-12-12: Overhaul batch 8, the new story, told while you play
The old story was "the Lamplighter steals pets". The new one (approved 2026-12-12): Pawprint Hollow is where loved pets rest, and the grown-ups who looked after them could not say goodbye. Nobody is wicked. The full story is in STORY.md.
- Old Wick remembers. After every night you finish he has one new memory, and it is the first thing he says when you come home. Fifteen in order, from "You did it! That pet is home now." to "One day he will see me. Keep going, pup."
- The monsters talk. A speech bubble over the Lamplighter says "Wick? Where are you, boy?" on his round, "Wick?! Is that you?" when he sees a dog and "There now. Safe and sound." when he catches one. The Ringmaster has his own lines ("The show must go on!", "Take a bow, little star!"). New controller Pets/StoryController.
- The intro now says "The Lamplighter locks them up." and "Tonight, we bring them home."
- Each map is a chapter: the loading screen says "Chapter 1: The Keeper's Light" or "Chapter 2: The Show That Never Ends" on the way in, "Home to Pawprint Hollow..." on the way back, and repeats one of Wick's memories you have earned. The tip "Press H for upgrades" (wrong on phones) is gone.
- Old Wick's first lines for a new dog explain the premise: "Woof! I'm Old Wick. I'm a ghost!" and "Only dogs can see me. Lucky you!"
- All story words are in one file, Config/Story.
- Checked in Studio play: server 32 / client 49 modules, 0 problems; both portals start a night. Old Wick told memories 1, 2, 3 in order; the Lamplighter said two round lines in 40 s and a catch line; the Ringmaster said two round lines in 32 s; the Carnival loading screen said "Chapter 2: The Show That Never Ends" with a memory under it. The bubble itself was checked on a copy (Studio's capture does not draw always-on-top bubbles).

## 2026-12-12: Overhaul batch 7, the first five minutes on a phone
I played a brand-new dog's first night in Studio's iPhone 13 layout, from the intro to the results card, and fixed what got in the way.
- The Lamplighter caught the new dog about two seconds after its first grab. His calm start was 50 seconds, and on a phone the row alone takes longer. On your very first night he now sees nobody until your first pet is on the boat, then wakes 12 seconds later with a "The Lamplighter woke up!" note. The first rescue is always a win (Config/Lamplighter.FirstNightSafeSeconds, FirstNightAfterRescue).
- The guide said "Tap Grab" while no Grab button was on screen (the guide measured from the dog's body, the button from its mouth). It now says "Tap Grab" only when the button is there, and "Walk up to the pet" when you are close but not close enough. Grabbing also reaches further (9 studs, was 7.5), so a pet right beside the dog can be picked up.
- A pet dropped in the sea was left floating out of reach when the dog was put back on the boat. It now hops back onto the dock where you last stood (or to its own spot).
- The results card was taller than a phone: the buttons and the "Next:" line ran off the bottom. It now shrinks to fit.
- The first-rescue banner's second line ran under the Row button. It now just says "Sheet Pup is safe!".
- Checked in Studio play (iPhone 13 layout): server 32 / client 48 modules, 0 problems; both portals start a night; the first night showed the Lamplighter asleep for 594 s, the first rescue cut that to 12 s; a pup carried off the dock came back to the dock.

## 2026-12-12: Overhaul batch 6, pets worth keeping and coins worth saving
The review said a rescued pet becomes a line in a list. Growing pets (Big, Glowing, Mega), snacks and coin cosmetics were already in the game, but hidden in a Doghouse tab that opened after four nights. This batch gives pets a name and a daily reason to visit them, and puts the pets in front of the shop.
- Name your pets. In the Doghouse Pets tab every rescued pet has a "Name it!" button; each tap gives it a new name from a list of 79 (Config/PetNames: Biscuit, Mochi, Pickles...). Names are never typed, so nothing rude can appear and no text filter is needed. The name floats over the pet that follows you and over your pets at home, and the Pets tab shows the name in place of the kind. Free.
- The daily cuddle. Stand in your Pawprint Hollow plot and hold Cuddle once a day: every kind of pet that lives there gives coins (3 common, 6 rare, 12 epic, 25 legendary, 40 secret; +50% for each time the pet has grown), and with five kinds or more you also get a treat. The pets hop with hearts. So a bigger, more grown collection pays more every day (Config/PetGrow.Cuddle).
- Pet Pals opens after 3 nights and the shop after 4 (they were the other way round).
- The results screen points at the next pet you can grow ("120 more coins to grow Peanut Big!") before it mentions dog perks.
- The Pets tab rows show the level on the second line, so long names fit.
- Checked in Studio play: server 32 / client 48 modules, 0 problems; Lighthouse and Carnival portals start a night; ProgressionRules spec 104 checks pass. With six kinds of pet at home the cuddle paid 55 coins and a treat, six hearts showed, and a second cuddle the same day said "Your pets are happy today!". Naming put "Peanut" over the following pet and over the pet at home (screenshot).

## 2026-12-12: Overhaul batch 5, a reason for every night
The review said a five night Moon Week was the same night five times, and one bad night threw the week away.
- Every night of the week is a different kind of night (Config/Expedition.Week.Themes): night 1 plain, night 2 Golden Night (three gold pets), night 3 Fog Night, night 4 Red Moon (he is faster, the most coins), night 5 the Full Moon. They used to be rare random rolls that only opened after 8 nights; now they start after one finished night. The start-of-night line says "Night 2 of 5: Golden Night! Three gold pets tonight!" and the corner chip shows the night's name.
- Fog Night has fog now. Roblox ignores Lighting.FogEnd while an Atmosphere is in Lighting, so it never showed. The night puts the Atmosphere away and brings it back after (Config/Extras fog distance 110 studs).
- "Blood Moon" is called "Red Moon" (Mild rating wording).
- The star goal follows the week, not an endless streak: night 1 is the base goal, each night adds 12%, and every new week starts easy again. Before, the goal climbed for 8 nights and stayed there.
- A kinder fail (Config/Progression.Streak.KeepOnFail): no star means you play that night again. The week is not thrown away. The results line says how many coins short you were and "Try Night 3 again!", and no longer says "Buy Strong Jaw now!".
- Push your luck is switched off (the week has its own harder nights) and its side button and unlock card are gone. The Role side button is gone too; roles are still picked inside the Doghouse. The lobby rail is five buttons.
- The Book button is put away during a night (B still opens it). Settings stays.
- Doghouse map rows say "Best: 2 of 3 stars" (they drew stars as * and -).
- Checked in Studio play: server 32 / client 48 modules, 0 problems; Lighthouse and Carnival portals start a night. Golden Night on the Lighthouse had 3 gold pets and the star pet still appeared mid-night; a night 2 with no star came back as night 2 with the line "135 more coins for a star. Try Night 2 again!"; Fog Night seen on both maps (screenshots).

## 2026-12-12: Overhaul batch 4, the Ringmaster rebuild
His one signature mechanic stays "freeze when the music stops" (approved 2026-12-12), but it is now a game with something at stake. Before, you let go of the stick, he stood still for 4 seconds, and nothing happened.
- He keeps walking in the silence, slowly (Config/Lamplighter.Ringmaster.Music.ProwlSpeed = 6; his patrol is 8). Who he has a clear line to keeps changing, so you hold still while he walks past you.
- Working a cage lock counts as moving (LockCounts; new CageService.isWorking). The lock keeps its progress, so you let go, wait, and carry on. The screen says "FREEZE! Let go of the lock!".
- While the music plays he still notices a dog within 8 studs on his floor (NearNotice), from any side. No dancing round his feet. The usual fair warning before a catch still applies.
- The rhythm is uneven: music 7 to 16 seconds, silence 3 to 6.5 seconds, and nobody is told how long a silence lasts (the music coming back is the signal).
- His trick: after two real silences, one warning in five ends with the music picking up again ("Just kidding! Keep going!"). Never twice in a row, never on a rookie night (rookie nights also keep a fixed 3.5 second silence). Pure rule: LamplighterRules.ringFake.
- "Moving" now means the dog is being steered and is going faster than MoveSpeed. Speed alone used to count, so a dog he bumped into while it held still was "moving" and got chased.
- Range of his look in the silence is 70 studs (was 80).
- Checked in Studio play: server 32 / client 48 modules, 0 problems; both portals start a night. Measured on a Carnival night: he walked 23 studs in a 3.8 second silence and 38 in a 6.3 second one; a dog standing still 11 studs from him with a clear line through a whole silence was not chased; a dog walking 18 studs from him was chased 0.4 seconds after the reaction time; a dog 5 studs behind him during the music was chased at once; tricks happened.

## 2026-12-12: Overhaul batch 3, one screen language (phone first)
Checked on an iPhone 13 screen (749 x 388) in the Studio device simulator.
- One message line. Eight controllers each drew their own words at a fixed spot (state hint, guide, tip, rescue banner, monster alert, rare night, freeze countdown, boat rush, Moon Week banner) and on a phone they piled up on the timer. They now hand their words to one plate under the top bar (new Shared/UI/HudLine; channels, priorities and colours in Config/HudLayout.Lines). Only the most important one shows. Loud ones (RUN!, FREEZE!, Get back to the boat!) are bigger. The plate keeps a readable size on phones.
- One clock name. The top bar always says "Sunrise in" during a night (it was Sunrise in / Boat leaves in / Gates open in / Train leaves in by turns), "Night starts in" or "Join at the portal" in the countdown, and "Pawprint Hollow" in the lobby (was "Waiting...").
- The Ringmaster's warning no longer covers the timer: "Music stopping... 3", "FREEZE! Don't move!" and a short green "GO!" are on the message line.
- Bigger top bar on touch screens (Config/HudLayout.TouchBarMult = 1.3; its words were 13 px tall).
- One button language (Config/UISkin.RailButton): every lobby side button is the same size, purple, with an icon and Fredoka words. Button words are never the pixel font now (Friends was pixel and Settings was not, by button width). Smallest side button is 44 px (was 34).
- Windows fit the screen (Config/HudLayout.Windows): the Doghouse was 640 x 560 on a 388 px tall phone and ran off the top and bottom. Every window is now shrunk to fit and, on small screens, grown to use the space. While a window is open on a phone the side buttons step off screen (they used to draw on top of it).
- The Pet Book is a grid of picture tiles, three across (it was "Collection Book", one pet per row, three pets on a phone screen; now six to nine). Equip / Unequip are "Wear" / "Take off".
- Old Wick talks in the words for your device ("Tap Grab to pick up a pet" on a phone, not "Press E"; Config/Intro.OldWick.Words).
- The phone action button says "Row" at the boat (it said "Open").
- "Jackpot" is "Golden" in the words players see (the gold pet's marker and the alarm line).
- The first-rescue box and the unlock card shrink to fit a phone.
- Studio only: Player attributes StudioNights and StudioCoins (set from the server) skip ahead for testing menus.
- Checked in Studio play: server 32 / client 48 modules, 0 problems; the Lighthouse portal and the Carnival portal each start a night; the guide line, the lock tip and the freeze countdown show on the line; all five windows fit inside the phone screen.

## 2026-12-12: Overhaul batch 2, walk every path (Studio save 177, not published yet)
Every route below was walked by a real body in Studio play (the real monsters, and copies of the dog and monster rigs), not judged by eye.
- Both monsters have "legs". Their rigs were one tall root box standing flat on the floor with HipHeight 0, so they stalled at the foot of every ramp, on door sills and on lips, and only got on by the stuck-jump. At spawn the box is now shortened from below and the humanoid holds it up by the same amount (Config/Lamplighter.Legs = 1.5 before ModelScale): he stands exactly where he did (root centre 2.70 above the floor before and after) and walks ramps and small steps without stopping. Six test routes that failed without legs (5 to 10 s stuck each) all pass with 0.0 to 0.2 s.
- He never jumps on a path now (Config/Lamplighter.Path.CanJump = false) and his paths treat the new "NoGo" label as closed.
- Lighthouse, why he never left the tower properly: Roblox builds no walkable navmesh on a sloped part that sits on the world x = 0 line (tested in open air: a ramp at x = 0 to 3 is ignored, at x = 6 and beyond it is fine). The boat stairs and the top ramp are both centred on x = 0, so the path finder saw no way up or down and cut under the top ramp. Fixed with two PathfindingLinks over those ramps and a no-go volume under the top ramp. He now walks from the lamp room to the shipwreck island and back.
- Lighthouse route redrawn: 23 points (was 21, before that 23 in v163). The old loop crossed the lamp stand on the top floor (the stuck check teleported him past it every lap), clipped the handrail ends of the bottom ramp and walked up the side of the top ramp. Points: 01 (4,14.3,211) 02 (0,14.3,231) 03 (1,14.3,197) 04 (-8.5,14.3,197.3) 05 (-8,30.3,227.5) 06 (-6,30.3,230.4) 07 (7.5,30.3,230.4) 08 (7.5,30.3,207) 09 (7.5,30.3,230.4) 10 (0,30.3,230.4) 11 (0,44.3,203) 12 (7.25,44.3,203.2) 13 (5.75,44.3,221) 14 (5.75,44.3,202.9) 15 (-7.25,44.3,203.2) 16 (-5.75,44.3,221) 17 (-5.75,44.3,202.9) 18 (0,44.3,203) 19 (0,30.3,230.4) 20 (-6,30.3,230.4) 21 (-8,30.3,227.5) 22 (-8,14.3,197) 23 (1,14.3,197). The top floor is a U (east corridor, back, west corridor, back): the lamp stand closes the south side. Start point is still 11.
- Patrol points count as reached at 1.5 studs (Config/Lamplighter.PatrolArrive; it was 3, which cut every corner by 3 studs). A body-width sweep of the new loop shows 0.44 studs as the tightest gap (the desk in the lamp room) and no contact.
- More no-go volumes for his path finder only: on the two handrails of the bottom ramp (it planned a walk along the top of the rail) and on the door jambs of stories 1 to 3 (paths shaved the jamb at 0.2 studs; the doors are on x = 0 too).
- Roaming: he lines up 4 spots round the dog on ground at the dog's own floor height (Config/Lamplighter.Roam.Tries, MaxStep) and tries the next when there is no way to one, last of all the spot the dog stood on. One random try used to land on a wreck wall or the shore edge about one time in six, and he then stood looking around. He only roams toward a dog within 150 studs (Roam.MaxDistance). An Investigate that cannot be reached ends in Search (Config/Lamplighter.InvestigateMax = 45 s as a backstop; LamplighterRules + spec, 34 checks pass); he used to stand still for the rest of the night.
- Lighthouse deck cages: spots L05 to L09 moved from the middle of the 12 stud deck to the tower wall, turned along their wall segment (marker attribute FixedFacing, Config/Cages.FixedFacingAttribute, SnugReach, SnugGap; CageService.lock(item, mapId, marker) keeps the marker's facing and slides the cage to 0.1 studs from the wall). Lane on the rail side is 6.6 studs with real cages; dog and monster bodies walked the full ring both ways with no stop.
- Carnival route redrawn: 18 points (was 12), Config/Lamplighter.Ringmaster.StartPoint = 13. Points 01 (-1500,100) 02 (-1500,60) 03 (-1500,24) 04 (-1522,0) 05 (-1540,-2) 06 (-1602,12) 07 (-1616,-20) 08 (-1612,-44) 09 (-1566,-54) 10 (-1558,-30) 11 (-1538,-15) 12 (-1500,-18) 13 (-1500,-60) 14 (-1464,-62) 15 (-1462,-20) 16 (-1470,32) 17 (-1496,31) 18 (-1500,86). Body-width sweep: nothing within 2.2 studs.
- Carnival squeezes: 37 invisible GapFill colliders close open gaps of 1.9 to 3 studs between props where a dog wedged (generator and cage wagon by K19, lamp post and picnic table, bin and light pole, tent wall and catwalk posts, cannon and drums, caravans and wash poles, ticket booth and station house, and so on). Rays pass through them (CanQuery off). Cage spots K03 K05 K07 K08 K09 K10 K14 K16 K17 K20 moved 1 to 4 studs so each has at least 8.5 studs clear around it; treasure spot F05 moved from between the lamp post and the picnic table to (-1447,51).
- Old markers are kept in ServerStorage.OldSpawns_v163 (Lighthouse_Lamplighter, Lighthouse_Lamplighter_21, Lighthouse_Creature, Carnival_Patrol, Carnival_Creature, Carnival_Relic).
- Checked in Studio play with the final code: server 32 / client 48 modules, 0 problems; the Lighthouse portal and the Carnival portal each start a night. Real Lamplighter: two full loops, all 23 points reached, no pause over 0.7 s, no jump, no teleport; twice he left the tower for a dog on the island, chased it, searched, and walked home with no stall. Real Ringmaster: full 18 point loop in order, the only pauses are the 4 s music freezes. Real dog copies reached all 44 Carnival cage and treasure spots from the train and every Lighthouse cage spot; every live cage lock had standing room in front of it.
- Not a bug: the Pet of the Week (a carnival pet this week) waiting at the Lighthouse. CreatureService puts it in spot 1 of every night on every map on purpose.
- Left for later: treasure spot F10 is inside the fortune booth (reachable only by its east doorway), F02 and R08 need a small hop, the canopy post in the middle of the train ramp needs a Blender move; the widest cage styles (6.4+ studs) on the deck leave a lane the path finder reads as closed on that side, so he goes round the other way; z-fighting and clipping sweep; Old Wick's first line, the following pet at night 2, the dropped StaminaSync event and the Shop preview / kit warnings go to batch 3.

## 2026-12-11: Overhaul batch 1, stop the bleeding (from the v163 playtest review)
Review: https://claude.ai/artifact/RbgyKjGmR9jBEv71NMmuu5
- Caught dogs never wake up inside a cage. A revive skips pet spots that have a cage on them, and a dog that floated into a cage as a ghost is put down in front of the cage door (GhostService.cageOver / stepOutOfCage, Config/Cages.KeepClear). Before, a dog could be locked in a cage until sunrise.
- "RUN!" always goes away. When the monster stepped off a walkway into the sea he was put back on his route without telling anyone, so "RUN!" and the red edge stayed on all night. That branch now goes through setState("Patrol").
- He never sees through a floor. look() checks height too (Config/Lamplighter.Vision.MaxHeight = 9; stories are 14 to 16 studs apart).
- Cages open wherever the camera points. Roblox only takes a prompt hold while the prompt is on screen (InputHoldBegin on a hidden prompt does nothing: tested). The phone Open button and the E key now ask the server (new remote RequestCageHold); the server picks the nearest closed lock in reach and the lock loop still checks distance every frame. The Roblox prompt still works as before when it is on screen.
- Camera pushed into the dog: the dog now fades (Config/Dog.Camera.FadeDistance 6, FadeMost 0.8) so you look past it. Cages still stop the camera (tried without: the camera sits inside the cage and you see only bars).
- "FREEZE!" and "RUN!" no longer sit on top of each other. While he chases, RUN! is the big line and the music state moves to the small chip ("Music off: FREEZE!").
- Results card: two clear buttons, "Next night" and "Go home" (the picked one is green), in place of one toggle that read "Going again!". The countdown says which is coming. Daily goal coins are added to "You earned" with a "Daily goals +N" tag, so the card matches your coin count. Words: "No pets made it home this time.", "Missed the boat/train: You", "0 of 180 coins for a star".
- Rescue words in place of bank words: Book rows say "Rescued x2" / "Rescue one to unlock", the count says "3 / 18 pets rescued", the pop-up says "New in your Book!", daily goals say "Bring home 5 treasures", the toast says "Daily goal done!".
- Cut: the Long Reach perk (it only lengthened the send button, which was switched off in v147). Anyone who bought it gets every coin back the next time they join (Config/Progression.RetiredPerks, reason PerkRefund). Cut the last hiding-barrel code (HideZone checks in LamplighterService and MarkerController, the "Hidden" chip, HideNoticeDistance).
- Kept as it is: bark is still a harmless woof on F (no button on phones). The Sim*/Table* "no handler" warnings and the three Shop preview warnings are still log noise (kit and launch work).
- New helper: tools/sync/sums.py prints length and checksum per script, to prove Studio matches the repo after an install.
- Checked in Studio play: server 32 / client 48 modules, 0 problems; Lighthouse and Carnival portals each start a night; a cage opened with its lock off screen by E (PC) and by the Open button (iPhone 13 layout); a ghost floating inside a closed cage was revived 8 studs outside it and could walk away; a monster dropped in the sea mid-chase went back to Patrol on every screen; same-floor sight still starts a chase; results card shows both buttons.
- Found, not fixed yet (batch 2 and 3): one StaminaSync event is dropped before the client boots; the Pet of the Week (a carnival pet) also appears at the lighthouse; "Bring pets to the train" and "Hold E on the lock" stack in the middle of the screen; the music chip touches the top bar.

## 2026-12-12: v157 playtest fixes: dock collision, crate spots, new shipwreck island, pixel water (published, place v163)
- Dock and ring under the lighthouse: the crab cages and the barrels on the walkway ring are gone (art and colliders). The ring rail that crossed the bridge entrance is opened, the bridge rails now start at the ring's edge and its two posts on the ring are gone. The Basement_Deck, old pier, buoy and tentacle art meshes no longer collide (their fuzzy hulls blocked dogs and lifted cages); their invisible colliders do the work.
- Crate spots: about 20 hand-checked spots per map, each tested with a cage-sized box (nothing inside a rock, wall or prop) and with pathfinding for a dog and the Lamplighter. Carnival K01-K21; lighthouse L01-L16 plus I01-I05 on the island. Basement cages sit toward the inner edge so the walkway stays open. Last night's spots go to the back of the line, so cages move round (CreatureService.shuffledPoints/remember). Old markers kept in ServerStorage.OldSpawns_v157.
- Shipwreck island rebuilt in Blender (tools/blender/make_lighthouse_v158.py): one sand ground mesh (no stacked meshes, so no z-fighting at the edges), bigger and open, a broken hull with walk-through ribs and a stern opening, crates, chest, a friendly pirate skeleton, a ghost campfire, a dead tree, surf rocks and a plank jetty with lanterns on the edge piles (the pole in the middle is gone). Old art in ServerStorage.OldArt_v157.
- Sea stacks re-voxelized at 1-stud voxels to match the rest of the map (were 2-stud parts).
- Pixel water: two see-through pixel ripple textures on the sea that drift slowly in different directions (Config/Water, Pets/WaterController; two textures, one offset write ~15x a second, cheap on phones). Made by tools/make_pixel_water.py.
- Checked in Studio: server 32 / client 48 modules with 0 problems; both portals start a night; spawned cages overlap nothing; a walk round the whole ring, over the bridge, along the jetty, across the island and through the wreck has no stuck spots.

## 2026-12-11: Come back, freeze, friends, coin sinks (4 batches, Studio save v157, not published yet)
- Batch 1, reasons to come back: a Gifts button in the lobby (from night 1) with a 7-day gift ladder (60, 90, 120 + 1 treat, 150, 200 + 2 treats, 250, 400 + 4 treats). One missed day is forgiven ("Old Wick saved your streak!"). The old login coins are folded into it. Pet of the Week: one pet (rotates weekly, Config/Comeback.EventPets) appears in every night with a gold "Pet of the Week" tag, is worth 2x coins, and rescuing it 1 / 3 / 5 times pays 100 coins / 2 treats / its Moonlit version. Treats are a new currency for growing pets. (ComebackService, ComebackController, Config/Comeback, Pets/ComebackRules + spec)
- Batch 2, the Ringmaster plays "when the music stops, freeze!": the carnival music plays 9-15 s (he can't spot anyone new), then "Music stopping... 3 2 1" (the music slows, a click each second; 4 s for rookies), then FREEZE! for 4 s: a red screen edge, the music goes silent, he stops and looks around. After 0.6 s any dog within 80 studs he can see that is still moving is chased (normal fair chase, sprint escapes). Standing still is safe. No light cone for him unless he chases. The safe ring still works. (Config/Lamplighter.Ringmaster.Music, LamplighterService, RingmasterController, AudioController, LightConeController)
- Batch 3, friends: a Friends button in the lobby (replaces the small Invite button) opens a panel with Invite friends, friends in this server, and friends playing in other servers with a Join button (server checks you are friends, then teleports you to their server; in Studio it just says it works in the real game). Pack bonus: +15% coins for each real Roblox friend in your squad, up to +45%, on top of the squad bonus; the results line says "Pack +15%". When a friend joins your server you both get "Your friend X is here!". (PackService, PackController, Config/Extras.Friends)
- Batch 4, pet depth and coin sinks: grow a rescued pet 3 times in the Doghouse Pets tab: Big (250 coins + 1 treat, pet Lv 1), Glowing (900 + 3, Lv 2, sparkles), Mega (2500 + 6, Lv 3). Each stage adds one level of the pet's perk while it follows you (Golden Collar for pets with no perk) and makes the follower bigger. Snacks: Lucky Bone (200 coins, +25% coins next night, up to 3 saved; results say "Lucky Bone!") and Treat Bag (450 coins, 3 treats). Five coin cosmetics in the Wardrobe: Mint Collar 600, Pumpkin Collar 900, Purple Top Hat 1500, Moon Trail 2000, Candy Trail 3000. (GrowService, Config/PetGrow, ProgressionRules.growStage/nextGrow, PetFollowService, DoghouseController)
- Checked in Studio: server and client boot with 0 problems after each batch; nights start from both portals; Ringmaster phases cycle and a moving dog is chased while a still one is not; gift claim, grow, snack and cosmetic buys spend the right coins and treats.

## 2026-12-11: v135 review, Batch 7: Pawprint Hollow (published v148)
- Pet home (add 3): your lobby plot is now your Pawprint Hollow. Every kind of pet you have ever rescued (up to 16, rarest first) lives there and wanders around: it trots to a spot with a little hop, rests, picks another. The sign reads "<name>'s Pawprint Hollow (N pets)". Relics stay on the pedestals. Everyone sees everyone's hollow, so friends can show off.
- How: ShowcaseService lists the pets on the plot (attribute HollowPets); HollowController (new) animates the plots near your camera, all local and anchored (Config/Hollow: MaxPets, Scale, Speed, Pause, ViewDistance).

## 2026-12-11: v135 review, Batch 6: the Ringmaster and the cuts (published v147)
- Carnival monster (add 3): the Ringmaster now hunts the Moonlight Carnival. He is the Lamplighter's brain with his own rig (ServerStorage.Monsters.Ringmaster) and patrol (Map2.MoonlightCarnival.Spawns.Patrol), starting at Patrol_07 far from the train. Same speeds and fair warning, so a sprinting dog always gets away. A red glow at his eyes flares when he spots you, and he rings a bell (Config/Lamplighter.Ringmaster).
- Safe ring: a circle of glowing green voxel blocks 16 studs around the train. He can't see or catch a dog inside it; a chase into the ring becomes a search.
- Cut the send verb (cut 1): R-send is off (Bank.RemoteBankRange 0). Instead the boat/train zone is bigger (BankZoneRadius 8, throws 10), so walking anywhere into the boat brings pets home.
- Cut bark as a mechanic (cut 3): barking still plays its sound but makes no noise he can hear (Dog.Bark.Loudness 0). The bark tips are now "Run! You're faster than he is." and "Walk into the boat to bring pets home." The Decoy role blurb no longer promises a bark lure.
- Outer ring later (cut 5): Combos and Roles unlock at night 15 (were 7 and 9). The Pet Pals card says "Pick which pet follows you".
- Carnival blurb: "Rescue pets from the Ringmaster!"
- Not done: the Sim*/Table* remotes live in the shared kit (no game work there), and the Shop preview Robux buttons are shop/launch work. Both are only log noise.

## 2026-12-11: v135 review, Batch 5: pets and wonder (published v145)
- Your first pet follows you (add 2): the first creature you ever rescue follows you straight away, from night 1, with "<name> is following you!" (ExtrasService.onBanked). The Doghouse Pets tab still opens at night 4 to swap pets.
- Paw trail (add 4): on your first 3 nights, 8 glowing paw prints on the ground lead from your dog toward the guide's next step (the boat, a cage, the bank), with a bright wave running along them. Hidden while seated or a ghost (GuideController).
- Star pet (add 7): with 130 s of the night left, one more loose pet turns gold (a jackpot, x3 coins) and a tall golden sparkle beam rises from it. Everyone in the map gets "A Star Pet appeared! Follow the golden beam!" (Config/Fun.StarMoment, CreatureService.starPet, FxController).
- Badges (add 6): Config/Badges lists First Rescue, Full Moon, Saved a Friend and Pet Collector, and the server awards them (ExtrasService.awardBadge). All ids are 0 for now, so nothing is awarded until each badge is made in the Creator Hub and its id pasted in.

## 2026-12-11: v135 review, Batch 4: art polish (published v144)
- Lamps (F13): the dock, stair and start-dock bulbs are voxel lanterns (glowing glass block in an iron frame with cap, knob and base; builder 80_house `lantern`). The lighthouse beam is a soft shaft: a thin core in three fading segments inside a fainter halo (Beam_<dir>_Core1-3 / Halo1-2).
- Carnival on the horizon (F13): your screen puts Map2.MoonlightCarnival away unless tonight's map is the Carnival (LampController; client only).
- Carnival portal (F11): removed two orphan lobby colliders (Collider_Tree, Collider_PortalPost) left from an old layout right at the carnival arch. Studio only.
- Ferris wheel (F12): the bottom gondola has a collider (Map2.MoonlightCarnival.Colliders.WheelGondolaLow). The coaster station and supports already had colliders. Studio only.
- Sea stacks (F14): deleted 9 exact duplicate parts in Map.Yard.SeaStackArt (they flickered). The jetty and deck "stacked floors" are invisible colliders under the art, so they can't flicker: left alone. Studio only.
- Lighting (change 6): Ambient 86,94,134, OutdoorAmbient 116,126,170, Exposure 0.3, grade Brightness 0.05 (builder 85_lighting), so phones in daylight can read the sea and rooms.
- One clock (change 4): for the last minute the top bar itself reads "Boat leaves in 0:47" in red; the big line under it says "Get back to the boat!" (or green "On the boat!") with no second timer.

## 2026-12-11: v135 review, Batch 3: monster feel (published v142)
- Caught beat (F8): your screen flashes soft white and "Caught!" pops in with "You'll be back in a moment" (solo) or "A friend can carry you home" (squad), and his lantern flashes. "He's searching..." and the red edge hide while you are a ghost (GhostController, ExpeditionController).
- Chase edge (F9): the thick red wash is now a thin pulsing red edge plus the "RUN!" word. His spotting flare is softer (Brightness 4, Range 28).
- Start spot (F10): he starts each night on the top story (Config/Lamplighter.StartPoint = Patrol_11), far from the dock stairs, so you see him coming.
- Chase lunge (change 5): the first 2 s of a chase he moves at 19 (Config/Lamplighter.ChaseBurst), then his normal 17.5. A walking dog (16) gets closer, a sprinting dog (24) gets away.
- Camera (F7): indoors (a solid ceiling within 16 studs) the camera comes in to 9 studs, so it stays in the room; outside it goes back to normal. The camera also stops in front of cages, never inside their bars (Config/Dog.Camera.IndoorDistance / CeilingCheck, CameraController).

## 2026-12-11: v135 review, Batch 2: the first night feels like a win (published v141)
- Row prompt: it hung on the wheel at the stern, behind a dog walking aboard, and a prompt only shows while its spot is on screen, so it never showed until you sat down. It now hangs over the middle of the boat (Hull.RowSpot attachment, builder 80_house, reach 22). SkinController draws prompts on attachments.
- Guide: on the start dock, until you have rowed tonight, it says "Get in the boat!" and points at the Row prompt (then "Hold G to row" / "Tap and hold Row"). Seated at the start dock it says "WASD to row" instead of "hop out" (the free pup is ~130 studs away).
- Free first star: while any dog in the squad has finished fewer than Config/Onboarding.Rookie.FreeStarNights (2) nights, rescuing anything earns star 1 (ProgressionRules.nightStars; RunFreeStar attribute; the goal bar agrees).
- Squad size: the star goals scale 1 / 1.35 / 1.7 / 2.2 for 1-4+ dogs (Config/Progression.SquadScale, RunSquad attribute). Solo goals are unchanged.
- Next night: starts on for every dog that played, starred or not (Config/Expedition.Week.AutoNextNight). Only a starred night moves the Moon Week on.
- Words: results say "You got a star!" / "Sunrise! Almost a star." and "Night 1 of 5: 25 of 120 for a star" (no pool, no quota); "Find more pets", "Bring pets to the train"; FIRST RESCUE says "<pet> is safe! Added to your Book" then "+25 coins at sunrise"; the carry chip says "Bring me home!" for pets (relics keep coins). Perk, role, tip and Doghouse wording too.
- Spec: ProgressionRules.spec 110 checks pass.

## 2026-12-11: v135 review, Batch 1: phone screen pass (published v138)
- Phone thumbstick: the voxel skin no longer paints Roblox's own screens (TouchGui, chat, freecam). The big panel over the thumbstick is gone (VoxelUI ROBLOX_GUIS).
- One left rail: new Pets/HudLayoutController (numbers in Config/HudLayout). On phones and short screens the Week chip, Book, Doghouse, Push Luck, Role, Invite and Settings buttons stack down the left edge under the run bar, shrink to fit and wrap to a second column before the thumbstick. Big screens are untouched.
- Right rail: the carry chip and combo chip sit under the coin chip on phones, clear of Sprint and Grab.
- One line in the middle: the tip and the guide line share one slot under the run bar; the guide line hides while a tip or a button prompt is showing.
- Sprint/Grab/Toss: the icon no longer sits in the middle of the word ("Sp-icon-nt"); the word moves right of the icon (VoxelUI, buttons whose words are on a child Label).
- Onboarding pulse reuses the button's UIScale (a second UIScale is ignored by Roblox).
- Kept: Roblox's Jump button (jumping hops you out of the boat and heavy pets lower it). F17 (tiny label by Book) not found as UI; likely a far-off world prop.

## 2026-12-11: light cone, friend rescue, Moon Week (branch claude/lamplighter-cone, on top of the simplify pass)
- Stay out of his light: Pets/LightConeController draws the Lamplighter's real vision (Config/Lamplighter.Vision) as a lantern beam from his lamp onto the floor, cut off by walls, with a SpotLight and dust motes. Yellow on patrol, red-orange in a chase, faint during his calm start (Workspace LamplighterSafeUntil). Tuning in Config/Lamplighter.Cone.
- Hide barrels removed: Workspace.Map.HideSpots moved to ServerStorage.RemovedHideSpots (no HideZones left, so the hide code is idle). Run away instead.
- Friend rescue: in a squad a caught dog leaves a glowing spirit (GhostService.makeSpirit). Any dog carries or tosses it to the boat; ExpeditionService.bankItem revives the friend on the boat and pays the rescuer Config/Expedition.Rescue.RescueCoins. Solo auto-revive and paid Revive are unchanged.
- Moon Week: the star streak is shown as Night 1-5 of a week (Config/Expedition.Week). Chain bonus 0/10/20/35 per dog on starred nights, the Full Moon (night 5) has 2 gold jackpot pets and +150. WeekController shows the chip and banners; results show the night, the bonus and what the next night pays. After a starred night, Next night starts on (tap to stay in the lobby).

## Built for the core kid (2026-12-11)
Core player is pet-loving kids 7 to 12 on phones (Charlie's pick; Tizzy RBLX "rule of one", project files paranormal-pets/research/core-player.md).
- One new thing per night: Pet Book (1), Doghouse (2), Shop (3), Pet Pals (4), Daily Jobs (5), Wardrobe (6), Combos (7), Rare Nights (8), Push Your Luck + Roles (9). Roles are hidden in the Pets tab until night 9. Config/Onboarding.Unlocks.
- Phones have 3 buttons: Action, Toss, Sprint. Action (DogHUD.Grab) says Send near the boat, Open at a cage lock (hold it), Drop, or Grab. The separate Send and Hold buttons and the phone Bark button are gone (Bark stays on F / gamepad X).
- Goal at a glance: a bar under the run bar fills toward the next star with "Rescue pets to the boat!" (the train on the carnival); the run bar shows stars instead of coin maths; "Dawn in" is now "Sunrise in".
- Words: spooks and creatures are now "pets" everywhere players read (Old Wick, loading tips, guide, results, jobs, Pet Book); FIRST CATCH! is FIRST RESCUE!.
- Install: code only (no new Remotes, no builders). check.py: same results as v123 (its pre-existing type errors are unchanged; tests, boot and builders pass).
## Lots more pets + cool cages (2026-12-11, pets pass)
- 14 new Blender voxel pets (tools/blender/make_pets.py): lighthouse Jelly Kitty, Lantern Duckling, Hermit Hamster (Common), Fog Fox, Moon Seal (Rare), Anchor Turtle (Epic), Kraken Kitten (Legendary); carnival Balloon Pup, Popcorn Hamster, Cotton Candy Lamb (Common), Clown Poodle, Ticket Bat (Rare), Carousel Pony (Epic), Starmane Cub (Legendary). New rarity: Legendary (orange #FF9F1C).
- Each map has its own pets (Config/Creatures.Maps; Sheet Pup, Moth Bunny and Pumpkin Hound live on both). Odds per map: about 66% Common, 24% Rare, 8% Epic, 2% Legendary.
- Rare variants of every pet but the GL1TCH Kitten: Moonlit (icy blue with floating sparkles, 1 in 12ish, worth 2x) and Rainbow (rainbow bands + rainbow sparkles, 1 in 50, worth 4x). A picked pet may roll into its variant (Config/Creatures.Variants, Pets/RosterRules.rollVariant). A variant always rings the grab alarm, is a little louder to carry, unlocks its own Form, and shows as a bonus page in the Book (milestones and "x / 18" count normal pets only). Hidden in the Book and Pets list until found.
- Cages by rarity (tools/blender/make_cages.py, Config/Cages.Styles): Common = wooden fish crate at the lighthouse / circus wagon at the carnival, Rare = the iron vault cage, Epic = glowing moonstone crystal cage, Legendary = golden birdcage with a dome and gems. Moonlit pets get at least a crystal cage, Rainbow pets a golden one. Legendary lock 10 s. Missing templates fall back to the iron cage.
- Every pet animates (Config/Anim entries; variants move like their pet). The F2 admin skin list scrolls.
- Portraits for the 48 new pets: games/paranormal-pets/art/ui/pp_pets2.png (Config/UISkin.Ids.pets2 = 0 until uploaded; until then those cards show no picture).
- Install: see PETS_INSTALL.md (import pets_all.glb as ServerStorage.PetArt + run tools/blender/pets_template.lua; import cages_all.glb as ServerStorage.CageArtStyles + run tools/blender/cages_template.lua; upload pp_pets2.png). No new Remotes, no builders.

## Tense extraction + fast first night (2026-12-11, v123)
- Rare-grab alarm: the first grab of a Rare/Epic spook (or the gold jackpot) each night shows "RUN!" with who grabbed what, rings a bell (Audio.Sfx.Alarm, PSE "Bell Rings 2") and pulses the red edges twice (one soft fade with Reduce Flashing). The Lamplighter hears a noise there (Rare 45, Epic 80 studs, half on rookie nights). Sheet Pups stay quiet. Config/Expedition.Alarm.
- The boat leaves at dawn: in the last RushSeconds (60 s) a ship horn blows, "The boat leaves at dawn!" pops up, a big "Boat leaves 0:59" counts down (green "On the boat!" once aboard), a glowing line runs from your dog to the boat and a "Boat 42m" tag floats over it (Train on the carnival). At dawn a dog on the boat is Home (+15 coins, Config/Expedition.Escape); a dog still out loses only what is in its mouth (back in its cage). Results list who made it, who was left behind and what went back. New Pets/EscapeController.
- First night for a brand-new dog (Config/Onboarding.Rookie): spawns 36 studs in front of the lighthouse portal facing it, Old Wick waits on that walk; if it leads the night the boat is moored at the lighthouse dock and dogs arrive there (no rowing on night 1), a free glowing uncaged Sheet Pup waits on the dock, and the countdown is 2 s. The jackpot note waits until after the rookie nights. Rookie nights give a 3 s catch warning (Config/Lamplighter.RookieCatchWarning).
- Countdown only waits for dogs near the portal (Config/Expedition.PortalWaitRadius 60), and shortens if they walk off or go in.
- Phones: a big fixed "Hold" button for cage locks; Toss only shows while carrying; Grab/Sprint/Bark hide while a ghost; Next night button 300x64; results text shrinks to fit.
- Install: code only (no new Remotes, no builders). Published v123.

## Spook cages + glitch playtest fixes (2026-12-11)
- Spooks start the night locked in voxel cages (Blender: tools/blender/make_cage.py -> art/glb/cage.glb; Studio template: tools/blender/cage_template.lua -> ReplicatedStorage.Models.Cage). Hold E (gamepad R1, phone: hold the lock plate) on the padlock to crack it: 4/6/9/12 s by rarity, progress stays if you let go, a second dog adds 75% speed. Every 0.7 s the lock clicks (a noise the Lamplighter hears, 14-30 studs by rarity), each quarter a tumbler clunks louder, and the padlock popping off is the loudest. The door swings open, the padlock falls off and the spook hops out in front, ready to grab. Relics and the GL1TCH Kitten are not caged. New: Config/Cages, Pets/CageRules (+ spec), CageService, CageController; tips "Hold E on the lock" and "Shh! He can hear the lock"; Audio slots CageClick/CageClunk/CageOpen (empty = silent).
- Spooks are real size: Config/Creatures.Scale (Sheet Pup 2.0, Moth Bunny 1.5, Pumpkin Hound 1.7, GL1TCH Kitten 1.7: about 60% of the dog's height). A big spook is bitten at most 1.1 studs above its feet (Config/Carry.Dangle.MaxHangHeight) so it hangs clear of the floor. Grab reach 6 -> 7.5 (your screen offers it within 6).
- UI fixes from the playtest: "RUN!" red edges no longer turn into solid purple panels (skin opt-out); the hint line hides while the Lamplighter alert shows; FIRST CATCH is one title + one line and holds toasts, the guide line and hints until it ends; toasts moved to the right side; toast accent no longer shows as a blank icon square; unlock cards sit below the top bar; Old Wick's bubble draws on top and the guide line waits while he talks; "Press E to grab" only within reach; no grab hint while knocked down; boat: "WASD to row" / "Space to hop out" instead of "Find more loot"; results say "Pool" (or "Streak night N" once a streak is going) instead of a wrong "Night 1".
- Lamplighter fairness: a revived dog is invisible to him for 6 s (Config/Lamplighter.ReviveGrace) and he drops the chase; his stuck-lunge catch now needs the same 1.2 s warning as a normal catch and a closer 6 studs; the red "!" stays over him for the whole chase.
- Camera: the wall clip now counts every solid part of Map and Map2 (lobby, lighthouse, stairs, sea props, barrels, carnival), skipping triggers, so it stops going inside pillars, statues, stairs and barrels.
- Install: code (no new Remotes), import art/glb/cage.glb as ServerStorage.CageArt, run tools/blender/cage_template.lua. No builder re-run. Published v119.
- Round 2 (after the v119 playtest): an empty cage left behind when its spook is gone is removed; only items a dog has carried can bank by landing at the boat (a caged or untouched spook never banks itself); a freed jackpot waits 3 s before it runs (Config/Cages.FreedCalm) and hops out more gently; lock clicks a bit quieter and slower (11-26 studs, every 0.9 s); a dog revived within 35 studs of him wakes at the nearest loot spot at least 35 studs away (Config/Lamplighter.ReviveDistance); the Unlock prompt hides while you are knocked down; "WASD to row" shows once; Studio price label "Free"; no infinite-yield warning in the lobby.
## Story + intro cutscene (2026-12-11)
- Story script for the first two maps (project files: paranormal-pets/story/story-script.md): dogs can see ghosts, the Lamplighter steals little spooks to light his lamp, the dogs of Pawprint Hollow steal them back; the Ringmaster copies him at the carnival.
- New Pets/IntroController + Config/Intro: a 15 s first-join cutscene as the loading cover lifts (only while Pets.Runs is 0, once per visit). Shots: push in on the lighthouse lamp ("Dogs can see ghosts."), a voxel panel where the Lamplighter's lantern takes a Sheet Pup ("The Lamplighter steals them."), a close-up of your dog ("Tonight, we steal them back."), then over the boat with the logo ("Don't get caught."). Letterbox bars, Skip button from the first frame, movement and other screens off while it plays.
- LoadingController.setFirstRevealHook lets the intro take the camera under the first cover. CameraController's wall clip skips a Scriptable camera.
- Old Wick (Pets/OldWickController, Config/Intro.OldWick): a see-through teal ghost copy of the dog by the LobbySpawn in Pawprint Hollow. Walk close and a speech bubble gives "how to play" lines in order for dogs with fewer than 3 nights, then shuffled tips. Charlie picked: the dogs rescue the spooks (cutscene line "Tonight, we rescue them."). Loading tips reworded to match.
- Install: code only (no new Remotes, no builders).
## New players hooked fast (2026-12-11, TizzyRBLX12's advice)
- Rule of one: side systems hide until you have finished enough nights (Config/Onboarding.Unlocks, Pets/OnboardingRules). Night 1 is only grab, carry, bank. After 1 night: Doghouse (Upgrades), Shop tab, Pet Book. After 2: Today tab (daily jobs, login streak, weekly) and the combo chip. After 3: Pets tab, Role button, rare nights. After 4: Push Your Luck, Wardrobe. Locked systems still pay coins quietly but show no pop-ups ("Contract done", "Day 2 streak", "Weekly goal", "Book 25%", "New Form").
- Unlock cards: when a night opens something, a "NEW" voxel card shows back in the lobby and the matching button pulses (Pets/OnboardingController).
- Just-in-time tips (first 3 nights, once per session, words per device): first heavy item, first time he chases you, first time you're caught.
- First catch ever: gold glow, the item's portrait, "FIRST CATCH!", coins, confetti (no glow/confetti with Reduce Flashing), camera punch; calls JuiceController.coinBurst if that controller exists.
- Phones: a big gold Send button above Grab when you can send loot to the boat; lobby buttons (Doghouse, Invite, Push Your Luck, Role) stack down the left edge 25% bigger, clear of the thumbstick; guide words say "Tap Grab" / "Tap and hold Row" on phones and RB/Y on gamepads.
- NEW_PLAYER_TEST.md: the fresh-account / outside-tester checklist.
- Install: code only (no new remotes, no builder re-run).

## Fun pass: sounds, juice, fair danger, pay, jackpot, co-op catch (2026-12-11)
- Config/Fun holds every new number.
- Jackpot: one creature a night is gold (glow + gold outline + "Jackpot Moth Bunny" tag) and runs away from dogs within 16 studs at speed 19 (sprint to catch it; it stays within 40 studs of its spot and never runs off a ledge). Banked it pays x3 and says "Jackpot banked!". A "A gold jackpot pet is loose!" note at the start of each night.
- Co-op: catching a friend's throw in mid-air gives both dogs +15 coins (max 6 a night each, only during a night).
- Pay: +25/+50/+100 coins per dog for star 1/2/3, and your first 3 nights pay x1.5 (a perk after night 1).
- Juice (new Pets/JuiceController): every bank bursts voxel coins that fly to the pool on the top bar, the pool punches and the camera shakes a little; a small bump on grab. Reduce Flashing turns the shake and coins off. JuiceController.coinBurst(count) for other code.
- Danger: a yellow "?" over the Lamplighter while he checks a noise or searches, a big red "!" for 1.6 s when he spots someone. Hiding barrels: a voxel barrel on its side (tools/blender/make_hide_barrel.py); a dog inside is invisible to him unless he is within 6 studs; a "Hidden" chip shows while you are inside. LamplighterService now finds HideZone parts anywhere under Workspace.Map (barrels go in Workspace.Map.HideSpots, placed by tools/blender/hide_spots_template.lua).
- Sounds: new Config/Audio slots Spotted, Huh, Jackpot, Squeak and the LanternHum loop; the Lamplighter's 3D footsteps (faster in a chase) and hum are wired. All ids are still empty until picked.
- Install: run build_remotes (no new remotes, safe), import art/glb/hide_barrel.glb as ServerStorage.HideBarrelArt, fill SPOTS in hide_spots_template.lua and run it. No builder re-run.

## Declaudify pass: quieter markers, shorter words (2026-12-11)
- World: no more always-on "Bank Here" / "Bank on the Train" signs; a bobbing voxel coin shows over the boat or train only while you carry something. No "Name (Weight)" label over every loot item; the one you would grab shows its name in its rarity colour. The "Hop!" arrow over the boat is gone.
- Guide (first 3 nights): a small voxel paw with "42m" instead of a glowing ball with "42 studs"; hidden when you are there or carrying. Lines are 2-4 words, no exclamation marks, and the carnival says "train", not "boat".
- New carry chip at the bottom of the screen: portrait, name and value of what is in your mouth (Pets/MarkerController).
- Portal chip: one line ("0:14   2/4") instead of four; hidden when nobody is in. Carnival sign: "Moonlight Carnival" or "3/6 Stars".
- Words: boat prompt "Row / Boat", "Press R to send" on both maps, "Quota met!", "RUN!", "Dawn is coming!", book cards "Banked x3" / "Bank one to unlock". Hints after night 3 are gone (prompts already say it). Lobby signs Title Case without "(H)": Doghouse, Wardrobe, Pet Book, The Lighthouse. Relics: Squeaky Toy, Old Sneaker.
- Install: run tools/declaudify_world.lua in the command bar (Edit mode) to fix the saved signs/labels in place; no builder re-run. Builders 60/75/80 and the Blender templates match for future runs.

## Voxel UI fixes from the v108 playtest (2026-12-11)
- The skin now switches every skinned gui to sibling z-order (code-made ScreenGuis default to Global, so the panel texture covered the tabs, buttons and cards inside the Doghouse, Book and Settings). Windows also draw above the HUD and hint lines (DisplayOrder 15).
- Button text: the pixel font only when each letter gets about 12 px, else Fredoka; bigger minimum text size. Labels switch to the pixel font from size 30 (the run timer keeps Fredoka).
- Doghouse: close button inside the panel, each tab opens scrolled to the top, bottom-left buttons 200x52 ("Invite"), coin chip number centred and bigger.
- Book: creature portraits on the cards (dark with a lock until unlocked), readable GL1TCH Kitten name. Results: unearned stars visible, stars above the panel, Next night button and teaser inside the panel. Top bar: "Pool 40 / 120   1/3 stars" instead of [*--]. Guide marker says "1 stud". The row hint no longer doubles the first-night guide line. The Studio admin bar keeps its plain look.

## Voxel UI overhaul: every screen in the game's own voxel style (2026-12-09)
- New voxel UI kit rendered in Blender (tools/blender/make_ui_slices.py, make_ui_icons.py, make_ui_portraits.py, make_ui_logo.py, pack_ui.py; images in games/paranormal-pets/art/ui): stone panel frame with teal/purple gems, cards, chips, 8 button colours with a chunky lip, bar groove + fill, gold title plate, a tiled night texture, 22 pixel-voxel icons, 10 portraits (dog, 4 creatures, 4 relics, the Lamplighter) from the game's own .blend files, a voxel "Paranormal Pets" logo and a lobby-at-night loading backdrop.
- Config/UISkin holds the image ids (0 = not uploaded yet, old look stays) and the slice/icon data. Shared/UI/VoxelUI draws it; new Pets/SkinController skins every ScreenGui, BillboardGui and SurfaceGui (also ones built later) and draws ProximityPrompts as voxel plates with a key cap and hold bar.
- Titles and buttons use the pixel font (PressStart2P / Arcade); small text stays Fredoka.
- Doghouse: title plate, red close button, voxel tabs, stats chip with coin/star/moon icons, icons on perks, maps, contracts, weekly goal, roles, wardrobe and shop rows, creature portraits on the Pets tab and on Book cards (dark silhouette + lock when not found yet), coin icon on Buy buttons, coin counter chip. Results: three big stars over the panel. Loading screen: backdrop, logo, stone panel with a ghost and the bar. Party signs get a stone plate.
- Check stubs gained Rect (kit/tests/stubs, kit/tools/check.py).
- Install: upload the 19 images in games/paranormal-pets/art/ui, paste the ids into Config/UISkin. No builder re-run needed.

## Rookie nights + guide line (2026-12-09)
- Anyone with fewer than 3 finished nights gets calm nights: no rare event (no Blood Moon) and the Lamplighter stays blind for 50 s (Config/Lamplighter.RookieSafeSeconds) instead of 20 s.
- The first-night guide puts its words on a HUD line (not behind the top bar) and the marker shows the distance; after banking it points at more loot instead of the boat.

## Squad signs + full squads (2026-12-09)
- PartyController: a sign over each lobby portal shows the map, "Squad 2/4", the countdown ("Night starts in 0:14, walk in to join!"), the dogs' names, a lock line for maps that need stars, and "The squad chose the other map" on the other portal.
- LobbyService enforces Expedition.MaxSquadSize (4): a full squad pushes you back with a message.

## Core loop round: guide, combo, pets, roles, next night (2026-12-09)
- First grab faster: GuideController shows a glowing marker with the distance for your first 3 nights (portal, boat, nearest creature, bring it back).
- Combo: banking again within 45 s with no chase in between pays +10% more each time, up to x1.5 (Config/Extras.Combo); a chase resets it; "Combo xN" chip on the HUD.
- Pets: bank a creature to unlock it as a pet (the Doghouse Pets tab). It trots behind you (PetFollowService) and adds perk levels equal to its pet level (1-5, from the Book count: 1, 3, 8, 15, 30 banked). Sheet Pup = Fast Paws, Moth Bunny = Sneaky Paws, Pumpkin Hound = Strong Jaw, GL1TCH Kitten = Golden Collar.
- Squad roles (Carrier, Scout, Decoy) chosen in the lobby (button or Doghouse): +2 levels of Strong Jaw / Sneaky Paws / Fast Paws; Scout sees the Lamplighter through walls; Decoy's bark is twice as loud.
- Two new multi-tier perks: Long Reach (R range +2.5 studs per level) and Quick Revive (lone-dog revive 1.5 s sooner per level); shop levels cap at the perk's max, pets and roles add up to 4 more.
- Results screen: "Next night!" button (goes straight back in when the results end) and a teaser of what you are closest to (a book reward or the next perk).
- New remotes RequestPet, RequestRole, RequestNextNight (run build_remotes). New save keys Pet, Role.

## Loading screen + UI cleanup (2026-12-09)
- LoadingController: a purple/teal cover screen with a progress bar and tips at the start and on every portal trip; it preloads the lobby / lighthouse meshes, lights and sounds so nothing pops in, then fades out.
- Coin counter chip on the HUD; boat hint above the G prompt; Doghouse perk text bigger and Buy buttons say how many coins you are short.
- Needs Workspace.StreamingEnabled = false in Studio (if it is on, lights and meshes stream in late).

## Fair nights + first minutes (2026-12-09, from the v80 playtest)
- Lamplighter: cannot see anyone for the first 20 s of a night (Config SafeSeconds); a catch needs 1.2 s of chase first (CatchWarning, so the red lantern is a real warning, a dog next to him starts a chase instead of an instant catch); his lunge ignores dogs on another floor; chase speed 19 -> 17.5. Spec updated.
- A lone dog that is caught floats for 10 s then is back on its paws (the night no longer ends on the first catch); with friends the night still ends when everyone is caught.
- A lone dog's countdown is 5 s instead of 20 s.
- GL1TCH Kitten now appears in 25% of nights (was every night).
- Lobby spawn faces the plaza/portal; the camera swings behind the dog when you go through the portal or come home.
- Old kit screens (HUD chairs/income, Shop, Inventory, Daily rewards, Codes, Tutorial) are switched off at runtime.
- Boat hint line at the start of a night (walk on, hold G, W/S row, A/D turn, Space hop off). Doghouse book tab shows cards.

## UI overhaul: spooky-but-fun theme (2026-12-09)
- One look for every screen: spooky purple panels (2A1B47), teal glow borders, near-square pixel corners, Fredoka with ink strokes, gold/orange accents. Builders 40_dog_hud, 45_run_hud, 55_forms_ui, 56_settings_ui restyled (re-run them); the Doghouse and the lobby buttons use the same look.
- The Doghouse is now tabbed (Upgrades, Today, Book, Wardrobe, Shop) instead of one long scroll, with the coins, stars and nights-in-a-row header always visible.

## Lobby v2: large spooky pet cemetery (2026-12-09, replaces the shelter)
- 75_lobby now builds the gameplay layer of a big cemetery island (radius 120): spawn gate (south), plaza with a ghost-dog statue, Doghouse crypt and Wardrobe crypt, collection book obelisk, the portal gate (north) with party pads, 8 fenced show-off plots (Map.Lobby.Plots.Plot_1..8, Pedestal_1..6, NameSign). The Blender voxel art (art\blender\lobby.blend on the PC) goes over it.
- New ShowcaseService: each dog gets a plot; its banked creatures and relics (collection book) stand on the pedestals, with the name on the sign.

## Lobby: haunted pet shelter (2026-12-09)
- Builder 75_lobby now builds a brick shelter on the lobby island: front door, kennel row, party rug with benches, Doghouse counter ("THE DOGHOUSE (H)"), portrait wall ("COLLECTION BOOK (H)") and the spooky portal arch on the back wall (PortalTrigger kept). Stepped voxel roof, glowing windows, yard lamps and gravestones.

## Replay round: rare nights, book, push luck, friends, cosmetics, weekly (2026-12-09)
- Config/Extras + ExtrasService. Rare nights (Blood Moon 12%, Fog Night 10%, Golden Night 6%): payout bonus, Blood Moon makes the Lamplighter 15% faster; banner + tint/fog on the client.
- Push your luck: a lobby toggle; if most dogs going in vote yes, quota +2 streak levels and payout x1.25 on top of the streak bonus.
- Friend bonus: +10% payout per extra dog in the squad (max +30%).
- Collection book: every creature/relic banked is a page (Pets.Book); rewards at 25%, 50%, 100% (100% also gives the Collector Collar). Shown in the Doghouse.
- Weekly goal (rotates: 3 Golden Bones, 25 relics, 5 nights): 500 coins + the free Weekly Medal collar.
- Cosmetics: collars, hats, trails worn on the dog (Pets.Owned/Wear); 6 sold for Robux (Products Kind "Cosmetic", Id = 0 placeholders), 2 earned. Wardrobe in the Doghouse.
- Results screen line shortened ("Night 2: pool 0 (need 224)") plus tags for event, push and squad bonus.
- New remotes: RequestPushLuck, RequestEquip (run build_remotes). New save keys: Book, BookClaimed, Owned, Wear, Weekly.

## Party, nights streak, daily contracts, shop (2026-12-09)
- Party lobby: the portal only admits players while the night is in Lobby/Countdown; the gather window is 20 s (Expedition.CountdownSeconds). Lobby has an "Invite friends" button (SocialService).
- Nights streak: each cleared night (1+ stars) raises the next quota (+12%/night, max 8) and payout (+10%/night, max 5). A failed night resets only the streak (Pets.Streak, BestStreak); stars, perks and coins stay.
- Daily contracts: 3 of 7 per day (Config/Progression Daily) plus a login streak bonus (40 coins x up to 7 days). Shown in the Doghouse "Today" section.
- Monetization (placeholder ids, Id = 0 is free in Studio and "Soon" live): Revive (R$25, button shows while you are a ghost in a running night, brings you back and gives the Lamplighter a short grace), 2x Coins 30 min (R$49), 3 Forms for sale (99/149/249), VIP pass (+25% payout, R$299). Server grants live in ProgressionService / ExpeditionService.
- Closets removed from the lighthouse (builder 80_house).
- Save template: Pets gains Streak, BestStreak, BoostUntil, Daily. No new remotes.

## Doghouse fixes (2026-12-09, from the v69 playtest)
- Doghouse button moved to the bottom-left (it was hidden under the Studio admin list); the panel header (coins, stars) now refreshes while it is open.
- In the lobby the top bar shows the quota instead of the last run's pool.
- Lamplighter stuck mid-chase (3 s without moving): within 9 studs of the dog he lunges and catches it, otherwise he gives up and searches, so a chase never freezes.

## Core loop: quota stars + the Doghouse (2026-12-09, Charlie's pick A+B)
- Config/Progression + Pets/ProgressionRules (spec'd) + ProgressionService. Every map has a coin quota (Lighthouse 200): the squad pool reaching 1x / 1.5x / 2x earns 1 / 2 / 3 stars; your best stars per map are saved (Pets.Stars). Total stars gate the next maps (Graveyard 6, Mill 15; both marked "coming soon" in the Doghouse).
- The run bar shows "Pool X / next target [stars]"; the results screen shows the stars earned.
- Doghouse (lobby, key H or the button): spend coins on 4 permanent perks, 5 levels each: Strong Jaw (less slowdown from heavy loot), Sneaky Paws (less noise), Fast Paws (+2% speed per level), Golden Collar (+5% coins per level). Saved in Pets.Perks; the server checks everything (RequestBuyPerk). The server and the client both apply the speed perks.
- Save template: Pets gains Stars and Perks (Reconcile fills older saves). New remote RequestBuyPerk: run build_remotes.
- Boat bumper 14.8 (bow stops about 1 stud short).

## Rowboat (2026-12-09)
- The boat is now a small rowing boat: hull 8 x 18 (was 12 x 26) with a pointed bow, low rails, two benches, oars in oarlocks, a lantern post at the bow, a small stern lantern and the tiller (Wheel) at the stern. The helm seat sits on the rear bench. Berth x 14 -> 12 so the gap to the dock stays 1 stud.
- Bank disc 10 studs across (BankZoneRadius 5, ThrownBankRadius 8), bow bumper 14.2, bumper rays at +-3.
- Needs the boat art regenerated in Blender (voxel style) after 80_house runs.

## Story 2 light leak (2026-12-09)
- The lantern Bulb light had no shadows and range 50, so it shone through the floors and washed out story 2. Now range 18 with shadows; the Lamplighter's lantern light is range 18, brightness 1.4, with shadows.

## Lamp on solid floor, take 2 (2026-12-09)
- Floor under the lamp only starts 10 studs south of the tower center, so LAMP_Z is 12, the pedestal is 3.6 wide and the cage 4.6 wide (fits inside the glass).

## Lamp fully on the floor, dimmer hanging lamps (2026-12-09, from the v60 playtest)
- LAMP_Z 10 -> 11.2 so the pedestal's north edge no longer overhangs the ramp opening. Hanging lamps dimmer (0.28, range 20) because story 2 washed out.

## Furniture layout and lamp position (2026-12-09)
- Props moved so they make sense: story 1 = entrance hall (chest, crate by the door), living area east (rug, table, two chairs), kitchen on the south wall (stove between the windows, a bookshelf each side), supplies NE; story 2 = bunk bed on the east wall with a rug, desk and chair under a painting by the door wall, barrels by the door, telescope at the west window, nothing over the Ramp1 gap or under Ramp2; story 3 = desk and coil moved clear of the ramp opening.
- The lamp (LAMP_Z 6 -> 10) and its pedestal now stand on solid floor south of the longer Ramp2 opening (it was floating over the opening). Opening ends 7.8 from the foot.
- Lantern room less yellow: glass transparency 0.9, beams 0.86, bulb light 1.1/range 50.
- Route points adjusted around the new furniture.

## Ramp rails only on Ramp1 (2026-12-09, from the v54 lap)
- Solid ramp rails made him jump and stall where Ramp2's ends meet his route (lantern room entrance and the story 2 foot). Only Ramp1 keeps solid rails now.

## Animation fixes (2026-12-09, from the v53 playtest)
- AnimController removes Roblox's default R15 Animate script and Humanoid Animator on each screen so the dog's leg, tail, neck and jaw poses show.
- The Lamplighter's lantern and glow core counter-rotate so the lantern stays upright when his arm goes up.
- Story 3 route points 13/14 moved to z 11 (they sat on the edge of the longer ramp hole and he fell in). Ramp side rails now collide so nobody slips off the ramp sides into the gap (he ended up under Ramp1).

## Ramp2 foot flush (2026-12-09)
- Ramp2 is sunk 0.3 so its foot is flush with the story 2 floor (a 0.28 lip stopped the Lamplighter); route points at the ramp foot moved to z 16.

## Ramp headroom and longer flare (2026-12-09, from the v51 playtest)
- The story 3 floor hole over Ramp2 is longer (starts 6 studs from the ramp's foot instead of 11.5) so the Lamplighter's tall hat clears the slab on the way up and down (clearance was 7.3 studs at the old hole edge).
- The lantern flare stays red for 0.7 s, then fades over 1.2 s (it was only visible for about 0.25 s).

## Animation controller (2026-12-09)
- New client AnimController + Config/Anim: code-driven animation via Motor6D.Transform on each screen. Dog: diagonal leg swing, tail wag (faster running), head bob, jaw dip on grab (works on the current rig). Creatures: bob, wiggle, Moth Bunny hop, struggle when carried, spin when thrown (needs Motor6Ds named after each Art_ part with Part0 = Root). Lamplighter: walk swing, lantern arm raise + head tilt when he spots a dog, lantern sweep when searching (needs Motor6Ds Art_ArmR, Art_ArmL, Art_LegR, Art_LegL, Art_Head, Art_Torso). Models without the joints just stay still.

## Satisfying throws and polish (2026-12-09)
- Throws collect on hit: in Auto bank mode a flying or loose item that touches the boat's bank area (Config/Expedition.Bank.ThrownBankRadius 9, VerticalReach 12) banks at once, so it can't bounce away. Gold sparkle burst over the boat when anything banks.
- New R key (gamepad Y): from up to 10 studs past the boat's bank disc (Bank.RemoteBankRange) it sends your mouthful straight to the boat. A "R: send it to the boat" hint shows when you are in range. Remote `RequestBank`, server re-checks run state, range and your mouth.
- Loot sparkle on every loose creature and relic; Golden Bone also glows gold (client only, FxController). A bouncing "Hop!" arrow floats over the boat's bow when you are near on foot.
- Lamplighter: his lantern flares red the moment he spots a dog (Config/Lamplighter.Flare). Two closets (story 1 and story 2) now have an invisible HideZone: a dog standing inside is not seen unless he is within HideNoticeDistance (6).
- Not done: footstep and lantern-creak sounds (needs sound assets; deferred, no ForgeGUI spend yet).

## Lamplighter route and lantern room (2026-12-09, from a real playtest)
- Playtest findings: Ramp1 is too narrow for pathfinding at radius 3.5, and story 2 to story 3 and the lantern room had no navmesh path at any radius, so the Lamplighter looped on story 2 and pressed into walls. Also the four Blender loot models had Root.CanCollide off and fell through the floors (fixed in Studio by the PC session: Models.Relics.*.Root.CanCollide = true).
- Patrols no longer use pathfinding. Builder `80_house` now lays a 23-point ROUTE (Patrol_01..23): story 1, up Ramp1, around story 2, up Ramp2, around the lamp, and back down; he walks it in straight lines, every segment checked clear of ramp undersides. Chase and investigate still use pathfinding (agent radius 2) and, if there is no path between floors, walk the route toward the target. After a chase he resumes at the nearest route point. He starts at the first route point on story 1.
- The lantern room is bigger (apothem 14.5, was 12) so the passage beside the Ramp2 exit is wide enough for a dog and for him.

## Front hop and Lamplighter props (2026-12-09)
- The invisible wall on the south (front) end of the lighthouse dock, and the north end of the start dock, are gone: dogs could not step in from the front, only from the east side.
- Lamplighter: furniture and props are in a collision group ("Prop") that does not collide with him ("Monster"), so he can no longer snag on crates, chairs, tables and so on; walls, floors and ramps still block him, and dogs still collide with props. Stuck recovery now hops after 3 failed seconds.

## Bow approach (2026-12-09)
- `Config/Boat.BumperDistance` 22 -> 20.2: driving the bow straight at a dock now stops about 1 stud short (it was 3), so you can hop across from the front of the boat as well as from the sides. The bow has no rail.

## Round 3 fixes (2026-12-09)
- Vents removed (both ducts and their floor holes).
- Lighthouse interior is dimmer: windows are plain tinted glass (no longer neon), calmer wall and floor colors, weaker hanging lamps, sconces, desk lamp, stove glow and lamp-room light.
- More z-fighting fixes: neighbouring wall and roof segments overlap at the corners, so their tops are now staggered by 0.03; the stair steps no longer overlap each other.
- The docks and stairs are solid for the boat again. The boat stops 3 studs short of a dock or the stairs when driven straight at them (`Config/Boat.BumperDistance`, three rays in BoatService); reverse and turning still work. Only the invisible dog rails are ghosts to the boat.
- The X / C dock prompts are gone. The boat rails are lower (1 stud) and the deck is level with the docks, so you just jump or walk between the boat and a dock.
- Lamplighter: wider path clearance (AgentRadius 3.5), chairs and the chest no longer collide, and a stuck check every second (jump, then a fresh path, then after 4 tries a hop to the next patrol point).

## Boat kicked off / stuck at start (2026-12-09)
- Cause: when the 5 second countdown ended, ExpeditionService reset the boat to its berth and put everyone back on the dock, which unseated a driver who had already started driving and snapped the boat back into the dock. The boat is no longer reset at run start; it returns to its berth (nobody aboard) when everyone goes back to the lobby after the results.
- The dock prompts can no longer pull a seated driver off the helm, work from 14 studs, and use X (climb onto the dock) and C (back on the boat) so they don't clash with E (grab). Re-run builder `80_house`.

## Lighting: less dark (2026-12-09)
- The last pass was too dark. Now Brightness 0.55, ambient (48,56,90), outdoor ambient (64,74,112), exposure -0.1, fog 70..700, lighter atmosphere and contrast; the interior lamps, sconces and desk lamp are brighter again (between the first and second pass). Run `85_lighting` and `80_house`.

## Dog loot (2026-12-08)
- The relics are now dog things: Bone Treat (10), Squeaky Chew Toy (15), Chewed-Up Sneaker (40), Golden Bone (90). Same weights and spawn odds, so the best loot is still at the top of the lighthouse. Ids: DogTreat, ChewToy, Sneaker, GoldenBone (`Config/Relics`). Builder `60_test_items` makes blocky stand-ins until the Blender models replace them.

## Darker night and Lamplighter movement (2026-12-08)
- Much darker: lighting Brightness 0.25, ambient and outdoor ambient far lower, exposure -0.5, denser fog (40..520) and atmosphere, stronger contrast. Interior lamps, sconces and the desk lamp are dimmer and shorter-range. The lamps and windows are what light the lighthouse now. Run builders `85_lighting` and `80_house`.
- The Lamplighter now starts on the middle story instead of the top, every part of him is unanchored when he spawns (an anchored imported model could not walk), and a stuck check every 3 s sends him to the next patrol point if he has barely moved, so he always patrols all three stories.

## Boat dock fixes (2026-12-08)
- The boat no longer collides with the docks, the stairs or their invisible rails (collision groups "Boat" and "Dock", set in BoatService), so it can't fuse with a dock. Dogs still stand on both.
- Step-on / step-off prompts on dock posts: at the lighthouse dock E = "Climb onto the dock" (from the boat) and F = "Back on the boat"; at the start dock E = "Hop on the boat". They work from up to 30 studs away, so leaving the boat never depends on how it is parked. Builder `80_house` (posts and DockSpot), `BoatService`.

## Lighthouse round 2 (2026-12-08)

BATCH REPORT - Interior, vents, Lamplighter, z-fighting

Built:
- The lamp spin no longer depends on the model pivot: LampController turns each lamp part around the Pivot part's position, so the lamp stays in the top lantern room.
- The Lamplighter is now an old voxel-style watchman: white beard and brows, tall hat, long coat, a lantern held out in front (builder `90_lamplighter`).
- Z-fighting fixes: the boat's decks sit above the hull and bow, X-braces under the platform have different thicknesses, floor slabs use exact strips (no overlaps), walls and roof edges stop a hair below the slabs, the foundation is hidden under the deck, closets no longer share faces.
- Interior: story 1 living room (rug, table and chairs, two bookshelves, a stove with chimney, barrels, rope, a chest, paintings, wall lights), story 2 bedroom and study (bunk bed, desk with lamp and book, rug, barrels, a brass telescope, paintings), story 3 keeper's desk with logbook, oil barrels, a telescope and lamp posts on the gallery. Door headers close the gaps over the doors.
- Two secret vents (metal crawl ducts): Vent1 climbs along the north wall of story 1 from the corner by the bookshelves to the terrace outside story 2; Vent2 climbs from the north-west of story 2 to the gallery beside the lantern room. Both skip the main ramps.
- The portal (GL1TCH event) moved to the east side of story 1 and the Kitten's spot to story 2 east, to stay clear of the vents.

Files: `builders/80_house`, `builders/90_lamplighter`, `Controllers/Pets/LampController`.

## Lighthouse rebuild, lobby portal, boat fix (2026-12-08)

BATCH REPORT - Screwpile lighthouse (3 stories), spinning lamp, lobby, far dock

Built:
- The lighthouse now follows the reference photo: story 1 a white hexagonal cottage with a railed balcony all around and a wide red hip roof, story 2 a smaller white story with a red roof edge and a gallery, story 3 a black lantern room with a gallery rail, caps and an antenna, all on red cross-braced steel stilts over the water.
- The lamp spins: a bulb with two long light beams turns once every 8 seconds (`Config/Lamp`, `Controllers/Pets/LampController`).
- Loot is spread over the 3 stories and still goes up in value (creatures 6, relics 9 per run; best relics inside the lantern room). The Lamplighter walks 2 spots per story.
- Far start dock: you arrive on a dock 130 studs south of the lighthouse with the boat parked beside it. Sail north to the lighthouse dock.
- Boat steering fixed: the whole boat is turned so the bow is the hull's LookVector. W drives toward the bow, the seat and the dog face the bow.
- Lobby (builder `75_lobby`, `LobbyService`): you spawn in a small lobby island with one glowing portal. Walking in sends you to the start dock and into the run (attribute `InMap`). Only dogs in the map count for the run, ghosts and the Lamplighter. After the results everyone goes back to the lobby.

Files: builders `75_lobby`, `80_house`; `LobbyService`, `BoatService`, `ExpeditionService`, `GhostService`, `LamplighterService`, `LampController`, `Config/Lamp`, `Config/Expedition`.

## Batch 9 - Art and sound (2026-12-08)

BATCH REPORT - Batch 9: Art and sound

Built:
- No more gray boxes. The art is built in Studio from blocky named parts by the builders (as the art rules ask: rounded-box style, separate named parts, colors in Studio). Forma and Blender aren't connected to this project's tools, so I made it in the builders instead: they replace the placeholder pieces and keep every named part, so Forma or Blender models can still drop in later.
- The dog: warm tan fur, cream chest and paws, floppy brown ears, a snout and nose, eyes and pink cheeks, a red collar with a gold tag, a cream tail tip. The rig contract is unchanged (Body, Head, Jaw, Leg_FL/FR/BL/BR, Tail, MouthAttachment); the extras are welded on.
- The 4 creatures, each with its own look: Sheet Pup (white sheet with ears, eyes and blush), Moth Bunny (blue body, long ears, see-through wings, a puff tail), Pumpkin Hound (orange, green stem and leaf, glowing yellow eyes and grin), GL1TCH Kitten (black with cyan eyes and glitchy magenta and cyan stripes).
- The 4 relics: Candlestick (brass with a glowing flame), Haunted Teacup (porcelain, handle, steam wisp), Music Box (wood, gold lid, crank), Tiny Grandfather Clock (clock face, pendulum window, cap).
- The Lamplighter: a tall hat with a red band, glowing yellow eyes, a long coat, a lantern arm. Scary-cute.
- The house: furniture in every room (sofa, side table, coat rack, plant, counter, kitchen table, bookshelf, reading chair, bed, nightstand, crib, toy box), placed clear of doors and spawn markers.
- Sound: every sound has a slot in `Config/Audio` (music for the yard, the house, a chase and the GL1TCH event; footsteps, grab, drop, bank, poof, ping, portal, new form, the Lamplighter's steps). AudioController plays them, follows the run, fades the music, and plays your footsteps. An empty id is silent, so the game works with no audio. The sounds themselves are NOT made yet (see Not done).
- Fix from your playtest: an item could glow and still say "too far to pick up". The highlight now only shows items well inside range (3.5 studs of the 6), and the server forgives the movement since your screen looked (0.15 s of speed), so a glowing item always grabs. Config: `Carry.TargetSlack` 2.5, `Carry.LagGrace` 0.15.

Files: builders `20_placeholder_dog`, `60_test_items`, `80_house`, `90_lamplighter`; `Config/Audio`, `Controllers/Pets/AudioController`; `Config/Carry`, `CarryService` (the grab fix).

How to test: see PLAYTEST_GUIDE.md, "Batch 9". Re-run builders 20 then 30 so players spawn as the new dog.

Known issues:
- Not run in Studio by Claude (Charlie tests). Checked outside Studio: strict types (only the 2 old kit warnings), 39 specs, all 21 builders twice.
- Looks come from code-built blocks: no textures, no animations (walk cycle, tail wag, idle) and no face decals yet.
- Forms tint only the dog's Body and Tail (the rarity color), so a tinted dog keeps its tan ears and cream paws.
- Dog sizes are unchanged so the camera and doors still fit.

Not done: the sound files. The sounds need to be made and uploaded as Roblox audio (a bark, footsteps, a chomp, coins, a poof, a ping, a portal hum, and 3 to 4 music loops). I can generate them with the ForgeGUI audio tools and publish them to your account, but that spends your ForgeGUI credits, so I haven't. Say go and I'll do it and paste the ids into `Config/Audio` and `Config/Dog.Bark.SoundId`. Also not done: the bark SoundId, animations and face decals.

Parking Lot: a walk and tail-wag animation; face decals; textures; Forma or Blender models to replace the blocks; a weather and light pass for the house (dim warm lamps).

Next batch: Batch 10 - Polish and exploit tests. Decide first: should the exploit tests (teleporting items, remote spam, speed hacks) be a script you can run in Studio? (Recommended: yes, a spec for the rules and a Studio test script for the live checks.)

## Batch 8 - GL1TCH event and Reduce Flashing (2026-12-08)

BATCH REPORT - Batch 8: GL1TCH event and settings

Built:
- The GL1TCH Kitten appears in the Nursery each run (`Config/Expedition.Glitch.SpawnChance = 1`, so every run while you test: lower it before launch). It is black with white text on its Book card, and medium weight.
- The moment someone GRABS it, the event starts: the front door locks (a red see-through barrier turns solid), a glowing portal opens in the Library, a 45 second timer starts, the Lamplighter gets 25% faster and hears the grab from 80 studs away, and everyone gets a purple screen tint and a countdown banner ("GL1TCH! Carry the Kitten into the portal: 32").
- Escape: carry (or toss) the Kitten into the portal in time and it escapes: banked for 500 coins, its Form unlocks for the squad, the door opens, the Lamplighter slows down, and a "The Kitten escaped! +500 coins" banner shows.
- Fail: out of time and the Kitten glitches away. Whoever is holding it becomes a ghost, the door opens and the banner says "The glitch swallowed the Kitten..." (my recommendation: the holder pays, the rest of the squad keeps going).
- Reduce Flashing: a Settings button (top-left, under Book) opens a panel with one switch, saved in your profile. With it on, the screen tint stops flickering (it becomes a steady tint) and the portal stops pulsing (steady glow). The flicker is only 2 per second and a small change (limit: under 3 per second, and the spec proves it), and no other effect in the game flashes (noise rings and poofs are slow one-time fades, ping markers are steady).
- Tests: the escape, the clock and the flash limit (15 checks), including "with Reduce Flashing nothing changes over time".

Files: `Shared/Pets/GlitchRules` (+ spec), `Config/Expedition.Glitch` (SpawnChance, PortalRadius, AlertRadius, FlickerHz), `Services/Pets/GlitchService`, `SettingsService`, `LamplighterService` (setGlitch), `ExpeditionService` (starts and ends the event with each run), `Controllers/Pets/GlitchController` and `SettingsController`, builders `56_settings_ui` (new), `45_run_hud` (tint and banner), `80_house` (portal, door barrier, Kitten marker) and `10_pets_layout` (Spawns.Glitch). Kit files: `Shared/Types` and `Shared/Config/Data` (Settings.ReduceFlashing).

How to test: see PLAYTEST_GUIDE.md, "Batch 8".

Known issues:
- Not run in Studio by Claude (Charlie tests). Checked outside Studio: strict types (only the 2 old kit warnings), 39 specs, all 21 builders twice.
- The Kitten art, the glitch sound and music are Batch 9. Everything is a gray-box and a purple tint for now.
- The event happens once per run. If the Kitten is carried out another way (for example, banked at the van before the door shuts) the event ends as "swallowed".
- Players who are ghosts still see the tint and banner (fine). The setting only affects your own screen.
- If the Lamplighter catches the carrier, the Kitten drops where they were and anyone can pick it up again.

Not done: nothing slipped.

Parking Lot: a glitch sound and music change; the portal swirling instead of a disc; a bigger reward for escaping with fewer ghosts.

Next batch: Batch 9 - Art and sound (Forma models, music, footsteps, barks, poof). Decide first: do you have the Forma dog and creature files ready to drop in? (They go in `ReplicatedStorage.Models`, replacing the gray boxes; keep the named parts.)

## Batch 7 - Forms and saving (2026-12-08)

BATCH REPORT - Batch 7: Forms and saving

Built:
- Forms. Banking a creature unlocks its Form for EVERYONE in the run (my recommendation, from the build prompt). The big "New Form! <name>" pop-up shows for 3 seconds. Relics have no Form.
- Equip. Press B (or the Book button, top-left) to open the Collection Book: a card per creature (Sheet Pup, Moth Bunny, Pumpkin Hound, GL1TCH Kitten) showing Locked or Unlocked with how many you banked, and an Equip / Unequip button. The server checks you really unlocked it.
- The look (placeholder until Forma art, Batch 9): wearing a Form tints your dog's Body and Tail the creature's rarity color (gray, blue, purple, black). Everyone sees it, and it comes back after every respawn.
- Saving. Your unlocked Forms, the one you wear, your Collection Book counts and runs finished are saved in your profile (`PlayerData.Pets`). Your coins are saved too: at the end of each run your even share is paid through the game's only money path (EconomyService, reason RunShare) and counted. The Book shows your coin total. Leave and rejoin and it's all still there.
- Tests: Forms rules (22 checks).

Files: `Shared/Pets/FormRules` (+ spec), `Services/Pets/FormService`, `ExpeditionService` (calls FormService on bank and at the end of a run), `Controllers/Pets/FormsController`, `ResultsController` ("(saved)"), builder `55_forms_ui`. Kit files extended: `Shared/Types` (PetsData), `Shared/Config/Data` (template and replicated key "Pets"), `Shared/Config/Economy` (RunShare reason). The save version stays 1: old saves just get the new empty fields.

How to test: see PLAYTEST_GUIDE.md, "Batch 7". The save only works in a published game or Studio with API access for Studio (Game Settings > Security > Enable Studio Access to API Services) and the place published: in an unsaved/offline Studio it uses a mock store that forgets everything.

Known issues:
- Not run in Studio by Claude (Charlie tests). Checked outside Studio: strict types (only the 2 old kit warnings), 38 specs, all 20 builders twice.
- Only creatures are saved as Forms and counts; coins are the only thing you can spend later (no shop yet).
- The Book counts creatures banked while you were in the run, not ones you banked before joining.
- GL1TCH Kitten never spawns in a normal run (Batch 8), so its Form stays locked for now.
- Equipping tints the placeholder dog only; real skins come with Forma art.

Not done: nothing slipped.

Parking Lot: a Form preview in the card; a shop to spend coins; a "first time" fanfare; Collection Book completion reward.

Next batch: Batch 8 - GL1TCH event and settings. Decide first: should the Reduce Flashing setting be in the Book screen or a separate Settings button? (Recommended: a small Settings button next to Book.)

## Batch 6 - Ghost and results (2026-12-08)

BATCH REPORT - Batch 6: Ghost and results

Built:
- Ghosts. When the Lamplighter catches you, you become a ghost right where you were caught: you drop what you carry, a soft white puff plays (no gore), and you turn see-through and float 3 studs up. Ghosts move at 20, can't grab, bark or toss, and the Lamplighter can't see them. There's no revive in the MVP.
- Pings. A ghost clicks (PC), taps (phone) or presses R2 (gamepad, pings straight ahead) to ping a spot. A glowing blue marker shows for the whole squad for 5 seconds. The server only allows ghosts, one ping per 2 seconds.
- The run ends when the Dawn timer runs out OR every player is a ghost (my recommendation, from the build prompt).
- Results screen: "Dawn! You made it!" / "Dawn came..." / "Everyone was caught!", the squad pool, "Your share" (the pool split evenly, rounded down), what was banked ("Sheet Pup x2, Candlestick x1") and a "Next run in" countdown. It shows for 15 seconds, then everyone is revived in the yard and the next run starts.
- Tests: the even split was already in the banking spec (BankRules.share). No new spec: the new rules are small (a flag, a timer, a split).

Files: `Services/Pets/GhostService`, `LamplighterService` (a catch makes a ghost), `ExpeditionService` (all-ghost end, revive), `CarryService` and `DogService` (ghosts can't grab or bark, ghost speed), `Controllers/Pets/GhostController` and `ResultsController`, `Config/Expedition.Ghost` (FloatHeight, Transparency), builders `45_run_hud` (Results panel) and `70_effects` (PingMarker). Kit test stubs: NumberRange.

How to test: see PLAYTEST_GUIDE.md, "Batch 6".

Known issues:
- Not run in Studio by Claude (Charlie tests). Checked outside Studio: strict types (only the 2 old kit warnings), 37 specs, all 19 builders twice.
- Your share is shown but NOT saved: coins and Forms saving is Batch 7.
- A ghost still bumps into walls (it only floats up), and can still be shoved by other dogs.
- A player who joins mid-run is a normal dog. A ghost who leaves is just gone.
- Reviving respawns everyone, so a ghost's name stays as set by the game's character setup.

Not done: nothing slipped.

Parking Lot: a ghost trail; a ghost-only "boo" button; a sound for pings and the poof; ghosts passing through walls.

Next batch: Batch 7 - Forms and saving. Then the Feel Gate. Decide first: should the coins from your share unlock Forms, or does banking a creature unlock its Form for free? (Recommended: banking a creature unlocks its Form for the whole squad, as in the build prompt; coins are for a later shop.)

## Batch 5 - Lamplighter AI (2026-12-08)

BATCH REPORT - Batch 5: Lamplighter AI

Built:
- The Lamplighter: a tall gray-box monster with a glowing lantern. He appears at the start of each run in the house and is removed at dawn.
- Five states. Patrol: walks the 6 room-center markers in order (speed 8). Investigate: a bark or a loud creature that reaches him sends him to that spot (speed 12). Chase: he sees you and runs after you (speed 19, between a walking dog 16 and a sprinting dog 24). Search: he stands and looks around for 8 seconds, then goes back to Patrol. Catch: described below.
- Hearing: he hears any noise within its radius (bark 60, Moth Bunny 15, Pumpkin Hound 35, GL1TCH Kitten 50). It uses the noise system from Batch 3.
- Vision: an 80 degree cone, 45 studs, with a clear line (walls block it). Break line of sight for 2.5 seconds and the chase becomes a Search at your last spot.
- Pathfinding: he walks around walls and through doors, re-planning every 0.5 s while chasing.
- Catch (your decision): within 4 studs he catches you. You drop what you carry right there, a poof plays, and you're sent back to the yard so the run can go on. Batch 6 turns this into a ghost. He can't catch again for 3 seconds, then he Searches where he caught you.
- A warning at the top of the screen: "He heard something...", "RUN! The Lamplighter sees you!", "He's looking for you..." (only while the run is on).
- Tests: his senses and states (31 checks).

Files: `Shared/Pets/LamplighterRules` (+ spec), `Services/Pets/LamplighterService`, `ExpeditionService` (spawns and removes him), `CarryService` (dropFor), `Controllers/Pets/ExpeditionController` (warning), builders `90_lamplighter` (his model), `80_house` (patrol markers) and `45_run_hud` (warning label). All his numbers are in `Config/Lamplighter`.

How to test: see PLAYTEST_GUIDE.md, "Batch 5".

Known issues:
- Not run in Studio by Claude (Charlie tests). Checked outside Studio: strict types (only the 2 old kit warnings), 37 specs, all 19 builders twice in the fake Studio. Pathfinding and the vision raycast could only be written, not run.
- The Lamplighter has no animation, sound or art (Batch 9), and no real "looking around" yet: in Search he just turns slowly on the spot.
- Dogs that are caught go back to the yard, so there's no way to lose the run until Batch 6 (ghosts, "everyone is a ghost" ends the run).
- If he gets stuck on something, tune `AgentRadius` in `LamplighterService.walkTo` or the house walls.
- The test boxes near the world origin can still be banked (as in Batch 4).

Not done: nothing slipped.

Parking Lot: a scary-cute lantern sway; footstep sounds that get louder as he gets close; a short "!" over his head when he notices you.

Next batch: Batch 6 - Ghost and results. Then the Feel Gate. Decide first: when the whole squad is caught, should the run end right away? (Recommended: yes, as in the build prompt.)

## Batch 4 - House and banking (2026-12-08)

BATCH REPORT - Batch 4: House and banking

Built:
- A gray-box world. The yard (100 x 100) has your spawn point and the Van with a green BankZone disc. The house (90 x 60, one floor, no roof) has 6 rooms: Parlor, Hall, Kitchen, Library, Bedroom, Nursery, with door gaps between them and a front door facing the yard. Builder `80_house` makes it and switches off any other spawn point (like the default one) so everyone spawns in the yard.
- Spawn markers: 2 creature markers (purple) and 3 relic markers (brown) in each room, in `Workspace.Spawns`.
- A run: Waiting, then a 5 s countdown, then Running with a 10 minute Dawn timer, then Run over for 15 s, then it starts again. It starts as soon as 1 player is in (`Config/Expedition.MinPlayersToStart`). Each run spawns 6 creatures (Sheet Pup 70 / Moth Bunny 25 / Pumpkin Hound 5 weights; the GL1TCH Kitten never comes from a normal spot) and 12 relics on random markers.
- Banking, your recommended way: carry an item into the green zone (10 studs radius) and it banks by itself. The coins go into the squad pool. Creature value: Sheet Pup 25, Moth Bunny 60, Pumpkin Hound 150. Relics: Candlestick 10, Teacup 15, Music Box 40, Grandfather Clock 90. One word switches it: `Config/Expedition.Bank.Mode = "Drop"` banks an item only when you let go of it (or toss it) and it rests in the zone for 0.5 s.
- The squad pool (`SquadPoolService`): one total for the whole squad, shown at the top of everyone's screen with the Dawn timer, plus a "+60 Moth Bunny banked" line. At dawn the run ends, everyone lets go, items are cleared, and the even split is worked out (the results screen is Batch 6).
- Late joiners see the right state at once (it is a Workspace attribute, not just a message).
- Tests: banking rules (19 checks).

Files: `Shared/Pets/BankRules` (+ spec), `Config/Expedition` (Bank, MinPlayersToStart), `Services/Pets/ExpeditionService`, `SquadPoolService`, `CreatureService` (spawnRun, clearRun), `CarryService` (carriedItem, consume, dropEveryone), `Controllers/Pets/ExpeditionController`, builders `45_run_hud` and `80_house`.

How to test: see PLAYTEST_GUIDE.md, "Batch 4".

Known issues:
- Not run in Studio by Claude (Charlie tests). Checked outside Studio: strict types (only the 2 old kit warnings), 36 specs, all 18 builders twice in the fake Studio.
- The Lamplighter, ghosts and the results screen are later batches, so nothing can catch you yet and the run only ends at dawn.
- The test row of boxes from Batch 2 and 3 is still near the world origin; those boxes can be banked too. Delete `Workspace.Map.TestMap.TestItems` if it's in the way.
- Panic still runs in a straight line, so a creature that gets thrown into another room may get stuck on a wall (pathfinding comes with the Lamplighter).
- If a player leaves while carrying, the item drops where they were.

Not done: nothing slipped.

Parking Lot: a bank sound and a coin pop; a mini-map arrow to the van; rooms with names on the floor.

Next batch: Batch 5 - Lamplighter AI (after the Feel Gate if you want to playtest with friends first). Decide first: when the Lamplighter catches you, do you drop what you carry right there? (Recommended: yes, it drops where you were caught.)

## Batch 3 - Toss, catch and panic (2026-12-08)

BATCH REPORT - Batch 3: Toss, catch and panic

Built:
- Lob with aim arc (Charlie's feedback). The throw now goes up at 50 degrees, speed 25 to 90 studs/s (a full Light toss lands about 40 studs away), and while you hold Q a dotted yellow arc shows where it will land, like a grenade. It stops at the first wall or floor it hits. The charge bar is the power meter. Server and preview use the same rules (`CarryRules.tossComponents`, `arcPoint`). Tune `Config/Carry.Toss` (UpAngle, MinSpeed, MaxSpeed, PreviewDots).
- Charged toss. Hold Q (R2 on a gamepad, the Toss button on phones), let go to throw. A charge bar fills over 1 second. A quick tap just drops the item. The server turns the charge into a speed (18 to 55 studs/s, times the weight: Light 100%, Medium 80%, Heavy 60%) and throws forward and 25 degrees up. The client only sends the charge, clamped to 0 to 1.
- Mouth-only catching (your decision). A thrown item stays "in flight" until it lands (or 3 seconds). An empty mouth that it passes within 4 studs of catches it automatically, and the item hangs there like a normal grab. Walking into it does nothing. You can catch your own toss after 0.4 s. The server runs the flight so nobody can steer it.
- Panic. A creature that is loose (not in a mouth, not flying) for 1.5 s runs back in a straight line to its home spot (where it first sat) and stops 3 studs away. Relics stay where they land.
- Noise. A new NoiseService is the one place that says "something made a noise here, this loud". Barks (60 studs), carried loud creatures (every 1.5 s, radius from Config/Creatures: Moth Bunny 15, Pumpkin Hound 35, GL1TCH Kitten 50) and a loud creature landing all use it. Clients draw a spreading yellow ring. The Lamplighter will listen in Batch 5.
- More tests: rules for toss, catch, landing and panic (29 checks in CarryRules).
- PLAYTEST_GUIDE.md: what each batch built and how to test it in Studio.

Files: `Shared/Pets/CarryRules.luau` (+ spec), `Config/Carry.luau`, `Services/Pets/CarryService`, `CreatureService`, `NoiseService` (new), `DogService` (bark noise), `Controllers/Pets/CarryController` (toss input), `NoiseController` (new), the boot ORDERs, builders `40_dog_hud` (Toss button, charge bar, two rows of buttons) and `70_effects` (noise ring), PLAYTEST_GUIDE.md.

How to test: see PLAYTEST_GUIDE.md, "Batch 3". Short version: run builders 40 and 70, save, press Play with 2 players, throw a box across the room and catch it with the other dog's mouth.

Known issues:
- Not run in Studio by Claude (Charlie tests). Built on the Studio-tested Batch 2 (E / R1 grab, glow, toasts). Outside Studio: strict types (only the 2 old kit warnings), 35 specs, all builders twice in the fake Studio.
- Panic is a straight line, so a creature stops at a wall. Real routes come with the house and pathfinding (Batches 4 and 5).
- Items thrown at a wall bounce like loose boxes; tune bounciness later if it feels off.
- Throw numbers (speed, angle, catch radius) are first guesses: tune `Config/Carry.Toss` in the Feel Gate.
- Config change: `Toss.CatchWindow` is replaced by `CatchRadius`, `FlightSeconds`, `ThrowerGrace` and `LandedSpeed`.

Not done: nothing slipped. Bark sound id and the item art are still yours/Batch 9.

Parking Lot: a trajectory arc while charging; a catch sound and effect; creatures hopping instead of sliding; a panicking creature squeaking.

Next batch: Batch 4 - House and banking. Then the Feel Gate. Decide first: is the banking zone just the van's back area (walk in and drop), or does the item have to be dropped inside it? (Recommended: carrying an item into the zone banks it automatically.)

## Batch 2 - Grab & dangle (2026-12-08)

BATCH REPORT - Batch 2: Grab & dangle

Built:
- Grab and drop with your mouth (mouth only, your decision). PC: E grabs the glowing item and E again drops it. Gamepad: R1. Phone: a green Grab button that says Drop while you carry. It only shows when something is close enough.
- The nearest item you could grab glows yellow on your screen, so you know what E will pick up.
- The server checks every grab: you're alive, your mouth is empty, it's a real item nobody else holds, you're not grabbing twice in 0.35 s, you're not moving faster than 40 studs/s, and it's within 6 studs of your mouth. Refusals you'd want to know about show as a red toast ("Too far away", "Too fast to grab", "Someone has it").
- The item hangs from the Jaw's MouthAttachment on a BallSocketConstraint, so it swings while you run. It's made very light and ignores dogs' collisions, so it can't yank or trip you. Your own screen simulates it, so the swing is smooth for you.
- Weight slows you down: Light x0.95, Medium x0.85, Heavy x0.7 speed (Heavy jump x0.6). Your screen and the server use the same numbers.
- A full mouth blocks barking (from Batch 1) and grabbing.
- Death, respawn and leaving drop the item where it is.
- Test items: a gray-box stand-in for all 4 creatures and 4 relics, colored by rarity, with name labels, in a row in front of the spawn (Workspace.Map.TestMap.TestItems).
- A grab rules test (18 checks).

Files: `Shared/Pets/CarryRules.luau` (+ `Tests/CarryRules.spec`), `Config/Carry.luau` (tag, attribute names, carried density, rope 0.3), `Game/Remotes.luau` (CarryRefused), `Services/Pets/CarryService`, `Controllers/Pets/CarryController`, small edits to `DogService` and `DogController` (carry slowdown), builders `40_dog_hud` (Grab button) and new `60_test_items`.

How to test (Studio, or the published game):
1. Press Play. Walk to the row of colored boxes in front of the spawn.
2. Get close to one: it glows yellow. Press E. It should hang from the dog's mouth and swing as you run and turn.
3. Carry the purple Pumpkin Hound (Heavy): you should be clearly slower and jump lower. Shift still sprints (24 x 0.7).
4. With something in your mouth, press F: no bark. Walk up to another item: nothing glows, and E drops what you hold.
5. Phone check (emulator): the green Grab button appears near an item and says Drop while carrying. Check that it doesn't cover the thumbstick or jump.
6. Two players (Test tab, 2 players): both can carry. One can't take the other's item ("Someone has it").

Known issues:
- Tested in Studio by Claude: grab, dangle, Heavy slowdown (walk 11.2, jump 24), drop back to 16/40, "Too far away" refusal, 0 boot problems, all 3 specs pass. The "too fast" refusal was only tested by the spec, not in play. Two-player and phone checks are still yours.
- Placeholder boxes, not creatures. The art batch replaces them; keep the GrabPoint attachment, the Grabbable tag and the ItemId attribute.
- Swing feel is untuned. `Config/Carry.Dangle` (RopeLength, MaxFrictionTorque, TwistLimit) and `CarriedDensity` are the knobs.

Not done: nothing slipped.

Parking Lot: a little "E" key hint over the glowing item on PC; a chomp sound on grab.

Next batch: Batch 3 - Toss, catch & panic. Decide first: does a toss need you to hold E to charge (tap = drop, hold = throw), or is it a separate button? (Recommended: hold E / hold Grab to charge, so one button does everything.)

## Batch 1 - Dog controller (2026-12-08)

BATCH REPORT - Batch 1: Dog controller

Built:
- Walk, sprint, jump, a stamina bar, a bark (sound only) and a third-person camera.
- Controls: PC hold Shift to sprint and F to bark; gamepad hold L2 and X; phone on-screen Sprint (tap to turn on and off) and Bark buttons. The phone buttons only show on touch devices.
- Stamina is predicted on your screen and corrected by the server (your decision). The server owns real speed, stamina and the bark cooldown, and sends its stamina 10 times a second. If your screen drifts more than 15 points it snaps to the server's number; smaller drifts ease in.
- Running out of breath stops the sprint, and you have to let go of sprint before you can start again, so it can't stutter.
- A full mouth can't bark (Batch 2 sets the attribute that says the mouth is full).
- Players spawn as the placeholder dog (StarterCharacter).
- A stamina math test (16 checks) and more config checks (46).

Files: `Shared/Pets/Stamina.luau` (+ `Tests/Stamina.spec`), `Config/Dog.luau`, `Config/Carry.luau`, `Game/Remotes.luau` (StaminaSync, BarkPlayed), `Services/Pets/DogService`, `Controllers/Pets/DogController` and `CameraController`, builders `30_dog_character` and `40_dog_hud`.

How to test (Studio, after the Batch 0 install steps in README):
1. Run `builders/30_dog_character.luau` and `builders/40_dog_hud.luau` in the command bar. Save.
2. In `ReplicatedStorage.Assets.Sounds.Game.Bark`, paste a bark sound's id into SoundId (or put it in `Config/Dog.Bark.SoundId`). Without one the bark is silent.
3. Press Play on a flat baseplate. You should spawn as the gray dog. Walk with WASD, jump with Space.
4. Hold Shift: the dog speeds up from 16 to 24 and the stamina bar (phone view) drains in about 5 seconds. Let go: it refills. Press F: the bark plays, with at most 1 bark per 1.5 seconds.
5. Phone check: in the emulator pick a phone, then tap Sprint and Bark. Confirm nothing sits over the thumbstick or the jump button.
6. Test with 2 players (Test tab, 2 players): each sees the other's speed change, and hears the other's bark.

Known issues:
- First Studio run (2026-12-08): the kit client boot waited 15 s for StarterGui.Fx, Lighting.PanelBlur/PanelDim and the Config/Sounds instances, which no builder made. New builder 50_kit_authored.luau makes them (sounds silent until ids are set); after it both boots report 0 problems and every step above passed except the bark sound (no id yet).
- Not run in Studio yet. Outside Studio: strict type checks (only the 2 old kit warnings), 34 specs, both builders twice in a fake Studio.
- The placeholder dog is not rigged to animate: legs and jaw don't move when walking. That is the art batch.
- A custom non-humanoid body can feel slightly different from the default avatar (jump height, landing). Tune `Config/Dog` after your first run.
- Sprint feel is the first thing the Feel Gate checks. Tune stamina numbers in `Config/Dog.Stamina`.

Not done: nothing slipped. (The bark sound itself is yours to add: pick one and set its id.)

Parking Lot: stamina bar over the dog's head instead of the screen; dust puffs while sprinting; a panting sound when tired.

Next batch: Batch 2 - Grab and dangle. Decide first: can any dog grab any creature, or do Heavy ones need a teammate to help? (Recommended: any dog can grab anything in the MVP, and Heavy just slows you down.)

## Batch 0 - Setup (2026-12-08)

BATCH REPORT - Batch 0: Setup

Built:
- The game folder, laid over the vault's starter kit, which already does data saving (ProfileStore with session locking), remote checks and rate limits, and money.
- Seven Config modules with every tunable number: Dog, Carry, Creatures, Relics, Lamplighter, Expedition, Safety.
- The game's Remotes list (8 player requests, each type-checked and rate-limited, and 8 server messages).
- Empty services (Dog, Carry, Creature, SquadPool, Expedition, Lamplighter, Ghost, Form, Glitch) and empty controllers, all wired into the boot order. The run manager is ExpeditionService.
- Builder 10 makes the folder layout. Builder 20 makes a gray placeholder Dog with the 8 named parts, Motor6D joints, pivots at the joints and a MouthAttachment on the Jaw.
- A config test (41 checks) that runs outside Studio.

Files: everything under `games/paranormal-pets/` (src, builders) plus STATUS.md, CHANGELOG.md, README.md, BUILD_PROMPT.md at the repo root. One kit file: `kit/tests/stubs/Enum.luau` gained `HumanoidRigType` so builders can set it.

How to test (in Studio):
1. Install the kit plus this game's files into a new place (README, "Install into Studio").
2. Run `kit/tools/build_remotes.luau`, then the kit UI builders, then `builders/10_pets_layout.luau` and `builders/20_placeholder_dog.luau` in the command bar. Save.
3. Check `Workspace.PetsDev.TestDog`: a gray dog standing on the baseplate. Select Head, Jaw, a leg or the Tail and use the Rotate tool: each part should turn around its joint (neck, jaw hinge, hip, tail base).
4. Press Play. The Output should show the boot with no red errors.
5. In the command bar: `require(game.ReplicatedStorage.Shared.Game.Tests["PetsConfig.spec"])()` prints "PetsConfig.spec passed".

Known issues:
- Not tested inside Studio yet (no Studio in the cloud). The checks ran outside Studio: strict type checks, the config test, and both builders run twice in a fake Studio (idempotent).
- The vault's kit has 2 type warnings in PassService on the newest Luau release. They were already there and don't touch this game.

Not done:
- Forma test dog: making the blocky dog in Forma and importing it needs Forma and Studio on your computer. The placeholder rig sets the part names, sizes and pivots for it to match.

Parking Lot: (empty)

Next batch: Batch 1 - Dog controller. Decide first: does sprint stamina live on the server only, or does the client predict it and the server correct it? (Recommended: client predicts for smooth phones, server checks.)

BATCH REPORT - Batch 10: Polish and exploit tests

Built:
- MoveGuardService: the server samples each dog's ground position 4 times a second. Moving faster than a full sprint (plus lag slack) twice in a row snaps the dog back to its last good spot; 8 snaps (forgiven slowly while clean) removes the player. Ghosts use their own float speed. A respawn starts a fresh trail.
- It also caps JumpPower, and a carried item that ends up far from the dog's mouth is dropped. Together with the movement check, you can't teleport yourself or an item to the van.
- Config/AntiCheat holds every number. Pets/MoveRules is the plain math; MoveRules.spec and Exploit.spec test it (speed, teleports, strikes, remote limits).
- Remote spam: every player request already had a rate limit and argument checks from Batch 0; Exploit.spec now fails if any request loses them.
- Numbers: weights and slowdowns stay as the placeholders (Charlie: they are good). Sounds are skipped for now (Charlie).

How to test (in Studio): see PLAYTEST_GUIDE.md, Batch 10.

Known issues:
- Not run inside Studio. The spec math and strict type checks pass outside it (41 specs, 238,603 checks; only the 2 old PassService warnings).
- SpeedSlack is 1.6 and the snap needs 2 bad samples; if a laggy phone gets snapped back in Studio tests, raise Config/AntiCheat.SpeedSlack.

Not done: sounds, the Feel Gate, and the "half of testers name toss or GL1TCH" check (needs real testers).

Parking Lot: sounds (ForgeGUI), Feel Gate with friends.

Next batch: MVP is complete after your playtest. Phase 2 starts at Batch 11 (Jaw and Speed upgrade kiosk).


BATCH REPORT - Lighthouse Island map (replaces the plain house)

Built:
- Builder 80_house now makes a lighthouse island: a grass island with a sand ring, sea, boulders, an invisible edge wall, a cobblestone path with lamp posts, a pier, and the Van as a beached supply boat (same Map.Yard.Van.BankZone, same spot).
- The Keeper's Cottage keeps the same 6 rooms and doors (white-washed walls, nautical props). A covered walkway leaves the Bedroom to the Lighthouse: red and white stripes, a glowing lantern with two light beams, and a ring-shaped Lamp Room around the column (3 relic markers, 2 creature markers, 3 Lamplighter patrol points).
- Everything the game systems look for is unchanged (Portal in the Library, ExitBlocker at the front door, Kitten spot in the Nursery, Spawns folders, Patrol_1..9).

Known issues: made of plain parts and not tested in Studio. The tower top is decorative (you can't climb it) and the beams are static. If the Lamplighter gets stuck going into the tower, move the Patrol_7..9 markers.

Next: your playtest of the map.

BATCH REPORT - Creatures stay put when dropped

Dropped creatures no longer walk back to their start spot. `Config/Carry.Panic.RunBackEnabled = false` turns it off; set it to true to bring it back. Relics were never affected. Install: scripts only, no builders.

BATCH REPORT - Form tint on the Blender dog

The Blender dog is textured MeshParts, so a Form now tints it with a see-through Highlight named FormTint over the whole dog (rarity color, 50% fill). The old Body/Tail tint stays for the placeholder dog. Install: scripts only.

BATCH REPORT - Lighthouse Tower map, loot by floor, throw while walking

Built:
- The whole map is now one tall Lighthouse (5 floors, zigzag ramps, doors, closets to hide in, crates for cover, lamps, a lantern on top). The island, path, pier and boat (the bank) stay outside.
- Loot is tiered by floor: markers have a Tier attribute and Pets/TierRules makes each floor favor the item whose value matches it (Sheet Pup and Candlestick low, Pumpkin Hound and Grandfather Clock on top). The Kitten is on floor 3; its portal is on the ground floor.
- Throwing while walking: the throw now keeps your forward walking speed and starts a little ahead (Config/Carry.Toss.WalkLead), so a walking dog no longer outruns or sits on its own throw.
- Config: 10 creature and 15 relic markers per run (every marker fills).

Known issues: not tested in Studio. Patrol markers are 2 per floor; if the Lamplighter gets stuck on a ramp, tell me which. The Blender art for the dog and creatures is separate.

BATCH REPORT - Stilt Lighthouse over water, drivable bank boat, dark lighting, Studio skin bar

Built:
- The level is open water. The Lighthouse (taller: 5 floors of 18 studs, a tiered red roof, a slim red and white tower, lantern and beams, warm windows, red eaves) stands on a platform held up by red steel stilts, like the reference photo. A pier joins the platform to the boat berth. Climbing, closets and floor-by-floor loot are unchanged.
- The bank is now a drivable boat (Map.Yard.Van): use the Drive prompt (G) at the wheel, drive with W A S D (or the stick), Space to get off. Carry loot onto the deck and it banks; the green disc moves with the boat. Config/Boat holds speed and turning, Pets/BoatRules the math (BoatRules.spec), BoatService drives it on the server, BoatController sends the keys (new remote BoatInput). The boat returns to its berth at the start of each run. BankZoneRadius is now 6.
- Dark and spooky: new builder 85_lighting (night, dim blue ambient, fog, atmosphere, bloom, color grade) and dimmer warm lamps inside.
- Studio-only Admin bar (AdminController, F2): equip any Form on your dog without unlocking it. Does nothing in a live server.

Install: scripts, run `kit/tools/build_remotes.luau` (new remote BoatInput), then builders 80_house and 85_lighting, save.
Known issues: not tested in Studio; the boat physics (sliding on the sea, dogs riding the deck) is the riskiest part. Tell me what feels wrong.

BATCH REPORT - Fix: the sea was hidden by the template Baseplate; start aboard; staircase from the sea; Form costumes

Found by a real Studio playtest: v30 looked unchanged because the template Baseplate (grey slab at y=0) covered the Sea and stilts. Builder 80_house now deletes the Baseplate. Also: the deck is raised 14 studs on cross-braced stilts; a 16-step staircase and a landing dock join the sea to the deck; you start aboard the boat (BoatService places each dog on the deck; the boat returns to the berth each run); the tower is white with wide red tiered roofs; 85_lighting removes leftover Atmosphere/Bloom effects and is a little brighter; Forms are now a real creature costume welded to the dog (the Studio admin bar previews any Form without saving).

## Plain words pass (2026-12-09)
- Every on-screen instruction, blurb, toast and tip rewritten to 3-5 plain Roblox-style words ("Press E to grab!", "Hold G to row.", "Hop on the boat!"). Boat prompt now reads "Row boat / Hold G".
- Camera wall check: the camera no longer flies through lighthouse/carnival walls (CameraController raycasts head to camera against the Art meshes). Window panes from v95 removed; windows are as before.
- Fun pass 1: night 4 min (was 10), lighthouse quota 120 / carnival 180, perks cheaper (first level 60-100), red screen edges during a chase, guide marker points at the helm ("Hold G to row!"), "Press E to grab!" only when close, results title honest about quota, "1 more page" grammar.
- Fun pass 2: "+N" pop and pool-label bump on every bank, last-minute rush (Lamplighter x1.15 in the final 60 s, hint "Last minute! Get to the boat!"), Golden Bone worth 180, F2 admin panel starts hidden.
- Rowing oars: the jon boat's oars row while the boat moves (BoatController reads Hull velocity, drives Motor6Ds OarMotor_L/OarMotor_R) and rest when it stops.
