--!strict
-- SquadPoolService: the shared squad coin pool for this run (Batch 4); the even split on the results screen is Batch 6.
-- The total is also a Workspace attribute (SquadPool) so a player who joins late sees it at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)

local SquadPoolService = {}

local total = 0
local banked: { string } = {} -- ids banked this run, in order

-- Adds coins from a banked item and tells every player.
function SquadPoolService.add(amount: number, itemId: string)
	total += amount
	table.insert(banked, itemId)
	Workspace:SetAttribute("SquadPool", total)
	Net.Server.fireAll("SquadPoolChanged", total, amount, itemId)
end

-- Returns the pool right now.
function SquadPoolService.total(): number
	return total
end

-- Returns the ids banked this run.
function SquadPoolService.bankedList(): { string }
	return table.clone(banked)
end

-- Empties the pool for a new run.
function SquadPoolService.reset()
	total = 0
	banked = {}
	Workspace:SetAttribute("SquadPool", 0)
	Net.Server.fireAll("SquadPoolChanged", 0, 0, "")
end

-- Init: the pool starts empty. Must not yield.
function SquadPoolService:Init()
	Workspace:SetAttribute("SquadPool", 0)
end

-- Start: nothing to start.
function SquadPoolService:Start() end

return SquadPoolService
