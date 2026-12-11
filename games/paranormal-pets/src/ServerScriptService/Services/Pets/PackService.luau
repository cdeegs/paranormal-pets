--!strict
-- PackService: playing with your Roblox friends (Config/Extras.Friends).
--   * Join a friend: RequestJoinFriend(userId) from the lobby Friends panel sends you to the server your friend is playing in
--     (only real Roblox friends, only this game, only from the lobby). In Studio teleports can't work: you get a message.
--   * Pack bonus: when a night starts, each dog counts the real friends in its squad (player attribute PackPals), and
--     ExpeditionService pays +PerPal for each (up to MaxPals). This is on top of the squad bonus every dog gets.
--   * "Your friend is here!": when a friend joins your server, you both get a message.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)

local PackService = {}

local function notify(player: Player, text: string, kind: string)
	Net.Server.fire(player, "Notify", text, kind)
end

-- Are these two real Roblox friends? (false when Roblox can't say)
local function friends(a: Player, b: Player): boolean
	local ok, yes = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	return ok and yes == true
end

local function onJoinFriend(player: Player, userId: number)
	if player:GetAttribute("InMap") == true then
		return -- only from the lobby
	end
	if RunService:IsStudio() then
		notify(player, "Joining friends works in the real game, not in Studio.", "Info")
		return
	end
	local okFriend, isFriend = pcall(function()
		return player:IsFriendsWith(userId)
	end)
	if not okFriend or not isFriend then
		notify(player, "You can only join your friends.", "Info")
		return
	end
	local ok, _, placeId, instanceId = pcall(function()
		return TeleportService:GetPlayerPlaceInstanceAsync(userId)
	end)
	if not ok or placeId ~= game.PlaceId or type(instanceId) ~= "string" or instanceId == "" then
		notify(player, "Your friend isn't in Paranormal Pets right now.", "Info")
		return
	end
	if instanceId == game.JobId then
		notify(player, "Your friend is already here!", "Info")
		return
	end
	notify(player, "Going to your friend...", "Info")
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = instanceId
	local sent = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not sent then
		notify(player, "Couldn't join (their server may be full). Try again soon!", "Info")
	end
end

-- Night start: how many real friends each dog has in the squad (PackPals). Runs in the background (Roblox may be slow to answer).
function PackService.startNight(going: { Player })
	for _, player in Players:GetPlayers() do
		player:SetAttribute("PackPals", 0)
	end
	for _, player in going do
		task.spawn(function()
			local n = 0
			for _, other in going do
				if other ~= player and other.Parent ~= nil and friends(player, other) then
					n += 1
				end
			end
			if player.Parent ~= nil then
				player:SetAttribute("PackPals", n)
			end
		end)
	end
end

-- The Pack bonus multiplier for one dog this night (1 = none).
function PackService.multiplier(player: Player): number
	local pals = player:GetAttribute("PackPals")
	local n = math.clamp(if type(pals) == "number" then pals else 0, 0, Extras.Friends.MaxPals)
	return 1 + n * Extras.Friends.PerPal
end

local function onJoined(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				if friends(player, other) then
					notify(player, `Your friend {other.DisplayName} is here!`, "Info")
					notify(other, `Your friend {player.DisplayName} is here!`, "Info")
				end
			end)
		end
	end
end

-- Init: the join remote. Must not yield.
function PackService:Init()
	Net.Server.on("RequestJoinFriend", Remotes.RequestJoinFriend, onJoinFriend)
end

-- Start: friend hellos.
function PackService:Start()
	Players.PlayerAdded:Connect(function(player)
		task.delay(4, onJoined, player) -- after their screen is up
	end)
end

return PackService
