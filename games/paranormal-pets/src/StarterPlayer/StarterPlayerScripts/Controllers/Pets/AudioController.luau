--!strict
-- AudioController: music and sound effects (Batch 9). Every sound id is in Config/Audio; an empty id plays nothing, so the game
-- works with no audio and gets louder as ids are filled in. The music follows the run: the yard, the house, a chase (when the
-- Lamplighter is hunting) and the GL1TCH event. Footsteps follow your own dog; the Lamplighter's steps get louder as he nears.
-- No jump scares: the loudest sound is still under Config/Audio.Volume. Sounds are cloned from nothing (Instance.new) only here, on the
-- client, parented to SoundService / the character.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioConfig = require(ReplicatedStorage.Shared.Config.Audio)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local AudioController = {}

local player = Players.LocalPlayer
local musicSounds: { [string]: any } = {}
local current = ""
local lastStep = 0
local lampStep = 0
local lampHum: any = nil
local lastLampState = ""

-- The Lamplighter model while a night runs, and its root part.
local function lamplighter(): (any, any)
	local live = Workspace:FindFirstChild("Live")
	local lamp: any = if live then live:FindFirstChild("Lamplighter") else nil
	local root: any = if lamp then (lamp.PrimaryPart or lamp:FindFirstChild("HumanoidRootPart")) else nil
	return lamp, root
end

-- Makes (once) a looping music Sound for a slot, or nil if the id is empty.
local function musicFor(slot: string): any?
	local id = (AudioConfig.Music :: any)[slot]
	if id == nil or id == "" then
		return nil
	end
	local sound = musicSounds[slot]
	if sound == nil then
		sound = Instance.new("Sound")
		sound.Name = "Music_" .. slot
		sound.SoundId = id
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = SoundService
		musicSounds[slot] = sound
	end
	return sound
end

-- Plays a one-shot sound effect from a slot (silent if the id is empty). `parent` makes it 3D.
local function sfx(slot: string, parent: any?, volume: number?)
	local id = (AudioConfig.Sfx :: any)[slot]
	if id == nil or id == "" then
		return
	end
	local sound: any = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = (volume or 1) * AudioConfig.Volume.Sfx
	sound.Parent = parent or SoundService
	sound:Play()
	task.delay(4, function()
		sound:Destroy()
	end)
end

-- Picks which music slot should be playing now.
local function wantedMusic(): string
	if Workspace:GetAttribute("GlitchActive") == true then
		return "Glitch"
	end
	local state = Workspace:GetAttribute("RunState")
	if state ~= "Running" then
		return "Yard"
	end
	local lamp = Workspace:GetAttribute("LamplighterState")
	return if lamp == "Chase" then "Chase" else "Run"
end

-- Runs every frame: fades the music, and plays your footsteps.
local function onFrame(dt: number)
	local wanted = wantedMusic()
	for slot, sound in musicSounds do
		local target = if slot == wanted then AudioConfig.Volume.Music else 0
		sound.Volume += (target - sound.Volume) * math.min(1, dt * 1.5)
		if slot == wanted and not sound.IsPlaying then
			sound:Play()
		end
	end
	if wanted ~= current then
		current = wanted
		musicFor(wanted)
	end
	-- The Lamplighter: heavy 3D footsteps while he walks, a lantern hum, a "hm?" when he hears you and a sting when he spots you.
	local _lamp, lampRoot = lamplighter()
	if lampRoot then
		if AudioConfig.LanternHum ~= "" and (lampHum == nil or lampHum.Parent ~= lampRoot) then
			if lampHum then
				lampHum:Destroy()
			end
			lampHum = Instance.new("Sound")
			lampHum.Name = "LanternHum"
			lampHum.SoundId = AudioConfig.LanternHum
			lampHum.Looped = true
			lampHum.Volume = 0.5 * AudioConfig.Volume.Sfx
			lampHum.RollOffMaxDistance = 60
			lampHum.Parent = lampRoot
			lampHum:Play()
		end
		local lampState = Workspace:GetAttribute("LamplighterState") or ""
		local speed = lampRoot.AssemblyLinearVelocity.Magnitude
		local every = if lampState == "Chase" then AudioConfig.StepEvery.Chase else AudioConfig.StepEvery.Walk
		if speed > 2 and os.clock() - lampStep > every then
			lampStep = os.clock()
			sfx("LamplighterStep", lampRoot, 1)
		end
		if lampState ~= lastLampState then
			if lampState == "Chase" then
				sfx("Spotted")
			elseif lampState == "Investigate" then
				sfx("Huh", lampRoot)
			end
			lastLampState = lampState
		end
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and root and humanoid.MoveDirection.Magnitude > 0.1 and os.clock() - lastStep > AudioConfig.FootstepEvery then
		lastStep = os.clock()
		sfx("Footstep", root, 0.6)
	end
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function AudioController:Init() end

-- Start: connects the sounds to the game's events. May yield.
function AudioController:Start()
	RunService.RenderStepped:Connect(onFrame)
	Net.Client.on("CarryChanged", function(userId: number, itemId: string?)
		if userId == player.UserId then
			sfx(if itemId then "Grab" else "Drop")
			if itemId and Creatures.ById[itemId] then
				sfx("Squeak", nil, 0.8)
			end
		end
	end)
	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number, itemId: string)
		if delta > 0 then
			sfx("Bank")
		end
		local creature = Creatures.ById[itemId]
		if creature and delta >= Fun.Jackpot.Multiplier * creature.BankValue then
			sfx("Jackpot") -- the combo tops out at x1.5, so only the jackpot creature pays this much
		end
	end)
	Net.Client.on("BecameGhost", function(_userId: number)
		sfx("Poof")
	end)
	Net.Client.on("PingPlaced", function(_position: Vector3, _fromUserId: number)
		sfx("Ping")
	end)
	Net.Client.on("FormUnlocked", function(_id: string)
		sfx("NewForm")
	end)
end

return AudioController
