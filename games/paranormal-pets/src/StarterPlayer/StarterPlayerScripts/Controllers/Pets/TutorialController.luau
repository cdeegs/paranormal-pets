--!strict
-- TutorialController: the step-by-step first night (Config/Tutorial). One instruction at a time on a coach card at the top of the
-- screen, with the exact button for your device (keys in [brackets] light up gold, and on a phone the real button glows). Each step
-- finishes by itself when you do it: the card turns green ("Nice!") and the next step comes in. GuideController's paw trail and
-- marker keep pointing at the thing to go to; while the tutorial runs, the guide's own words step back (player attribute TutorialOn)
-- so the screen says one thing. Steps already done (in the lobby, or earlier) are skipped, and so are steps that don't fit the map
-- (no rowing on a land map). "He's awake!" cuts in once when the monster wakes. Your screen only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")

local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local MapRulesConfig = require(ReplicatedStorage.Shared.Config.MapRules)
local OnboardingRules = require(ReplicatedStorage.Shared.Pets.OnboardingRules)
local VoxelUI = require(ReplicatedStorage.Shared.UI.VoxelUI)
local DataController = require(script.Parent.Parent.DataController)

local TutorialController = {}

local player = Players.LocalPlayer
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local GOLD = Color3.fromRGB(255, 214, 90)
local GREEN = Color3.fromRGB(110, 230, 130)
local INK = Color3.fromRGB(255, 248, 230)
local KEY_HEX = "#FFD65A"

local done: { [string]: boolean } = {}
local shownMonster = false
local monsterUntil = 0
local doneUntil = 0
local current: string? = nil
local niceUntil = 0
local walked = 0
local lastPos: Vector3? = nil
local banks = 0
local banksAtToss = -1
local rowedFrom: Vector3? = nil
local lastCarried: any = nil
local glowing: any = nil
local boatNight = false -- this night starts at the start dock with the boat to row (worked out when the night starts)
local wasRunning = false

local function runs(): number
	local pets: any = DataController.Get("Pets")
	return if pets and type(pets.Runs) == "number" then pets.Runs else 0
end

local function root(): any
	local c = player.Character
	return if c then c.PrimaryPart else nil
end

local function humanoid(): any
	local c = player.Character
	return if c then c:FindFirstChildOfClass("Humanoid") else nil
end

local function carriedItem(): any
	local live = Workspace:FindFirstChild("Live")
	local items = live and live:FindFirstChild("Items")
	if items == nil then
		return nil
	end
	for _, item in items:GetChildren() do
		if item:GetAttribute(CarryConfig.CarriedByAttribute) == player.UserId then
			return item
		end
	end
	return nil
end

local function cageOpenNear(pos: Vector3): boolean
	local live = Workspace:FindFirstChild("Live")
	local cages = live and live:FindFirstChild("Cages")
	if cages == nil then
		return false
	end
	for _, cage in cages:GetChildren() do
		if cage:GetAttribute("Open") == true and (cage:GetPivot().Position - pos).Magnitude < 16 then
			return true
		end
	end
	return false
end

local function deviceWords(step: Tutorial.Step): string
	local dev = OnboardingRules.deviceOf((UserInputService :: any).PreferredInput.Name)
	local set: any = step.Words
	if step.PrizeWords and MapRulesConfig.LockByMap[MapPlaces.runMap()] == "Prize" then
		set = step.PrizeWords
	end
	local words = set[dev] or set.Pc
	return (string.gsub(words, "{ride}", MapPlaces.ride()))
end

-- "[E]" -> a gold key cap in rich text.
local function rich(text: string): string
	local safe = string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;")
	return (string.gsub(safe, "%[([^%]]+)%]", `<font color="{KEY_HEX}"><b>%1</b></font>`))
end

-- Does this step make sense right now (map, where you are)?
local function applies(step: Tutorial.Step): boolean
	local inMap = player:GetAttribute("InMap") == true
	if step.Where == "Lobby" then
		return not inMap
	end
	if not inMap then
		return false
	end
	if step.Id == "Monster" or step.Id == "Done" then
		return false -- these two are shown by time, not in the list
	end
	if step.Boat then
		return boatNight
	end
	return true
end

local function stepById(id: string): Tutorial.Step?
	for _, s in Tutorial.Steps do
		if s.Id == id then
			return s
		end
	end
	return nil
end

-- Watches what you do and ticks steps off, in any order.
local function observe()
	local r = root()
	local hum = humanoid()
	if r == nil or hum == nil then
		return
	end
	local pos = r.Position
	if lastPos then
		walked += (Vector3.new(pos.X, 0, pos.Z) - Vector3.new((lastPos :: Vector3).X, 0, (lastPos :: Vector3).Z)).Magnitude
	end
	lastPos = pos
	if walked >= Tutorial.MoveStuds and hum.SeatPart == nil then
		done.Move = true
	end
	if player:GetAttribute("InMap") == true then
		done.Portal = true
	end
	local seat = hum.SeatPart
	if seat then
		done.Boat = true
		if rowedFrom == nil then
			rowedFrom = pos
		elseif (pos - (rowedFrom :: Vector3)).Magnitude > 30 then
			done.Row = true
		end
	elseif done.Row then
		done.HopOut = true
	end
	if player:GetAttribute("NearCage") == true then
		done.Cage = true
	end
	if cageOpenNear(pos) and (player:GetAttribute("Unlocking") == true or done.Cage) then
		done.Cage = true
		done.Open = true
	end
	local item = carriedItem()
	if item then
		done.Cage, done.Open, done.Grab = true, true, true
		local v = r.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude >= Tutorial.SprintSpeed then
			done.Run = true
		end
	elseif lastCarried and lastCarried.Parent and lastCarried:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
		-- it just left your mouth: fast = a throw
		local pr: any = lastCarried.PrimaryPart
		if pr and pr.AssemblyLinearVelocity.Magnitude >= Tutorial.TossSpeed and done.Bank then
			done.Toss = true
		end
	end
	lastCarried = item
	-- after the first rescue, two more without throwing also ends the throw step (never stuck on it)
	if done.Bank and banksAtToss < 0 then
		banksAtToss = banks
	end
	if banksAtToss >= 0 and banks - banksAtToss >= 2 then
		done.Toss = true
	end
	-- the monster wakes (the first night he sleeps until the first rescue)
	local safe = Workspace:GetAttribute("LamplighterSafeUntil")
	if not shownMonster and done.Bank and type(safe) == "number" and Workspace:GetServerTimeNow() > safe
		and Workspace:GetAttribute("RunState") == "Running" then
		shownMonster = true
		monsterUntil = os.clock() + ((stepById("Monster") :: Tutorial.Step).Seconds or 5)
	end
end

local function setGlow(buttonName: string?)
	if glowing and (buttonName == nil or glowing.Parent == nil or glowing.Parent.Name ~= buttonName) then
		glowing:Destroy()
		glowing = nil
	end
	if buttonName == nil or glowing ~= nil or not UserInputService.TouchEnabled then
		return
	end
	local hud = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("DogHUD")
	local button = hud and hud:FindFirstChild(buttonName)
	if button and button:IsA("GuiObject") then
		local s = Instance.new("UIStroke")
		s.Name = "TutorialGlow"
		s.Color = GOLD
		s.Thickness = 4
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = button
		glowing = s
	end
end

function TutorialController:Init() end

function TutorialController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PetCoach" -- not "Tutorial": DoghouseController hides the kit's old Tutorial gui by that name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 6
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local card = Instance.new("Frame")
	card.Name = "Coach"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, Tutorial.CoachTop) -- under the timer bar (and under the HUD message line: see below)
	card.Size = UDim2.new(0.62, 0, 0, 96)
	card.BackgroundColor3 = Color3.fromRGB(30, 18, 52)
	card.BackgroundTransparency = 0.08
	card.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(620, 96)
	limit.MinSize = Vector2.new(300, 80)
	limit.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	VoxelUI.card(card)

	local paw = VoxelUI.icon("paw", card, 54, UDim2.new(0, 14, 0.5, 0), Vector2.new(0, 0.5))
	local textLeft = if paw then 78 else 16

	local badge = Instance.new("TextLabel")
	badge.Name = "Step"
	badge.BackgroundTransparency = 1
	badge.Position = UDim2.fromOffset(textLeft, 8)
	badge.Size = UDim2.new(1, -textLeft - 12, 0, 20)
	badge.FontFace = FONT
	badge.TextSize = 17
	badge.TextXAlignment = Enum.TextXAlignment.Left
	badge.TextColor3 = GOLD
	badge:SetAttribute("Vox", "none")
	badge.Parent = card

	local line = Instance.new("TextLabel")
	line.Name = "Do"
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(textLeft, 30)
	line.Size = UDim2.new(1, -textLeft - 12, 1, -38)
	line.FontFace = FONT
	line.RichText = true
	line.TextScaled = true
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextColor3 = INK
	line.TextStrokeTransparency = 0.4
	line:SetAttribute("Vox", "none")
	line.Parent = card
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 30
	cap.MinTextSize = 16
	cap.Parent = line

	Net.Client.on("SquadPoolChanged", function(_total: number, delta: number)
		if delta > 0 and player:GetAttribute("InMap") == true then
			banks += 1
			done.Bank = true
			done.Run = true
			done.Cage, done.Open, done.Grab = true, true, true
		end
	end)

	local function pop()
		scale.Scale = (if UserInputService.TouchEnabled then 0.85 else 1) * 1.08
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = if UserInputService.TouchEnabled then 0.85 else 1 }):Play()
	end

	RunService.Heartbeat:Connect(function()
		local learning = runs() < Tutorial.Nights
		local state = Workspace:GetAttribute("RunState")
		local inMap = player:GetAttribute("InMap") == true
		if learning then
			observe()
		end
		local running = inMap and state == "Running"
		if running and not wasRunning then
			-- a night starts: is there a boat to row first? (the Lighthouse start dock; not a land map, not the lighthouse dock)
			rowedFrom = nil
			local map = Workspace:FindFirstChild("Map")
			local yard = map and map:FindFirstChild("Yard")
			local dock: any = yard and yard:FindFirstChild("StartDock")
			local r = root()
			boatNight = not MapPlaces.isLand() and dock ~= nil and r ~= nil and (r.Position - dock.Position).Magnitude < 45 and not done.Cage
		end
		wasRunning = running
		-- the monster's rule card is up: the coach waits (playtest 2026-12-16: the two cards sat on top of each other)
		local pg = player:FindFirstChild("PlayerGui")
		local monsterGui: any = pg and pg:FindFirstChild("MonsterCard")
		local monsterCard: any = monsterGui and monsterGui:FindFirstChild("Card")
		local monsterUp = monsterGui ~= nil and monsterGui.Enabled and monsterCard ~= nil and monsterCard.Visible
		-- the HUD message line ("RUN!", "Shh! He can hear the lock") is showing: sit just under it, never over it
		local hudGui: any = pg and pg:FindFirstChild("HudLine")
		local plate: any = hudGui and hudGui:FindFirstChild("Plate")
		local top = Tutorial.CoachTop
		if plate and hudGui.Enabled and plate.Visible then
			local inset = GuiService:GetGuiInset().Y
			local plateBottom = plate.AbsolutePosition.Y + plate.AbsoluteSize.Y + (if hudGui.IgnoreGuiInset then 0 else inset)
			top = math.max(top, plateBottom + Tutorial.CoachGap - (if gui.IgnoreGuiInset then 0 else inset))
		end
		card.Position = UDim2.new(0.5, 0, 0, top)
		local visibleNow = learning and not monsterUp and player:GetAttribute("Ghost") ~= true and player:GetAttribute("BigMoment") ~= true and player:GetAttribute("Cutscene") ~= true
			and (inMap and state == "Running" or not inMap and (state == "Lobby" or state == "Countdown"))
		-- the next step to do: the first one not done after the last one done (doing a later step means you are past the earlier
		-- ones, e.g. a squadmate rowed the boat while you rode on the deck)
		local list: { Tutorial.Step } = {}
		local lastDone = 0
		for _, s in Tutorial.Steps do
			if applies(s) then
				table.insert(list, s)
				if done[s.Id] then
					lastDone = #list
				end
			end
		end
		local count = #list
		local index = lastDone + 1
		local nextStep: Tutorial.Step? = list[index]
		local now = os.clock()
		local show: Tutorial.Step? = nextStep
		if now < monsterUntil then
			show = stepById("Monster")
		elseif inMap and nextStep == nil and done.Bank then
			if doneUntil == 0 then
				doneUntil = now + ((stepById("Done") :: Tutorial.Step).Seconds or 5)
			end
			show = if now < doneUntil then stepById("Done") else nil
		end
		-- a step just finished: show "Nice!" in green for a moment
		local id = if show then show.Id else nil
		if current ~= nil and id ~= current and done[current] and now >= niceUntil then
			niceUntil = now + Tutorial.NiceSeconds
			badge.Text = "NICE!"
			line.Text = "✓ " .. rich(deviceWords(stepById(current) :: Tutorial.Step))
			line.TextColor3 = GREEN
			stroke.Color = GREEN
			pop()
			current = id
		end
		if now < niceUntil then
			gui.Enabled = visibleNow
			player:SetAttribute("TutorialOn", visibleNow)
			setGlow(nil)
			return
		end
		if show == nil or not visibleNow then
			gui.Enabled = false
			player:SetAttribute("TutorialOn", nil)
			setGlow(nil)
			current = id
			return
		end
		if id ~= current then
			pop()
		end
		current = id
		gui.Enabled = true
		player:SetAttribute("TutorialOn", true)
		local s = show :: Tutorial.Step
		if s.Id == "Monster" then
			badge.Text = "WATCH OUT!"
			stroke.Color = Color3.fromRGB(255, 96, 86)
		elseif s.Id == "Done" then
			badge.Text = "ALL DONE!"
			stroke.Color = GREEN
		elseif s.Where == "Lobby" then
			badge.Text = "YOUR FIRST NIGHT"
		else
			badge.Text = `STEP {index} OF {count}`
			stroke.Color = GOLD
		end
		line.TextColor3 = INK
		line.Text = rich(deviceWords(s))
		setGlow(s.Button)
		if glowing then
			glowing.Thickness = 3 + 2 * (0.5 + 0.5 * math.sin(now * 8))
		end
	end)
end

return TutorialController
