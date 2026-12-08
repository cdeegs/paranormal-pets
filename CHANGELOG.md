# Changelog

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
