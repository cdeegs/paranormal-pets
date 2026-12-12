--!strict
-- AudioController: music and sound effects (Batch 9, sound pass). Every sound id is in Config/Audio; an empty id plays nothing, so the
-- game works with no audio. The music follows the run: the yard, the night (the carnival has its own), a chase (when the Lamplighter
-- is hunting) and the GL1TCH event. The Lamplighter has a lantern hum and heavy steps that get louder as he nears, a creak when he
-- hears something and a short sting when he spots you. A bell rings once 30 s before dawn.
-- No jump scares: the Spotted sting is capped by Config/Audio.Volume.ScareCap, and the Settings panel has Music and Sounds switches
-- (PlayerData.Settings.Music / Sfx). 2D sounds are one Sound per slot made once; 3D sounds are short-lived copies at their source.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local AudioConfig = require(ReplicatedStorage.Shared.Config.Audio)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local LampConfig = require(ReplicatedStorage.Shared.Config.Lamplighter)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataController = require(script.Parent.Parent.DataController)

local AudioController = {}

local DEFAULT_MUSIC, DEFAULT_SFX = 0.5, 0.8 -- the kit's saved defaults (Config/Data Settings): "on" means 1x here

local player = Players.LocalPlayer
local musicSounds: { [string]: any } = {}
local flat: { [string]: any } = {} -- one 2D Sound per slot
local current = ""
local lastStep = 0
local lampStep = 0
local lampHum: any = nil
local lastLampState = ""
local bellRungFor = -1

-- 0 while the player's Music / Sounds slider is all the way down, else 1. The sliders themselves act on the Music and Sfx
-- SoundGroups (SoundMixController), so a quiet setting is not applied twice.
local function settingScale(key: string, _default: number): number
	local settings: any = DataController.Get("Settings")
	local v = if settings then settings[key] else nil
	return if type(v) == "number" and v <= 0 then 0 else 1
end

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

-- Applies a slot's Tune (pitch, jitter, a part of the file) to a Sound. Returns the slot's volume (0..1 of the Sfx level).
local function tune(sound: any, slot: string, pitchMul: number?): number
	local t: any = AudioConfig.Tune[slot] or {}
	local jitter = t.Jitter or 0
	sound.PlaybackSpeed = (t.Pitch or 1) * (pitchMul or 1) * (1 + (math.random() * 2 - 1) * jitter)
	if t.Length then
		local start = t.Start or 0
		sound.PlaybackRegionsEnabled = true
		sound.PlaybackRegion = NumberRange.new(start, start + t.Length)
	end
	local v = t.Volume or 1
	if slot == "Spotted" then
		v = math.min(v, AudioConfig.Volume.ScareCap)
	end
	return v
end

-- Plays a one-shot sound effect from a slot (silent if the id is empty). `parent` makes it 3D at that part.
-- `volume` scales it; `pitch` multiplies the slot's pitch (the cage dial climbs with it).
function AudioController.play(slot: string, parent: any?, volume: number?, pitch: number?)
	local id = (AudioConfig.Sfx :: any)[slot]
	if type(id) ~= "string" or id == "" then
		return
	end
	local level = AudioConfig.Volume.Sfx * settingScale("Sfx", DEFAULT_SFX) * (volume or 1)
	if level <= 0 then
		return
	end
	if parent == nil then
		local sound = flat[slot]
		if sound == nil then
			sound = Instance.new("Sound")
			sound.Name = "Sfx_" .. slot
			sound.SoundId = id
			sound.Parent = SoundService
			flat[slot] = sound
		end
		sound.Volume = tune(sound, slot, pitch) * level
		sound.TimePosition = 0
		sound:Play()
		return
	end
	local sound: any = Instance.new("Sound")
	sound.SoundId = id
	sound.RollOffMaxDistance = 80
	sound.Volume = tune(sound, slot, pitch) * level
	sound.Parent = parent
	sound:Play()
	task.delay(4, function()
		sound:Destroy()
	end)
end
local sfx = AudioController.play

-- Picks which music slot should be playing now.
local function wantedMusic(): string
	if Workspace:GetAttribute("GlitchActive") == true then
		return "Glitch"
	end
	local state = Workspace:GetAttribute("RunState")
	if state ~= "Running" or player:GetAttribute("InMap") ~= true then
		return "Yard"
	end
	local lamp = Workspace:GetAttribute("LamplighterState")
	if lamp == "Chase" then
		return "Chase"
	end
	if Workspace:GetAttribute("RingPhase") == "Freeze" then
		return "Hush" -- the Ringmaster's music stopped: freeze! (no slot: everything goes quiet)
	end
	if Workspace:GetAttribute("RunMap") == "Carnival" and AudioConfig.Music.Carnival ~= "" then
		return "Carnival"
	end
	return "Run"
end

-- True while your dog's paws are on something (not in the air, not sitting at the helm).
local function onGround(humanoid: any): boolean
	return humanoid.FloorMaterial ~= Enum.Material.Air and humanoid.SeatPart == nil and not humanoid.Sit
end

-- Runs every frame: fades the music, the Lamplighter's sounds, the dawn bell and your footsteps.
local function onFrame(dt: number)
	local wanted = wantedMusic()
	if wanted ~= current then
		current = wanted
		musicFor(wanted)
	end
	local musicLevel = AudioConfig.Volume.Music * settingScale("Music", DEFAULT_MUSIC)
	local warn = Workspace:GetAttribute("RingPhase") == "Warn" -- the music winds down before it stops
	for slot, sound in musicSounds do
		local target = if slot == wanted then musicLevel else 0
		sound.Volume += (target - sound.Volume) * math.min(1, dt * (if wanted == "Hush" then 12 else 1.5))
		sound.PlaybackSpeed += ((if warn then 0.7 else 1) - sound.PlaybackSpeed) * math.min(1, dt * 2)
		if slot == wanted and target > 0 and not sound.IsPlaying then
			sound:Play()
		elseif sound.IsPlaying and sound.Volume < 0.005 and slot ~= wanted then
			sound:Pause()
		end
	end
	-- The Lamplighter: heavy 3D footsteps while he walks, a lantern hum, a creak when he hears you and a sting when he spots you.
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
			lampHum.RollOffMinDistance = 8
			lampHum.RollOffMaxDistance = 60
			lampHum.Parent = lampRoot
			lampHum:Play()
		end
		if lampHum then
			lampHum.Volume = 0.35 * AudioConfig.Volume.Sfx * settingScale("Sfx", DEFAULT_SFX)
		end
		local lampState = Workspace:GetAttribute("LamplighterState") or ""
		local speed = lampRoot.AssemblyLinearVelocity.Magnitude
		local every = if lampState == "Chase" then AudioConfig.StepEvery.Chase else AudioConfig.StepEvery.Walk
		if speed > 2 and os.clock() - lampStep > every then
			lampStep = os.clock()
			sfx("LamplighterStep", lampRoot, 1, if lampState == "Chase" then 1.1 else 1)
		end
		if lampState ~= lastLampState then
			if lampState == "Chase" and player:GetAttribute("InMap") == true then
				if _lamp and _lamp:GetAttribute("Monster") == "Ringmaster" then
					sfx("DawnBell", nil, 0.8, LampConfig.Ringmaster.BellPitch) -- the Ringmaster rings his bell when he spots you
				else
					sfx("Spotted")
				end
			elseif lampState == "Investigate" then
				sfx("Huh", lampRoot)
			end
			lastLampState = lampState
		end
	end
	-- The dawn bell: once a night, when DawnBellSeconds are left.
	if Workspace:GetAttribute("RunState") == "Running" and player:GetAttribute("InMap") == true then
		local endsAt = Workspace:GetAttribute("RunEndsAt")
		if type(endsAt) == "number" and endsAt ~= bellRungFor then
			local left = endsAt - Workspace:GetServerTimeNow()
			if left > 0 and left <= AudioConfig.DawnBellSeconds then
				bellRungFor = endsAt
				sfx("DawnBell")
			end
		end
	end
	local character = player.Character
	local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root: any = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and root and humanoid.MoveDirection.Magnitude > 0.1 and onGround(humanoid) and os.clock() - lastStep > AudioConfig.FootstepEvery then
		lastStep = os.clock()
		sfx("Footstep", root, 0.6)
	end
end

-- The kit's UI sounds (Config/Sounds) live on ReplicatedStorage.Assets.Sounds; fill their ids from Config/Audio.Ui if empty.
local function fillUiSounds()
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = if assets then assets:FindFirstChild("Sounds") else nil
	if folder == nil then
		return
	end
	for name, id in AudioConfig.Ui do
		for _, d in folder:GetDescendants() do
			if d:IsA("Sound") and d.Name == name and d.SoundId == "" then
				d.SoundId = id
			end
		end
	end
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function AudioController:Init() end

-- Start: connects the sounds to the game's events. May yield.
function AudioController:Start()
	fillUiSounds()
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
		if delta <= 0 then
			return
		end
		local creature = Creatures.ById[itemId]
		-- bigger banks sound a little brighter and fuller
		sfx("Bank", nil, math.clamp(0.7 + delta / 300, 0.7, 1.2), math.clamp(0.95 + delta / 1000, 0.95, 1.15))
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
	-- A mid-air catch is announced to both dogs with a "Nice catch!" notice (CarryService.airCatchBonus).
	Net.Client.on("Notify", function(text: string, _kind: string?)
		if type(text) == "string" and string.sub(text, 1, 10) == "Nice catch" then
			sfx("Catch")
		end
	end)
	Workspace:GetAttributeChangedSignal("GlitchActive"):Connect(function()
		if Workspace:GetAttribute("GlitchActive") == true then
			sfx("Portal")
		end
	end)
end

return AudioController
