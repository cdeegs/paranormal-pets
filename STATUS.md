# STATUS

Current phase: 1 (MVP)

Current batch: 3 - Toss, catch and panic (code done; waiting on a Studio playtest)

Last finished: Batch 2 (code). Batches 2 and 3 close once their "How to test" steps pass in Studio. See PLAYTEST_GUIDE.md.

Feel Gate: not yet

Open decisions:
- Weight slowdown numbers are placeholders (Light 95%, Medium 85%, Heavy 70% of your speed). Charlie has numbers in an earlier spec chat that this project can't read: send them and they go in `Config/Carry.Weights`.
- Decided: any dog can grab anything; heavier items slow you down. Catching is mouth only (Charlie, 2026-12-08).
- Decided: sprint stamina is predicted on the player's screen and corrected by the server (Charlie, 2026-12-08).
- Does the Forma dog's part list and sizes match the placeholder rig (see README, "Dog rig contract")? If Forma's dog is a different size, change `Config/Dog.HipHeight` and builder 20 together.

Notes:
- Game code lives in `games/paranormal-pets/src`, laid over the vault's starter kit (`kit/src`). Config modules are in `ReplicatedStorage/Shared/Config` (the kit's Config folder), not a separate `ReplicatedStorage/Config`.
- This is the game's own repo. The starter kit in `kit/` was copied from Julian's vault; game work lives only here.
- Nothing has run in Roblox Studio yet. The Studio steps need Charlie's computer.
- Every session: read this file first, build one batch, update this file and CHANGELOG.md, stop.
