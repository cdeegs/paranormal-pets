--!strict
-- 30_dog_character: EDIT-TIME BUILDER for Paranormal Pets (Batch 1). Run in Studio EDIT mode after 20_placeholder_dog,
-- then save. It makes every player spawn AS the dog:
--   * copies ReplicatedStorage.Models.Animals.Dog to StarterPlayer.StarterCharacter (the name Roblox looks for)
--   * makes the authored bark Sound at ReplicatedStorage.Assets.Sounds.Game.Bark (set its SoundId in Studio, or put the
--     asset id in Config/Dog.Bark.SoundId). Empty SoundId = a silent bark.
-- Idempotent: it replaces StarterCharacter only if that is a Placeholder dog (Placeholder = true), and never touches an
-- existing Bark sound. No scripts, no waits.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local created = 0

-- Returns the child with this name, or errors with a clear message if an earlier builder has not run.
local function need(parent: any, name: string): any
	local child = parent:FindFirstChild(name)
	assert(child, `[30_dog_character] {parent:GetFullName()}.{name} is missing: run 10_pets_layout and 20_placeholder_dog first`)
	return child
end

-- Returns the child folder with this name, making it first if needed.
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

local dog = need(need(need(ReplicatedStorage, "Models"), "Animals"), "Dog")
local existing = StarterPlayer:FindFirstChild("StarterCharacter")
if existing == nil or existing:GetAttribute("Placeholder") == true then
	if existing then
		existing:Destroy()
	end
	local copy: any = dog:Clone()
	copy.Name = "StarterCharacter"
	copy.Parent = StarterPlayer
	created += 1 + #copy:GetDescendants()
else
	warn("[30_dog_character] StarterPlayer.StarterCharacter is not a placeholder; left it alone")
end

local assets = folder(ReplicatedStorage, "Assets")
local sounds = folder(assets, "Sounds")
local gameSounds = folder(sounds, "Game")
if gameSounds:FindFirstChild("Bark") == nil then
	local bark: any = Instance.new("Sound")
	bark.Name = "Bark"
	bark.Volume = 0.8
	bark.RollOffMaxDistance = 80
	bark.Parent = gameSounds
	created += 1
end

print(`[30_dog_character] {created} instances. Players now spawn as the dog. Save the place.`)
return `30_dog_character: {created} instances`
