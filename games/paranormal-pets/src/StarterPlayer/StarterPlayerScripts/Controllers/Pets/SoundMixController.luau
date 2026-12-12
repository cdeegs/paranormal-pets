--!strict
-- SoundMixController: puts every Sound in the game into the Music or Sfx SoundGroup and sets the groups from the player's sliders
-- (playtest 2026-12-12: "the music buttons in the settings don't work, the sounds don't work"). Before this only AudioController's
-- own sounds listened to the switches; Roblox's character sounds, barks, the kit's UI clicks and anything placed in a map did not.
-- Numbers in Config/Mix. Client only: it changes what you hear, nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Mix = require(ReplicatedStorage.Shared.Config.Mix)
local DataController = require(script.Parent.Parent.DataController)
local SettingsController = require(script.Parent.SettingsController)

local SoundMixController = {}

local groups: { [string]: SoundGroup } = {}

local function group(name: string): SoundGroup
	local g = groups[name]
	if g == nil then
		local found = SoundService:FindFirstChild("Mix_" .. name)
		local made: SoundGroup = if found and found:IsA("SoundGroup") then found else Instance.new("SoundGroup")
		made.Name = "Mix_" .. name
		made.Parent = SoundService
		groups[name] = made
		g = made
	end
	return g :: SoundGroup
end

-- Puts one Sound in its group (a Sound a creator already grouped keeps its group).
local function assign(inst: Instance)
	if not inst:IsA("Sound") then
		return
	end
	local sound = inst :: Sound
	if sound.SoundGroup ~= nil and sound.SoundGroup ~= groups.Music and sound.SoundGroup ~= groups.Sfx then
		return
	end
	local isMusic = string.sub(sound.Name, 1, #Mix.MusicPrefix) == Mix.MusicPrefix
	sound.SoundGroup = group(if isMusic then "Music" else "Sfx")
end

local function watch(root: Instance)
	for _, d in root:GetDescendants() do
		assign(d)
	end
	root.DescendantAdded:Connect(assign)
end

-- The slider level (0..1) for a key: the one being dragged, else the saved one.
local function level(key: string): number
	local dragging = SettingsController.preview(key)
	if dragging then
		return dragging
	end
	local settings: any = DataController.Get("Settings")
	local v = if settings then settings[key] else nil
	return if type(v) == "number" then math.clamp(v, 0, 1) else (Mix.Default :: any)[key]
end

-- The group volume for a saved level: 1 at the default level.
function SoundMixController.scale(key: string): number
	local default: number = (Mix.Default :: any)[key]
	return level(key) / math.max(default, 0.01)
end

-- Init: makes the two groups. Must not yield.
function SoundMixController:Init()
	group("Music")
	group("Sfx")
end

-- Start: groups every Sound now and as they appear, and follows the sliders every frame.
function SoundMixController:Start()
	watch(Workspace)
	watch(SoundService)
	watch(ReplicatedStorage)
	task.spawn(function()
		watch(Players.LocalPlayer:WaitForChild("PlayerGui"))
	end)
	RunService.RenderStepped:Connect(function()
		groups.Music.Volume = SoundMixController.scale("Music")
		groups.Sfx.Volume = SoundMixController.scale("Sfx")
	end)
end

return SoundMixController
