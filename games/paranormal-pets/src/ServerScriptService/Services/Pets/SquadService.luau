--!strict
-- SquadService: squads made in the lobby (Config/Squad). Each squad is a list of players; every member carries the player attribute
-- Squad (a text id) and the Workspace never needs to know. The night waits for squad mates (ExpeditionService asks waitingFor()).
--   * A "Squad up" ProximityPrompt rides on every dog in the lobby. Using it on a dog sends them an invite (SquadInvite).
--   * RequestSquadAnswer(fromUserId, yes) joins the inviter's squad (making one if needed). RequestSquadLeave leaves.
--   * Squad members get SquadChanged({ names, ready }) whenever the squad or who is in the map changes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Squad)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local SquadService = {}

local squads: { [string]: { Player } } = {}
local invites: { [Player]: { [number]: number } } = {} -- invitee -> inviter userId -> os.clock() sent
local nextId = 0
local waitStarted: number? = nil
local lastNudge = 0

local function notify(player: Player, text: string, kind: string?)
	Net.Server.fire(player, "Notify", text, kind or "Info")
end

local function squadOf(player: Player): ({ Player }?, string?)
	local id = player:GetAttribute("Squad")
	if type(id) == "string" and squads[id] then
		return squads[id], id
	end
	return nil, nil
end

-- Sends every member the list of names and who is ready (in the map).
local function publish(id: string)
	local list = squads[id]
	if list == nil then
		return
	end
	local names, ready = {}, {}
	for _, p in list do
		table.insert(names, p.DisplayName)
		table.insert(ready, p:GetAttribute("InMap") == true)
	end
	for _, p in list do
		Net.Server.fire(p, "SquadChanged", { names = names, ready = ready })
	end
end

local function leave(player: Player)
	local list, id = squadOf(player)
	player:SetAttribute("Squad", nil)
	if list == nil or id == nil then
		Net.Server.fire(player, "SquadChanged", { names = {}, ready = {} })
		return
	end
	local i = table.find(list, player)
	if i then
		table.remove(list, i)
	end
	Net.Server.fire(player, "SquadChanged", { names = {}, ready = {} })
	if #list <= 1 then
		for _, p in list do
			p:SetAttribute("Squad", nil)
			Net.Server.fire(p, "SquadChanged", { names = {}, ready = {} })
			if p.Parent then
				notify(p, `{player.DisplayName} left your squad.`)
			end
		end
		squads[id] = nil
	else
		for _, p in list do
			notify(p, `{player.DisplayName} left your squad.`)
		end
		publish(id)
	end
end

local function join(player: Player, leader: Player)
	if player == leader then
		return
	end
	local mine = squadOf(player)
	local theirs, id = squadOf(leader)
	if mine and mine == theirs then
		return
	end
	if mine then
		leave(player)
	end
	if theirs == nil then
		nextId += 1
		id = "S" .. nextId
		theirs = { leader }
		squads[id :: string] = theirs
		leader:SetAttribute("Squad", id)
	end
	local list = theirs :: { Player }
	if #list >= Config.MaxSize then
		notify(player, "That squad is full!")
		return
	end
	table.insert(list, player)
	player:SetAttribute("Squad", id)
	for _, p in list do
		notify(p, `{player.DisplayName} joined the squad! Step into a portal together.`, "Reward")
	end
	publish(id :: string)
end

local function inLobby(player: Player): boolean
	return player:GetAttribute("InMap") ~= true
end

-- Puts the "Squad up" prompt on a dog's body.
local function addPrompt(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root == nil then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SquadPrompt"
	prompt.ActionText = Config.PromptText
	prompt.ObjectText = player.DisplayName
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function(by: Player)
		if by == player or not inLobby(by) or not inLobby(player) then
			return
		end
		local a, b = squadOf(by), squadOf(player)
		if a and a == b then
			notify(by, `{player.DisplayName} is already in your squad.`)
			return
		end
		invites[player] = invites[player] or {}
		;(invites[player] :: any)[by.UserId] = os.clock()
		Net.Server.fire(player, "SquadInvite", by.UserId, by.DisplayName)
		notify(by, `Asked {player.DisplayName} to join your squad...`)
	end)
	-- only in the lobby: the prompt turns off while the dog is in a night
	local function sync()
		prompt.Enabled = inLobby(player)
	end
	sync()
	player:GetAttributeChangedSignal("InMap"):Connect(sync)
end

-- How many squad mates of the dogs already in the map are still in the lobby, and their names.
function SquadService.waiting(): (number, { Player })
	local out: { Player } = {}
	for _, list in squads do
		local anyIn = false
		for _, p in list do
			if p:GetAttribute("InMap") == true then
				anyIn = true
			end
		end
		if anyIn then
			for _, p in list do
				if p.Parent and p:GetAttribute("InMap") ~= true then
					table.insert(out, p)
				end
			end
		end
	end
	return #out, out
end

-- True while the night should wait for squad mates (called by ExpeditionService during the countdown). After Config.MaxWait it
-- gives up and the night starts.
function SquadService.holdCountdown(): boolean
	local n, list = SquadService.waiting()
	local now = os.clock()
	if n == 0 then
		waitStarted = nil
		return false
	end
	waitStarted = waitStarted or now
	if now - (waitStarted :: number) > Config.MaxWait then
		return false
	end
	if now - lastNudge >= Config.NudgeEvery then
		lastNudge = now
		for _, p in list do
			notify(p, "Your squad is waiting! Step into their portal to get ready.", "Alert")
		end
	end
	return true
end

function SquadService:Init()
	Net.Server.on("RequestSquadAnswer", Remotes.RequestSquadAnswer, function(player: Player, fromUserId: number, yes: boolean)
		local mine = invites[player]
		local sent = if mine then mine[fromUserId] else nil
		if mine then
			mine[fromUserId] = nil
		end
		if not yes or sent == nil or os.clock() - sent > Config.InviteSeconds + 5 then
			return
		end
		local leader = Players:GetPlayerByUserId(fromUserId)
		if leader and inLobby(leader) and inLobby(player) then
			join(player, leader)
		end
	end)
	Net.Server.on("RequestSquadLeave", Remotes.RequestSquadLeave, function(player: Player)
		if inLobby(player) then
			leave(player)
		end
	end)
end

function SquadService:Start()
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			task.spawn(addPrompt, player, character)
		end)
		if player.Character then
			task.spawn(addPrompt, player, player.Character)
		end
		player:GetAttributeChangedSignal("InMap"):Connect(function()
			local _, id = squadOf(player)
			if id then
				publish(id)
			end
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		onPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		leave(player)
		invites[player] = nil
	end)
end

return SquadService
