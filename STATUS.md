# STATUS

Current phase: 1 (MVP)

Latest (2026-12-16): fun-review build installed, playtested (Lighthouse + Carnival), fixed and PUBLISHED as place v237 (branch claude/project-thread-5sybrg). Greenhouse is in ServerStorage.Removed_Greenhouse_20261216. Not done: phone layout check, shop Preview Robux buttons have no product, SheetPup textures fail to load, product/badge ids still 0.

Latest (2026-12-13): report card to 10 (branch claude/report-card-10, installed in Studio, saved v230+).
- Z-fighting: lighthouse island + sea rocks (asset 102148938205292, 29 meshes) and lobby (127399971889040, 40 meshes; glow meshes left alone, they sit 0.04 out on purpose) re-uploaded; each swapped mesh keeps attribute MeshBeforeZFixRC = the old MeshId.
- Squads: Ready button (squad chip + Squad tab), leader picks the map (RequestSquadMap), everyone ready = Config/Squad.GoSeconds countdown, then SquadService sends the whole squad through LobbyService.enter. New RemoteEvents RequestSquadReady, RequestSquadMap.
- Story: Wick's Memories page (MemoriesController, button on the Pet Book, Config/Story.Memories) and a 5-shot ending cutscene (Config/Story.Ending) that plays once in the lobby after the last memory; RequestEndingSeen saves Pets.EndingSeen. Player attribute Cutscene = true hides the coach card. Beats 13-15 are about the Ringmaster now (the Greenhouse is gone).
- Lobby: the side buttons are square Blender app tiles (tools/blender/make_ui_tiles.py; Ids tile/tile_glow/play_arrow; Config/UISkin.RailButton.Tile), two to a row (Config/HudLayout.TileColumns). LobbySignsController puts a bobbing PLAY! sign over the newest open portal and a lock + "N more pets" over locked ones; it sets the client attribute NextPortal and the guide arrow follows it.
- GitHub: main fast-forwarded to claude/lamplighter-cone (the published code); 20 merged feature branches deleted. Left alone: batch-2-grab, batch-3-toss, claude/brighter-nights, claude/dev-tooling, ui-playtest-shots (not merged), the project-thread branches, and the old branch in Julian's vault (not reachable from here).
- Uploads must come from Desktop/Paranormal Pets/art/glb (the approved folder); art/ui is not approved.
Latest (2026-12-13, fun review build, branch claude/project-thread-etkrvy): each map gets its own big moment, its own lock and a pet trait. CODE ONLY: not installed or walk-tested in Studio yet.
- Charlie (2026-12-13 06:35 UTC): scrap the Greenhouse, don't overcomplicate the core loop. Done in code: Greenhouse removed from Config/Progression.Maps and MapPlaces.Portals; its 8 pets moved to Config/Creatures `Retired` (in Creatures.ById for old saves, not in List/Book, never spawn). GardenerService/VineController/Config/Greenhouse are dormant (back to 52c38d6). Charlie then picked "keep everything but Greenhouse": the carnival Prize lock and the pet traits (Lighthouse Water, Carnival Float) stay; Dig and Sleepy are gone.
- Numbers: Config/MapRules (Tide, Storm, Beam, LockByMap, Prize, Rides, Parade, Traits, RecageOnCatch). Pure maths + spec: Pets/MapRules (MapRules.spec). Ride maths shared by server and screens: Pets/Rides.
- New server services: Pets/TideService (tide, wading SpeedMult, Underwater cages, storm, lamp beam), Pets/RidesService (wheel + carousel turn, cages ride), Pets/ParadeService, Pets/PetTraitService. ExpeditionService calls startNight/endNight on each. New client controllers: TideController, RidesController, PetTraitController.
- CageService: lock kind per map (Hold, or Prize on the carnival; cage attribute LockKind), tap() (RequestCageHold(true) and the phone Action button are one tap), relock() (GhostService calls it on a catch), setHopResolver/onRelock (rides), Underwater cages can't be worked. No new remotes.
- LamplighterService: the Ringmaster's spotlight ramps Speed 13 -> EndSpeed 17.5 over the night; showtime sweep lights publish Workspace RingSpot2..RingSpot5.
- Studio install needs: delete Workspace.Map3 and the lobby Greenhouse portal (and ServerStorage GreenhouseArt stores); Workspace.Map.Tide (run tools/blender/TideFlats_module.luau apply(): flats, flood zones, 4 Tide markers with AlwaysFill); set Config/MapRules.Beam.Yaw0 from the lamp's beam direction; check gondola floor (Rides.GondolaFloor 7) and carousel slots in a carnival night.
- Carnival midnight parade: Pets/ParadeService (Config/MapRules.Parade): 3 floats roll the Ringmaster's route at 45% of the night; dodge them or ride one as a fast lane; his lights still see riders (Charlie: no hiding spots). Floats and tide flats are plain blocks for now: remake them as Blender voxel art at install.
- Not done from the review: the carnival cannon and coaster fast lane; the 40 s row (the report-card thread owns boat fixes).

Latest (2026-12-13): Charlie's missed-notes pass, built and installed in Studio (saved v208+), NOT published yet.
- Maps open by pets found, not stars: Config/Progression PetsToUnlock (Carnival 3, Greenhouse 6 kinds of pet in the Pet Book), ProgressionRules.petsFound / mapOpen(mapId, book). Portal signs say "1/3 Pets".
- Squad tab: the lobby "Squad" button (PackController) has a Squad tab (your squad with Ready ticks, Leave, every lobby dog with Invite) and a Friends tab. New RemoteEvent RequestSquadInvite (made in Studio by hand). The walk-up "Squad up" prompt is gone.
- Greenhouse has its own 8 pets + Moonlit/Rainbow variants (SproutPup, LadybugKitten, ToadstoolMouse, PetalPiglet, FireflyFawn, SnailPup, BrambleBear, DewdropDrake): tools/blender/make_garden_pets.py, art/glb/garden/garden_all.glb, Model asset 93912488995749 on Charlie's account, templates in ReplicatedStorage.Models.Creatures (made by a copy of pets_template.lua reading the import). The greenhouse no longer borrows other maps' pets.
- Greenhouse is bigger (2026-12-13): two new wings off the front garden, built as plain blocks in Map3.Greenhouse.Wings by tools/blender/GreenhouseArt_module.luau (Pond Garden west, Mushroom Cellar east; 4 more vine nooks and lantern posts, 14 more cage spots, 21 more loot spots; her round goes through both). Expedition.Greenhouse 10 pets / 13 loot per night. The garden fence mesh is skipped (plain bars, gate-sized gap each side).
- The Gardener now waters the garden: a visible green watering circle ahead of her, she stops to water at each stop of her round, a dog standing in the circle 0.8 s is chased. Lanterns hang on posts and cannot be carried; a dog standing by a post opens nearby vine walls (Config/Greenhouse.Cone, Lantern.OpenRadius).
- Wings are block art, not Blender meshes yet.
- NOT done: portraits. art/ui/pp_pets3.png is made (Config/UISkin.Portraits3 has the cells) but art/ui is not an approved upload folder, so Ids.pets3 = 0 and the new pets show no picture in the Book until it is uploaded (approve the folder or upload by hand, then set Ids.pets3 to the IMAGE id). No pet animations (Config/Anim) or Greenhouse glass/vines/lighting tuning yet.

Latest (2026-12-12): Charlie's playtest notes (long voice transcript) are built, installed and tested in Studio, saved as place version 204. Not yet published (see the reply in the thread).
- Intro: every slide has Next and Skip all (Config/Intro). Settings: Music and Sounds sliders (Config/Mix, SoundMixController puts every sound in a group), Reduce Flashing works, PC camera mode (Settings button, Config/Dog.Camera.MouseTurn: the mouse turns the camera during a night, hold Ctrl for the cursor).
- Middle-of-screen pickup prompt (Config/ActionPrompt), "Pet Book", plot signs face the path, pets and worn skins face forward (pet art faces +Z, dog front is -Z), skins hop/waddle/lean on a Motor6D "FormJoint" (Config/Anim.Skin).
- Nights: Go home is the default after a night (Week.AutoNextNight=false); 1 star opens the carnival, 2 the greenhouse; every pet rescued starts the escape early (Escape.AllRescued).
- Lighthouse: sea tentacles sway and rear up at strikes; the sea monster reaches the house's bottom floor (SeaLevel 17) and strikes more often; Lamplighter speeds 10/14/18.5, roams every 13-22 s.
- Carnival: the music game is off. New rule "stay out of the spotlight" (Config/Lamplighter.Ringmaster.Spotlight): server moves Workspace RingSpot toward the nearest dog, sets Player InSpotlight; 0.8 s in it and he chases. RingmasterController draws the disc. Music is now "Haunting Lullaby" 129369550234275.
- New: red heartbeat tint when hunted (Config/Hunted, HuntedController), a monster rule card at the start of each night (MonsterCardController), first-night checklist with the exact buttons (Config/Tutorial), cages open from any side (CageService reach()).
- Squads (Config/Squad, SquadService, SquadController): "Squad up" prompt (F) on lobby dogs, invite card, squad chip; the countdown holds up to 60 s for squad mates who are not in yet.
- New RemoteEvents made in ReplicatedStorage.Remotes: RequestSetVolume, RequestSquadAnswer, RequestSquadLeave, SquadInvite, SquadChanged, RequestSetMouseTurn. Server boots 35 modules, client 55, 0 problems.
- Studio test notes: screen_capture shows a blank 3D view during Play while Studio is behind other windows (not a game bug). A server execute_luau that waits more than ~20 s returns "Target is not reachable" but the code still runs; keep server calls short and wait from the client.
- Not done from the notes: make the UI look cooler and less generic, make the lobby clearer (left rail is packed, nothing more).

Latest (2026-12-12): Map 3 art rebuilt in the Carnival's voxel style after Charlie's note ("build map 3 in blender voxel like the rest ... keep exact style and shape size of pixels in other map"). The first try (plain blocks voxelized at 1 stud) is gone. Built, tested in Studio and published.
- tools/blender/make_greenhouse.py now AUTHORS the map with make_carnival.py's engine (imported): 0.5 stud cells for the map, 2 for the ground, 0.25 for small things, 0.1 for the Gardener; three tones per colour, painted bricks, planks, rust, leaf clumps. 68 meshes, 188,572 triangles. Previews: tools/blender/render_greenhouse.py writes art/renders/greenhouse.
- Files: art/blender/greenhouse/{greenhouse,greenhouse_portal,gardener}.blend, art/glb/greenhouse/{greenhouse_a,greenhouse_b,greenhouse_portal,gardener}.glb + greenhouse.json. Same files in the main project art folder (Desktop/Paranormal Pets/art), the only folder approved for uploads in Studio's MCP Permissions.
- Model assets on Charlie's account (Deegsdestroyer3000): Greenhouse A 82919808359177, Greenhouse B 73340048731626, Portal 114372405146671, Gardener 104987980111019. The three from the first try (127754900605250, 98097074354022, 119686407846163) are no longer used; only the Creator Dashboard can remove them.
- In Studio: ServerStorage.GreenhouseMeshes holds the four imports. GreenhouseArt.apply() builds the collision parts and the rig, then applyMeshes() places the meshes (table MESHES, generated from greenhouse.json) and hides every plain part except the glass, the cart's disc, the portal pane and sign. Glow meshes (*_Glow_hex) are Neon. Each vine wall has its own mesh inside its model, so VineController shrinks it; hidden blocks stay hidden (VineController change).
- The layout lives twice: the collision parts in GreenhouseArt_module.luau and the art in make_greenhouse.py (HEDGES, VINES, BEDS and so on). Change both together.
- To change the art: edit make_greenhouse.py (or a .blend), export, upload the .glb as a new Model, swap it into ServerStorage.GreenhouseMeshes (mesh names must stay the same), update MESHES if sizes moved, run GreenhouseArt.apply().
- Not judged yet: the greens look bright under the greenhouse's night lighting; tune the lighting or the leaf colours after Charlie looks.
- Still borrowed: the greenhouse pets (no new pets or pet pictures were made).

Latest (2026-12-12): overhaul batch 9 (Map 3, the Overgrown Greenhouse and the Gardener) is built, tested in Studio and published. The five-part overhaul job (review, clean-up, fun, story, Map 3) is done; what is left is the leftovers list and the launch items.
- Map id "Greenhouse" (Config/Progression: 8 stars to unlock, quota 200). Its numbers are in Config/Greenhouse. World origin (3000, 0, 0): Workspace.Map3.Greenhouse; the lobby portal is Workspace.Map3.LobbyPortal.
- The map, the portal and the Gardener rig are first built as Parts by ServerStorage.GreenhouseArt (repo: tools/blender/GreenhouseArt_module.luau), apply() / revert(); see the entry above for the Blender meshes on top.
- Land maps are now a table: Pets/MapPlaces.Land (Carnival, Greenhouse). A fourth land map is one more row plus its art, its Config/Expedition counts and its monster.
- New server service Pets/GardenerService (her brain, the lanterns, the vine walls) and client controller Pets/VineController. Server boots 33 modules, client 50.
- Her live model is still named "Lamplighter" with Monster = "Gardener" and she publishes LamplighterState, so the "!" mark, steps, speech bubbles and HUD line work unchanged. States: Patrol, Investigate (walking to a lantern), Chase, Search (carrying a lantern home), Catch.
- Cages in the five vine nooks use FixedFacing markers so the lock faces the way in.
- Studio test note: a script that PivotTos the dog onto a portal twice can drag it back to the lobby after it has entered. Pivot once. After the results card the dog goes straight into the next night on the same map (ExpeditionService "go again").
- Not done: a .blend for the greenhouse and Gardener, pets of its own, its own music, the ghost messages still say "boat", a carried lantern does not show on the Gardener's hand in a nice pose (it is welded under her right arm).

Latest (2026-12-12): overhaul batch 8 (the new story) is built, tested in Studio and published. Next: batch 9 (Map 3, the Overgrown Greenhouse and the Gardener).
- The story is in STORY.md (it replaces story-script.md). Every story line is in Config/Story; the intro and Old Wick's how-to lines are in Config/Intro.
- New client controller Pets/StoryController (the monsters' speech bubbles). The client now boots 49 modules.
- Old Wick's memories need no saved data: memory N is earned by N finished nights (Pets.Runs).
- Studio note: screen_capture does not draw BillboardGuis with AlwaysOnTop (Old Wick's bubble, the monsters' bubbles). They do show in the real game. To see one in a capture, turn AlwaysOnTop off on a copy.
- Not built: the ending (see STORY.md), a memories page in the Pet Book, the Gardener.

Latest (2026-12-12): overhaul batch 7 (the first five minutes on a phone) is built, tested in Studio's iPhone 13 layout and published. Next: batch 8 (the new story).
- First night: Config/Lamplighter.FirstNightSafeSeconds and FirstNightAfterRescue. ExpeditionService ends the calm at the first rescue (LamplighterService.endSafeIn).
- Config/Carry.GrabRange is 9 (was 7.5). CarryController sets the Player attribute GrabReady; GuideController reads it.
- CreatureService: a pet lying on the part named "Sea" goes back to where its carrier last stood on land, else to its Home.
- Phone testing: Studio device simulator, iphone_13. Mouse x for HUD buttons = AbsolutePosition + 47 (the notch inset).
- Known, not fixed: rowing to the lighthouse takes about 40 s of holding the stick with nothing to do (Charlie chose the start-dock start on 2026-12-11); Sprint and Row show behind the results card.

Latest (2026-12-12): overhaul batch 6 (pets worth keeping, coins worth saving) is built, tested in Studio and published. Next: batch 7 (the first five minutes on a phone).
- Pet names: Config/PetNames (a fixed list, nothing is typed, so no text filter is needed; never reorder it, saved data keeps the position). Saved in Pets.Names. Remote RequestNamePet.
- Daily cuddle: Config/PetGrow.Cuddle. Saved in Pets.CuddleDay. The prompt is made by ShowcaseService on each plot's Ground.
- Studio test hook: Player attribute StudioPets = "SheetPup,MothBunny" marks pets as rescued.
- Not built, on purpose: decorations for the pet home (needs new Blender art), typed pet names (needs the text filter and is a moderation risk for this age).

Latest (2026-12-12): overhaul batch 5 (a reason for every night) is built, tested in Studio and published. Next: batch 6 (pets worth keeping, coins worth saving).
- The Moon Week now sets the kind of night: Config/Expedition.Week.Themes (night 2 Golden, 3 Fog, 4 Red Moon, 5 Full Moon). The star goal level is the week night, not the streak. A night with no star is played again (Config/Progression.Streak.KeepOnFail).
- Push your luck is switched off and its button is gone (ExtrasService.startNight always returns 0). The Role rail button is gone; roles are still picked inside the Doghouse from night 15.
- Studio test hook: set Player attribute StudioWeekNight (1..5) from the server before stepping into a portal.
- Not tested: the fog being put back after a Fog Night ends (read, not watched), Red Moon and Full Moon nights (same code path as Golden).

Latest (2026-12-12): overhaul batch 4 (the Ringmaster rebuild) is built, tested on Carnival nights in Studio and published. Next: batch 5 (a reason for every night).
- Ringmaster numbers: Config/Lamplighter.Ringmaster.Music (ProwlSpeed, NearNotice, LockCounts, Freeze range, FakeChance, FakeAfter). "Moving" in the silence means steered (Humanoid.MoveDirection) and faster than MoveSpeed, or working a lock; being pushed by him does not count.
- Not tested live: the lock rule (CageService.isWorking) was read, not played. Worth a look in Charlie's playtest.
- Test trick: Workspace attribute RunRookie can be set false from the server in Studio play to get non-rookie rhythm; user_keyboard_input holds W to walk the dog (turn the device simulator off first).

Latest (2026-12-12): overhaul batch 3 (one screen language, phone first) is built, checked on an iPhone 13 screen in Studio on both maps, and published. Next: batch 4 (the Ringmaster rebuild; all three design calls are approved: Ringmaster keeps "freeze when the music stops", the story is "grown-ups who could not let go", Map 3 is the Overgrown Greenhouse). Charlie's standing word (2026-12-12): all calls are approved for every batch, keep building and publishing without stopping to ask.
- Every screen message goes through Shared/UI/HudLine (channels and priorities in Config/HudLayout.Lines). Do not add a new label for words on the night HUD: add a channel.
- Button rule (Config/UISkin.RailButton and the comment above it): purple opens a menu, gold is the main thing or spends coins, green is yes, red is close, teal is the dog's actions. Button words are always Fredoka; the pixel font is for titles.
- Every window is listed in Config/HudLayout.Windows so HudLayoutController fits it to the screen. A new window must be added there.
- Studio test hook: in Studio play, set the attributes StudioNights (finished nights) or StudioCoins on your Player from the server to open the later menus (FormService, Studio only).
- Sync helper: tools/sync/mkedits.py prints line edits (repo vs HEAD) to run in Studio; tools/sync/sums.py checks them.
- Left from this batch for later: seven side buttons in the lobby is still a lot (Push your luck and Role belong inside the Doghouse or at the portal: batch 5); the Book and Settings buttons still show during a night; the Doghouse rows still draw stars as "*" and "-"; the send-to-boat verb is still in the code, switched off in Config/Expedition.Bank.RemoteBankRange; the kit's unused screens and "[Net] has no handler" warnings; a z-fighting sweep.

Latest (2026-12-12): overhaul batch 2 (walk every path) is built, checked on real nights on both maps and saved in Studio (place version 177, not published: publish is Alt+P in Studio). Next: batch 3 (one UI language, phone first). Map work from this batch lives in the Studio place only, not in the builders or Blender files, so do not rerun a map builder over it without carrying these over (old markers are kept in ServerStorage.OldSpawns_v163):
- Lighthouse monster route: 23 points in Workspace.Spawns.Lamplighter (table in CHANGELOG). Placed for Config/Lamplighter.PatrolArrive = 1.5. Check any new route with a body-width sweep (his root box is 2.7 wide) before a play test: the stuck check teleports him past a blocked leg after 5 seconds, which hides a bad route.
- Lighthouse path helpers under Workspace.Map: PathfindingLinks Link_Stairs (Yard.StairRamp) and Link_Ramp2 (House.Lighthouse.Ramp2), and invisible no-go volumes (label "NoGo", only his paths pay for it): NoGo_UnderRamp2, NoGo_Rail x2 on the Ramp1 handrails, NoGo_Door1/2/3 _W/_E at the door jambs on stories 1 to 3. A no-go volume must have CanTouch on (CanQuery off) or the path finder ignores it.
- Lighthouse deck cage spots L05 to L09 sit 3.5 studs off the balcony wall, turned along their wall, attribute FixedFacing = true (CageService.lock then keeps that facing and snugs the cage to the wall).
- Carnival: route 18 points (Spawns.Patrol), 37 invisible GapFill colliders in Colliders (attribute Batch = "overhaul2") that close gaps under 3 studs a dog could wedge in, cage spots K03 K05 K07 K08 K09 K10 K14 K16 K17 K20 and treasure spot F05 moved a few studs clear of props.
- For Blender / a later art pass (cannot be fixed from Studio, the art is merged meshes): the canopy post dead centre at the top of the train platform ramp (-1500,113); treasure spot F10 sits inside the fortune booth, reachable only through its east doorway; treasure spots F02 and R08 need a small hop (bumper floor lip, ring curb).
- Map rule for Map 3: never centre a ramp, a stair or a door on the world x = 0 line. Roblox builds no walkable navmesh on a slope there and ignores the agent radius at door jambs there (found on the Lighthouse, whose tower axis is x = 0).

Latest (2026-12-11): the v163 overhaul has started (lead designer job: full playtest review, then 9 batches). Review doc: https://claude.ai/artifact/RbgyKjGmR9jBEv71NMmuu5. Batch 1 (stop the bleeding: revive outside cages, RUN! clears, no sight through floors, cages open off screen, camera fade, Next night / Go home, rescue words, Long Reach cut) is built and checked in Studio play (see CHANGELOG). Next: batch 2 (walk every path, monster routes), 3 (one UI language), 4 (Ringmaster rebuild), 5 to 7 (a reason for every night, pet depth, first 5 minutes), 8 (story), 9 (Map 3).

Latest (2026-12-12): v157 playtest fixes published (place v163): dock/ring collision, ~20 checked crate spots per map with rotation, rebuilt shipwreck island, 1-stud sea stacks, drifting pixel water (see CHANGELOG).

Latest (2026-12-11): come back + freeze + friends + coin sinks on branch claude/lamplighter-cone: daily gifts and Pet of the Week, the Ringmaster's "music stops, freeze!", a lobby Friends panel with Join and a Pack bonus, growing pets, snacks and coin cosmetics. Installed and saved in Studio; publish waits on Charlie (see CHANGELOG).

Latest (2026-12-11): v135 review build, Batch 1 (phone pass) v138 and Batch 2 (first night: Row prompt, free first star, squad-size goals, Next night, kid words) v141 and Batch 3 (monster feel: Caught! beat, thin chase edge, top-floor start, chase lunge, indoor camera) v142 and Batch 4 (art polish: voxel lanterns, soft beam, carnival hidden from the sea, colliders, duplicates, lighting, one clock) v144 and Batch 5 (first pet follows, paw trail, star pet, badge hooks) v145 and Batch 6 (Ringmaster at the carnival with a safe ring, send verb and bark noise cut, Combos/Roles at night 15) v147 and Batch 7 (Pawprint Hollow: your rescued pets wander your lobby plot) v148 published (see CHANGELOG). The v135 review build is done except launch items, the Howl button and the kit remotes.

Latest (2026-12-11): light cone, friend rescue by carrying the spirit, Moon Week chained nights, hide barrels removed, on branch claude/lamplighter-cone (on top of the simplify pass claude/project-thread-bf3rry; see CHANGELOG).

Latest (2026-12-11): built for the core kid (one unlock per night, 3 phone buttons, goal bar, "pets" not "spooks") on branch claude/project-thread-bf3rry, based on v123 (see CHANGELOG).
Latest (2026-12-11): pets pass on branch claude/project-thread-vyr2jv (on v123): 14 new Blender pets, Moonlit/Rainbow variants of every pet, Legendary rarity, per-map pets, 4 new cage styles by rarity (see CHANGELOG, PETS_INSTALL.md). Not installed yet.
Latest (2026-12-11): spook cages you unlock vault-style + real-size spooks + playtest UI/camera fixes on branch claude/project-thread-xullcj (see CHANGELOG).
Latest (2026-12-11): story script + first-join intro cutscene on branch claude/project-thread-79y1nx (Pets/IntroController, Config/Intro; see CHANGELOG). Before that: declaudify pass on branch claude/project-thread-du6nwq (quieter world markers, shorter words, carry chip; see CHANGELOG). Before that (2026-12-09): voxel UI overhaul on branch claude/project-thread-1t9bxu (Config/UISkin ids to fill after the image upload). Before that: the lighthouse is rebuilt as 3 stories with a spinning lamp, a lobby portal and a far start dock (see CHANGELOG).
Latest (2026-12-11): new-player onboarding (unlock ladder in Config/Onboarding, tips, first catch, phone buttons; NEW_PLAYER_TEST.md) on branch claude/project-thread-v06ve5, merged with the fun pass (jackpot creature, mid-air catch bonus, star pay, flying coins, "?"/"!" over the Lamplighter, hiding barrels, sound slots) after the declaudify pass on branch claude/project-thread-du6nwq (quieter world markers, shorter words, carry chip; see CHANGELOG). Before that (2026-12-09): voxel UI overhaul on branch claude/project-thread-1t9bxu (Config/UISkin ids to fill after the image upload). Before that: the lighthouse is rebuilt as 3 stories with a spinning lamp, a lobby portal and a far start dock (see CHANGELOG).

Current batch: 10 - Polish and exploit tests (movement guard, teleport and spam tests built; waiting on Charlie's playtest). MVP batches are all built.

Last finished: Batch 1 - Dog controller (playtested in Studio 2026-12-08: walk 16, sprint 24, 5 s stamina, jump, camera, bark with no sound yet). Batch 0 closed with it.

Feel Gate: after Batch 3 playtest

Open decisions:
- Decided: sprint stamina is predicted on the player's screen and corrected by the server (Charlie, 2026-12-08).
- Decided: carrying is mouth only. Any dog can grab any item; Heavy just slows you more (Charlie, 2026-12-08).
- Decided by default (Batch 4): carrying an item into the van zone banks it automatically; switch with Config/Expedition.Bank.Mode.
- Decided (Charlie, 2026-12-08): a caught dog drops what it carries where it was caught.
- Decided by default (Batch 6): the run ends right away when every player is a ghost.
- Decided by default (Batch 7): banking a creature unlocks its Form for the whole squad; coins are saved (EconomyService, RunShare) for a later shop.
- Decided by default (Batch 8): a Settings button next to Book holds Reduce Flashing; if the GL1TCH timer runs out, the Kitten's holder becomes a ghost.
- Decided (Charlie): Claude makes the art; Forma if good, else Blender. Forma and Blender aren't connected here, so the blocky art is built by the builders.
- Open: OK to spend ForgeGUI credits generating the sounds (bark, footsteps, music...)? Needed for the Config/Audio ids.
- Decided (Charlie): the placeholder weight/slowdown percentages are final. Sounds wait until later; no ForgeGUI spend yet.
- Does the Forma dog's part list and sizes match the placeholder rig (see README, "Dog rig contract")? If Forma's dog is a different size, change `Config/Dog.HipHeight` and builder 20 together.
- Pick a bark sound id (Config/Dog.Bark.SoundId). The bark is silent until then.

Notes:
- Game code lives in `games/paranormal-pets/src`, laid over the vault's starter kit (`kit/src`). Config modules are in `ReplicatedStorage/Shared/Config` (the kit's Config folder), not a separate `ReplicatedStorage/Config`.
- This is the game's own repo. The starter kit in `kit/` was copied from Julian's vault; game work lives only here.
- The Studio place is the Roblox experience "Paranormal Pets" (place 94341434335507), private to Charlie and collaborators.
- Studio's MCP is not connected to Claude on Charlie's PC; installs so far were done by inserting a model file and running the command bar.
- Every session: read this file first, build one batch, update this file and CHANGELOG.md, stop.

## 2026-12-11 v129 hotfix
- v125-v127 servers never booted: ReplicatedStorage.Remotes was missing RequestSetMusic and RequestSetSfx (simplify pass added them to Shared/Game/Remotes). Portals did nothing. Added both in Studio. After any change to Remotes, re-run kit/tools/build_remotes.luau before publishing, and check the console says "[Boot] server booted".
- Z-fighting: 39 map parts sharing a face with a different-colour part were moved 0.04 studs, and the 106 Neon *Glow* meshes in Map and Map2 were lifted 0.03 and widened 0.04 (attribute ZNudged). Studio-only change (map art isn't in git).

## v131 (2026-12-11): Charlie's v129 playtest list + new danger
- Lamplighter roams the whole map every 22-34s (toward far loud noises, else near a random dog), is 10% shorter, pathfinds with a smaller agent, sidesteps when stuck (Config/Lamplighter Roam, ModelScale, Path).
- Ghost eel (Config/SeaEel, SeaEelService, SeaEelController): a ring warns for 3s under a dog at sea level or on the shipwreck rock, then it leaps; anyone still in the ring drops what they carry and is bumped. Off on the rookie night.
- Pets in the world are 1.3x (Creatures.WorldScale).
- Next night: the server now waits for the respawn and re-enters the same map (it entered too early before).
- Studio-only: TestDog moved to ServerStorage.RemovedDev; roof colliders on; roof/boat/island z-fight nudges; sea stacks are voxel blocks in Map.Yard.SeaStackArt (old Slate stacks invisible colliders).
- v133: night 1 starts at the normal start dock again (Onboarding.Rookie.StartAtLighthouse=false); catwalk beside the lighthouse dock walkable (Studio: Colliders.Catwalk widened to 10 to match the art, inner rail moved to x -6.8).
- v135: nobody walks on water (Sea collision group, Water path cost; dogs in the sea climb back aboard, he goes back to his route); map art solid (island, wreck, basement deck, pier, buoys, tentacles, voxel sea stacks); new plank bridge Map.SeaExtras.IslandBridge (deck under the lighthouse to the island jetty); night tips were blank chips (VoxelUI forced chip labels now mirror their text).
