# Changelog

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
