--!strict
-- DogController: the dog's controls on YOUR screen (Batch 1).
--   PC: hold Shift to sprint, F to bark. Gamepad: hold L2 to sprint, X to bark.
--   Phone: tap the Sprint button to turn sprint on and off (Config/Dog.TouchSprintToggle), tap Bark to bark.
-- Prediction: your screen runs the same stamina math as the server (Shared/Pets/Stamina) so the bar and your speed
-- react at once. The server sends its own number 10 times a second and we ease toward it. The server always wins.
-- The client only ASKS (RequestSprint, RequestBark); the server decides if a bark counts.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local DogConfig = require(ReplicatedStorage.Shared.Config.Dog)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Stamina = require(ReplicatedStorage.Shared.Pets.Stamina)
local CarryRules = require(ReplicatedStorage.Shared.Pets.CarryRules)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local DataController = require(script.Parent.Parent.DataController)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local DogController = {}

local player = Players.LocalPlayer
local state = Stamina.new(DogConfig.Stamina)
local heldSprint = false -- Shift / L2 is down
local toggledSprint = false -- the phone Sprint button is on
local lastSentWants = false
local lastBark = -math.huge
local hud: any? = nil
local barkTemplate: Sound? = nil

-- Returns your Humanoid, or nil while you have no character.
local function humanoid(): any?
	local character = player.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

-- Updates the stamina bar and the Sprint button look from the predicted state.
local function drawHud()
	if hud == nil then
		return
	end
	local fraction = state.value / DogConfig.Stamina.Max
	local fill = hud.Stamina.Fill
	fill.Size = UDim2.new(fraction, 0, 1, 0)
	local tired = state.value < DogConfig.Stamina.MinToStart and not state.sprinting
	fill.BackgroundColor3 = if tired then Color3.fromRGB(255, 95, 80) else Color3.fromRGB(255, 216, 74)
	hud.Sprint.Label.Text = if toggledSprint or heldSprint then "Sprinting" else "Sprint"
	-- a caught dog (a ghost) floats: no Sprint or Bark to press, so the phone screen stays clear for pinging
	local ghost = player:GetAttribute("Ghost") == true
	hud.Sprint.Visible = not ghost
	hud.Bark.Visible = false -- phones keep 3 buttons (Action, Toss, Sprint); barking stays on F / gamepad X
end

-- Plays the bark sound on `character`'s head (3D), or just locally when it's your own dog.
local function playBark(character: Model?, ownBark: boolean)
	local template = barkTemplate
	if template == nil then
		return
	end
	if ownBark then
		SoundService:PlayLocalSound(template)
		return
	end
	local head = if character then character:FindFirstChild("Head") else nil
	if head then
		local copy: any = template:Clone()
		copy.Parent = head
		copy:Play()
		task.delay(3, function()
			copy:Destroy()
		end)
	end
end

-- Asks to bark. Checks the same rules the server will, so you get instant feedback and the server isn't spammed.
local function tryBark()
	if player:GetAttribute(CarryConfig.MouthAttribute) ~= nil then
		return -- a full mouth can't bark
	end
	local now = os.clock()
	if now - lastBark < DogConfig.Bark.Cooldown then
		return
	end
	lastBark = now
	playBark(player.Character, true)
	Net.Client.fire("RequestBark")
end

-- Runs every frame: predicts stamina, sets your speed, tells the server if what you want changed.
local function onFrame(dt: number)
	local h = humanoid()
	if h == nil or h.Health <= 0 then
		return
	end
	local wants = heldSprint or toggledSprint
	local moving = h.MoveDirection.Magnitude > 0.1
	Stamina.step(state, DogConfig.Stamina, wants, moving, dt)
	if state.value <= 0 then
		toggledSprint = false -- out of breath: the phone toggle switches itself off
		wants = heldSprint
	end
	local carrySpeed = CarryRules.multipliers(player:GetAttribute(CarryConfig.WeightAttribute) :: string?) -- same slowdown the server uses
	local petsData: any = DataController.Get("Pets")
	local perks: { [string]: number } = {}
	if petsData and petsData.Perks then
		-- Doghouse perks + equipped pet + squad role: the same merge the server does
		perks = ProgressionRules.merge(petsData.Perks, ProgressionRules.bonusLevels(petsData.Book or {}, petsData.Pet or "", petsData.Role or "", petsData.Grow))
	end
	carrySpeed = ProgressionRules.jaw(perks, carrySpeed)
	h.WalkSpeed = Stamina.speed(state, DogConfig.WalkSpeed, DogConfig.SprintSpeed) * carrySpeed * ProgressionRules.speed(perks)
	-- a map rule can slow a dog (Config/MapRules: wading through the high tide). TideService sets the Player attribute SpeedMult.
	local mapSlow = player:GetAttribute("SpeedMult")
	if type(mapSlow) == "number" and mapSlow > 0 and mapSlow < 1 then
		h.WalkSpeed *= mapSlow
	end
	if wants ~= lastSentWants then
		lastSentWants = wants
		Net.Client.fire("RequestSprint", wants)
	end
	drawHud()
end

-- Init: listens for the server's messages. Must not yield.
function DogController:Init()
	Net.Client.on("StaminaSync", function(value: number, _sprinting: boolean)
		state.value = Stamina.reconcile(state.value, value, DogConfig.Stamina.CorrectionThreshold, DogConfig.Stamina.CorrectionBlend)
	end)
	Net.Client.on("BarkPlayed", function(userId: number)
		if userId == player.UserId then
			return -- you already heard your own bark
		end
		local other = Players:GetPlayerByUserId(userId)
		if other then
			playBark(other.Character, false)
		end
	end)
	player.CharacterAdded:Connect(function()
		state = Stamina.new(DogConfig.Stamina) -- the server restarts stamina on respawn too
		toggledSprint = false
		lastSentWants = false
	end)
end

-- Start: finds the HUD and bark sound, binds the keys, starts the frame loop. May yield.
function DogController:Start()
	local sounds = ReplicatedStorage:FindFirstChild("Assets")
	local gameFolder = if sounds then sounds:FindFirstChild("Sounds") else nil
	local bark = if gameFolder then (gameFolder :: Instance):FindFirstChild("Game") else nil
	local found = if bark then (bark :: Instance):FindFirstChild("Bark") else nil
	if found and found.ClassName == "Sound" then
		local sound: any = found
		barkTemplate = sound
		if DogConfig.Bark.SoundId ~= "" then
			sound.SoundId = DogConfig.Bark.SoundId
		end
	else
		warn("[DogController] no Assets/Sounds/Game/Bark sound: barks are silent (run builders/30_dog_character)")
	end

	local gui: any = player:WaitForChild("PlayerGui"):WaitForChild("DogHUD", 10)
	if gui then
		hud = gui
		local sprintButton: any = gui.Sprint
		sprintButton.Activated:Connect(function()
			if DogConfig.TouchSprintToggle then
				toggledSprint = not toggledSprint
			end
		end)
		if not DogConfig.TouchSprintToggle then
			sprintButton.InputBegan:Connect(function()
				toggledSprint = true
			end)
			sprintButton.InputEnded:Connect(function()
				toggledSprint = false
			end)
		end
		gui.Bark.Activated:Connect(tryBark)
		-- Phones show the buttons; PC and gamepad keep the screen clean and use keys.
		gui.Enabled = UserInputService.TouchEnabled
		UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(function()
			gui.Enabled = UserInputService.TouchEnabled
		end)
	else
		warn("[DogController] no DogHUD: run builders/40_dog_hud")
	end

	ContextActionService:BindActionAtPriority("DogSprint", function(_name: string, inputState: EnumItem): EnumItem?
		heldSprint = inputState == Enum.UserInputState.Begin
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL2)

	ContextActionService:BindActionAtPriority("DogBark", function(_name: string, inputState: EnumItem): EnumItem?
		if inputState == Enum.UserInputState.Begin then
			tryBark()
		end
		return Enum.ContextActionResult.Pass
	end, false, 2000, Enum.KeyCode.F, Enum.KeyCode.ButtonX)

	RunService.Heartbeat:Connect(onFrame)
end

return DogController
