--!strict
-- SoundController: SoundController.play("Click"). Names come from Config/Sounds; each points at an AUTHORED Sound under
-- ReplicatedStorage/Assets/Sounds (SoundId set in Studio). Played with SoundService:PlayLocalSound, so overlapping
-- plays need no clones. Volume x the player's Sfx setting, small pitch jitter, MinGap against hover spam.
-- Missing authored sounds are a boot error listing every missing path (the sounds that exist still play).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SoundsConfig = require(ReplicatedStorage.Shared.Config.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)
local DataController = require(script.Parent.DataController)

local SoundController = {}

local sounds: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local rng = Random.new()

local function find(root: Instance, path: string): Instance?
	local node: Instance? = root
	for _, part in string.split(path, "/") do
		if node == nil then
			return nil
		end
		node = node:FindFirstChild(part)
	end
	return node
end

function SoundController.play(name: string)
	local def = SoundsConfig.Defs[name]
	local sound = sounds[name]
	if def == nil or sound == nil then
		return
	end
	local now = os.clock()
	if def.MinGap and now - (lastPlayed[name] or -math.huge) < def.MinGap then
		return
	end
	lastPlayed[name] = now
	local settings = DataController.Get("Settings") :: Types.Settings?
	sound.Volume = def.Volume * (if settings then settings.Sfx else 1)
	local jitter = def.PitchJitter or 0
	sound.PlaybackSpeed = 1 + (if jitter > 0 then rng:NextNumber(-jitter, jitter) else 0)
	SoundService:PlayLocalSound(sound)
end

function SoundController.Init(_self: any)
	local root = find(ReplicatedStorage, SoundsConfig.Folder)
	local missing: { string } = {}
	for name, def in SoundsConfig.Defs do
		local inst = if root then find(root, def.Path) else nil
		if inst ~= nil and inst:IsA("Sound") then
			sounds[name] = inst :: Sound
		else
			table.insert(missing, `{SoundsConfig.Folder}/{def.Path}`)
		end
	end
	if #missing > 0 then
		table.sort(missing)
		error(`[Sound] author these Sounds under ReplicatedStorage (Config/Sounds): {table.concat(missing, ", ")}`)
	end
end

function SoundController.Start(_self: any) end

return SoundController
