# STATUS

Current phase: 1 (MVP)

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
