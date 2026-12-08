--!strict
-- 10_pets_layout: EDIT-TIME BUILDER for Paranormal Pets (Batch 0). Run once in Studio EDIT mode (command bar, or
-- Studio MCP execute_luau), then save. It makes the empty folder layout every later batch fills in.
-- Idempotent: it only creates folders that are missing and never deletes or moves anything. No scripts, no waits.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local created = 0

-- Returns the child folder with this name, making it first if it doesn't exist yet.
local function folder(parent: any, name: string): any
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local made: any = Instance.new("Folder") -- EDIT-TIME ONLY: saved into the place
	made.Name = name
	made.Parent = parent
	created += 1
	return made
end

-- Workspace: the world. Map holds authored geometry; Live holds things the server spawns during a run.
local map = folder(Workspace, "Map")
folder(map, "Yard") -- the small hub yard with the van (Batch 4)
folder(map, "House") -- the one-floor haunted house, about 6 rooms (Batch 4)
folder(map, "TestMap") -- the flat test map for Batch 1 to 3
local spawns = folder(Workspace, "Spawns")
folder(spawns, "Creature") -- Parts tagged by room, where creatures can appear (Batch 4)
folder(spawns, "Relic")
folder(spawns, "Lamplighter") -- patrol points (Batch 5)
folder(spawns, "Glitch") -- where the GL1TCH Kitten can appear (Batch 8)
local live = folder(Workspace, "Live")
folder(live, "Items") -- creatures and relics in this run
folder(live, "Pings") -- ghost ping markers
folder(Workspace, "PetsDev") -- test-only models (TestDog); safe to delete before publishing

-- ReplicatedStorage: models the client may need to see or clone for effects.
local models = folder(ReplicatedStorage, "Models")
folder(models, "Animals") -- the Dog rig (builder 20) and later animals
folder(models, "Creatures") -- one model per Config/Creatures Id
folder(models, "Relics") -- one model per Config/Relics Id
folder(models, "Forms") -- Form skins (Batch 7)
folder(models, "Effects") -- poof, noise ring, ping marker

-- ServerStorage: things only the server clones.
local server = folder(ServerStorage, "Pets")
folder(server, "Lamplighter")

print(`[10_pets_layout] {created} folder(s) created. Save the place.`)
return `10_pets_layout: {created} folder(s) created`
