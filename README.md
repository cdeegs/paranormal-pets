# Paranormal Pets

All-ages co-op extraction game: blocky animals sneak into a haunted house in squads of up to 4, carry spooky-cute creatures and relics back to the van in their mouths, and dodge the Lamplighter. Full plan and rules: [BUILD_PROMPT.md](BUILD_PROMPT.md). Where we are: [STATUS.md](STATUS.md). What changed: [CHANGELOG.md](CHANGELOG.md).

## Layout
`games/paranormal-pets/` is laid over the starter kit (`kit/src`) file by file. Only files that differ live there. The kit was copied from Julian's roblox-studio-vault; its `.md` docs link to vault notes that aren't in this repo.

| Path | What |
|---|---|
| `games/paranormal-pets/src/ReplicatedStorage/Shared/Config/` | Dog, Carry, Creatures, Relics, Lamplighter, Expedition, Safety: every tunable number |
| `games/paranormal-pets/src/ReplicatedStorage/Shared/Game/Remotes.luau` | The game's remotes (merged into the kit's one registry) |
| `games/paranormal-pets/src/ReplicatedStorage/Shared/Game/Tests/` | Config test |
| `games/paranormal-pets/src/ServerScriptService/Services/Pets/` | Game services (server decides everything) |
| `games/paranormal-pets/src/StarterPlayer/StarterPlayerScripts/Controllers/Pets/` | Game controllers (input and effects only) |
| `games/paranormal-pets/src/ServerScriptService/Main.server.luau`, `.../Main.client.luau` | Kit boot files with this game's ORDER |
| `games/paranormal-pets/builders/` | Edit-time builders: 10 folder layout, 20 placeholder Dog, 30 dog as player character + bark sound, 40 dog HUD, 50 kit UI pieces the boot waits for, 60 gray-box test items, 70 effects (noise ring), 45 run HUD, 80 yard + van + house + spawn markers, 90 Lamplighter, 55 Forms UI, 56 Settings UI |

## Install into Studio
1. New place (Baseplate). Install `kit/src` and then `games/paranormal-pets/src` on top (same paths; this game's files win). With the Studio MCP connected, ask Claude to do it; `python -I -X utf8 kit/tools/check.py order` gives the install order.
2. Insert ProfileStore (MadStudioRoblox) at `ReplicatedStorage/Packages/ProfileStore`.
3. Edit mode, command bar, in order: `kit/tools/build_remotes.luau`, the kit UI builders `kit/builders/ui/10_hud`, `20_templates`, `30_screens`, `31_screens`, then `games/paranormal-pets/builders/10_pets_layout.luau`, `20_placeholder_dog.luau`, `30_dog_character.luau`, `40_dog_hud.luau`, `50_kit_authored.luau`, `60_test_items.luau`, `45_run_hud.luau`, `70_effects.luau`, `80_house.luau`, `90_lamplighter.luau`, `55_forms_ui.luau`, `56_settings_ui.luau` (same folder). Save the place.

## Dog rig contract (for the Forma model)
The dog faces -Z. Parts and sizes in studs (placeholder): Body 2 x 1.6 x 3.2, Head 1.6 x 1.5 x 1.6, Jaw 1.2 x 0.4 x 1.0, Leg_FL/FR/BL/BR 0.5 x 1.2 x 0.5, Tail 0.3 x 0.3 x 1.0, plus an invisible HumanoidRootPart the size of the Body.
Joints (Motor6D, Part0 -> Part1): Root (HumanoidRootPart -> Body), Neck (Body -> Head), Jaw (Head -> Jaw, hinge at the jaw's back top edge), Leg_* (Body -> leg, at the top of each leg), Tail (Body -> Tail, at its base). The Jaw carries `MouthAttachment` at its front tip. Humanoid RigType R15, HipHeight 1.2 (`Config/Dog.HipHeight`).
To swap in Forma art: keep the names, replace each part with a MeshPart of about the same size, and set `Placeholder` to false on the Dog model so builder 20 never overwrites it.

## Check outside Studio
Download the Luau tools (`luau`, `luau-analyze`) from github.com/luau-lang/luau releases, then:
```
LUAU_BIN=<folder with luau + luau-analyze> python -I -X utf8 kit/tools/check.py --game games/paranormal-pets
```
The kit has 2 known new-solver warnings in `PassService.luau` on the newest Luau; everything else is green.
