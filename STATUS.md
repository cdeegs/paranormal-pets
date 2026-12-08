# STATUS

Current phase: 1 (MVP)

Current batch: 8 - GL1TCH event & Reduce Flashing (code done, checks green, not yet run in Studio; waiting on Charlie's playtest)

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
- Next decision (Batch 9): are the Forma dog and creature files ready to drop in (ReplicatedStorage.Models, keep the named parts)?
- Weight/slowdown percentages are placeholders until Charlie pastes his spec numbers.
- Does the Forma dog's part list and sizes match the placeholder rig (see README, "Dog rig contract")? If Forma's dog is a different size, change `Config/Dog.HipHeight` and builder 20 together.
- Pick a bark sound id (Config/Dog.Bark.SoundId). The bark is silent until then.

Notes:
- Game code lives in `games/paranormal-pets/src`, laid over the vault's starter kit (`kit/src`). Config modules are in `ReplicatedStorage/Shared/Config` (the kit's Config folder), not a separate `ReplicatedStorage/Config`.
- This is the game's own repo. The starter kit in `kit/` was copied from Julian's vault; game work lives only here.
- The Studio place is the Roblox experience "Paranormal Pets" (place 94341434335507), private to Charlie and collaborators.
- Studio's MCP is not connected to Claude on Charlie's PC; installs so far were done by inserting a model file and running the command bar.
- Every session: read this file first, build one batch, update this file and CHANGELOG.md, stop.
