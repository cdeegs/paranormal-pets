# Installing the pets pass (new pets, variants, cages)

Branch `claude/project-thread-vyr2jv` (based on v123, `claude/extraction-first-minutes`). Studio, Edit mode, place opened fresh.

1. **Code**: install the branch's `games/paranormal-pets/src` the usual way. No new Remotes (running `kit/tools/build_remotes.luau` is still safe). Don't re-run builders `60_test_items` or `90_lamplighter`.
2. **Pets**: Avatar/3D Importer, import `art/glb/pets/pets_all.glb` into ServerStorage, rename it `PetArt`. Command bar: run `tools/blender/pets_template.lua`. It prints `[pets] 48 pet templates made, ... missing art: none` and fills `ReplicatedStorage.Models.Creatures` (the first four rigged pets are kept). Drop one copy into the Workspace: it should face the same way as the Sheet Pup. If it faces backwards, set `FLIP = true` at the top of the script and run it again.
3. **Cages**: import `art/glb/cages/cages_all.glb` into ServerStorage, rename it `CageArtStyles`. Run `tools/blender/cages_template.lua`. It makes `ReplicatedStorage.Models.Cage_Crate`, `Cage_Circus`, `Cage_Crystal`, `Cage_Golden` (the old `Cage` stays as the Rare cage).
4. **Portraits**: upload `games/paranormal-pets/art/ui/pp_pets2.png` (Asset Manager) and paste its image id into `Config/UISkin` `Ids.pets2`.
5. Quick look (F2 admin panel lists every pet as a skin; start a night at the lighthouse and one at the carnival to see the new pets in their cages). Save, publish.

Edit the art: open `art/blender/pets/<Id>.blend` or `art/blender/cages/<Style>.blend` in Blender, or change `tools/blender/make_pets.py` / `make_cages.py` and run them again (`python -I tools/blender/make_pets.py -- .`), then re-import and re-run the template script. Previews: `python -I tools/blender/render_pets.py -- .` writes `art/renders/pets/` (sheets for review) and the portrait sheet.
