# Changelog

## Batch 2 - Grab and dangle (2026-12-08)

BATCH REPORT - Batch 2: Grab and dangle

Built:
- Grab and drop. PC: E. Gamepad: Y. Phone: a Grab button that turns into Drop while your mouth is full. You grab the nearest free item within 6 studs of your mouth.
- The server decides every grab (your rule: the client asks, the server decides). It refuses a grab when the item isn't real or is already taken, your mouth is full, you grab again within 0.35 s, you move faster than 40 studs/s, or the item is more than 6 studs from your mouth.
- The item hangs from the Jaw on its own BallSocketConstraint, so it swings as you run. The swing and twist limits are in `Config/Carry.Dangle`. The server hands you control of the item's physics so the swing is smooth on your screen.
- Heavier items slow you down and lower your jump. Placeholder numbers: Light 95% speed, Medium 85%, Heavy 70% (jump 100%, 85%, 60%). Your screen and the server use the same numbers, so there's no rubber-banding.
- A full mouth blocks barking and grabbing.
- Dropping, dying, respawning or leaving lets go of the item. A normal drop nudges it forward.
- Gray-box stand-ins for the 4 creatures and 4 relics, sized by weight class (Light small, Heavy big), plus a row of loose test copies on the test map.
- A grab rules test (12 checks) and more config checks (48).

Files: `Shared/Pets/CarryRules.luau` (+ `Tests/CarryRules.spec`), `Config/Carry.luau`, `Services/Pets/CarryService`, `Controllers/Pets/CarryController`, `DogService` and `DogController` (slowdown), builders `60_placeholder_items` and `40_dog_hud` (Grab button).

How to test (Studio, after the Batch 0 and 1 steps):
1. Run `builders/40_dog_hud.luau` again (adds the Grab button), then `builders/60_placeholder_items.luau`. Save.
2. Press Play. Eight gray boxes sit in a row 15 studs in front of you. The small ones are Light, the medium ones Medium, the big ones Heavy (Pumpkin Hound and the Grandfather clock).
3. Walk up to a small one and press E. It should hang from the dog's jaw and swing as you turn and run. Press E again to drop it.
4. Grab a small box, then a big one: with the big one you should feel clearly slower and jump lower. F (bark) should do nothing while your mouth is full.
5. Try to grab something from far away (phone or PC): nothing happens.
6. Two players: one grabs a box. The other should see it hang from the first dog, and can't grab it.

Known issues:
- Not run in Studio yet. Outside Studio: strict types (only the 2 old kit warnings), 35 specs, both new builders twice in the fake Studio.
- The slowdown numbers are placeholders (see STATUS.md open decisions).
- Item physics is the first thing the Feel Gate checks: if the swing feels floaty or twitchy, tune `Config/Carry.Dangle`.
- `Config/Carry.Dangle.RopeLength` was removed: a BallSocketConstraint hangs straight from the mouth point and has no length.
- No glowing outline on the nearest item yet (Parking Lot).

Not done: nothing slipped. Tossing and catching are Batch 3.

Parking Lot: an outline on the item you're about to grab; a "carrying" icon; sound for grab and drop.

Next batch: Batch 3 - Toss, catch and panic. Decide first: can you catch a toss with your mouth only, or by walking into the item? (Recommended: mouth only, within a short window, as the prompt says.)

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
