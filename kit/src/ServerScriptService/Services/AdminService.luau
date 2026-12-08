--!strict
-- AdminService: a few live-ops commands, gated ON THE SERVER on every call (Game Bible 56c). The client only sends
-- AdminCommand(command, a?, b?) strings; a non-admin sending one is a violation. Admins: ServerScriptService/AdminList
-- (+ the place owner), and anyone in Studio. Commands (kept small on purpose; race-ducks AdminService is the big one):
--   money <amount> [userId]       give coins through EconomyService (reason "Admin"), capped at LiveOps.Admin.MaxGive
--   flag <Name> <on|off>          FlagService.Set for every server
--   kick <userId>                 kick with a friendly message
--   audit                         print the LiveGuard audit
--   receipt <ProductKey>          Studio only: run the whole paid ProcessReceipt path with a fake receipt
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local LiveOps = require(ReplicatedStorage.Shared.Config.LiveOps)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local AdminList = require(script.Parent.Parent.AdminList)
local EconomyService = require(script.Parent.EconomyService)
local FlagService = require(script.Parent.FlagService)
local PurchaseService = require(script.Parent.PurchaseService)
local LiveGuard = require(script.Parent.LiveGuard)

local AdminService = {}

function AdminService.IsAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if AdminList.UserIds[player.UserId] ~= nil then
		return true
	end
	return AdminList.OwnerIsAdmin and game.CreatorId ~= 0 and player.UserId == game.CreatorId
end

local function reply(player: Player, text: string, kind: string?)
	Net.Server.fire(player, "Notify", text, kind or "Info")
end

local function targetOf(player: Player, arg: string?): Player?
	if arg == nil or arg == "" then
		return player
	end
	local id = tonumber(arg)
	return if id then Players:GetPlayerByUserId(id) else nil
end

local commands: { [string]: (player: Player, a: string?, b: string?) -> () } = {}

commands.money = function(player: Player, a: string?, b: string?)
	local amount = tonumber(a or "")
	local target = targetOf(player, b)
	if amount == nil or amount <= 0 or amount > LiveOps.Admin.MaxGive or target == nil then
		reply(player, "Usage: money <amount> [userId]", "Bad")
		return
	end
	local added = EconomyService.AddMoney(target, amount, "Admin")
	reply(player, `Gave {added} to {target.Name}`, "Good")
	print(`[Admin] {player.Name} gave {added} to {target.Name} ({target.UserId})`)
end

commands.flag = function(player: Player, a: string?, b: string?)
	if a == nil or (b ~= "on" and b ~= "off") then
		reply(player, "Usage: flag <Name> <on|off>", "Bad")
		return
	end
	if FlagService.Set(a, b == "on", player.Name) then
		reply(player, `Flag {a} is {b}`, "Good")
	else
		reply(player, `Unknown flag {a}`, "Bad")
	end
end

commands.kick = function(player: Player, a: string?)
	local id = tonumber(a or "")
	local target = if id then Players:GetPlayerByUserId(id) else nil
	if target == nil or target == player then
		reply(player, "Usage: kick <userId>", "Bad")
		return
	end
	print(`[Admin] {player.Name} kicked {target.Name} ({target.UserId})`)
	target:Kick("You were removed by a moderator.")
end

commands.audit = function(player: Player)
	local lines = LiveGuard.Audit()
	reply(player, if #lines == 0 then "LiveGuard: clean" else `LiveGuard: {#lines} finding(s), see output`, "Info")
	for _, line in lines do
		print("[LiveGuard] " .. line)
	end
end

commands.receipt = function(player: Player, a: string?)
	local def = if a then Products.Items[a] else nil
	if not RunService:IsStudio() or def == nil or def.Id == 0 then
		reply(player, "Studio only: receipt <ProductKey with a real Id>", "Bad")
		return
	end
	local decision = PurchaseService._processReceipt({
		PlayerId = player.UserId,
		ProductId = def.Id,
		PurchaseId = "Studio-" .. HttpService:GenerateGUID(false),
		CurrencySpent = 0,
	})
	reply(player, `receipt {a}: {decision.Name}`, "Info")
end

function AdminService.Init(_self: any)
	Net.Server.on("AdminCommand", Remotes.AdminCommand, function(player: Player, command: string, a: string?, b: string?)
		if not AdminService.IsAdmin(player) then
			Net.Server.violation(player, `AdminCommand from a non-admin ({command})`)
			return
		end
		if not FlagService.On("AdminPanel") then
			reply(player, "Admin panel is switched off", "Bad")
			return
		end
		local run = commands[string.lower(command)]
		if run == nil then
			reply(player, `Unknown command {command}`, "Bad")
			return
		end
		run(player, a, b)
	end)
end

function AdminService.Start(_self: any)
	Players.PlayerAdded:Connect(function(player: Player)
		player:SetAttribute("IsAdmin", AdminService.IsAdmin(player)) -- display only (shows the admin button)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("IsAdmin", AdminService.IsAdmin(player))
	end
end

return AdminService
