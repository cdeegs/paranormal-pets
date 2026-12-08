--!strict
-- ServerScriptService/Main.server: the ONLY server Script (Game Bible 49, race-ducks pattern).
--   1. Net.Server.boot(): ERRORS (stops the boot loudly) if an authored remote is missing from ReplicatedStorage.Remotes
--   2. Shared/Boot: require every service in ORDER (pcall each), warn about ORDER entries with no module and about
--      modules under Services that are NOT in ORDER, then every Init(self), then every Start(self), each in pcall.
-- A new service joins ORDER in the same commit. Folder paths work: "TableKit/TableKitService".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Boot = require(ReplicatedStorage.Shared.Boot)
local Net = require(ReplicatedStorage.Shared.Net.Net)

-- Foundation first (flags, data, analytics, money), then purchases, live ops, genre services, admin, audit last.
local ORDER = {
	"FlagService", -- kill switches before anything reads them
	"SoftShutdown", -- DataService asks it whether a player came from a holding server
	"DataService", -- ProfileStore session; installs Net's "profile loaded" gate
	"AnalyticsService", -- budgeted wrapper + onboarding funnel
	"EconomyService", -- the only money path
	"PurchaseService", -- the one ProcessReceipt
	"PassService",
	-- Genre services (after Data/Analytics/Economy: they pay through EconomyService and log funnel steps).
	"TableKit/TableKitService", -- seated rounds (kit/TableKit.md); errors at Init until builders 40-41 have run
	-- SimKit (kit/SimKit.md): collector/simulator systems. Each stays idle in a place with no SimKit content.
	"SimKit/PlotService", -- authored plot slots (tag SimKitPlot) -> players
	"SimKit/UnitService", -- owned units, slots, income, collect, sell, inventory stacks
	"SimKit/ShopService", -- global clock-seeded restock shop + odds rolls
	"SimKit/ConveyorService", -- seeded unit stream on an authored path (Steal-a formats)
	"SimKit/StealService", -- base lock, steal, carry, recover
	"SimKit/ProgressService", -- rebirth, index milestones, offline earnings, funnel steps
	"AdminService", -- server-gated commands
	"LiveGuard", -- boot audit last: sees every other service's state
}

-- ReplicatedFirst EarlyGui (race-ducks) copies screens into PlayerGui as soon as they have fully replicated; these
-- counts tell it when each one is whole. Stamped before any player joins.
local guiCount = 0
for _, gui in StarterGui:GetChildren() do
	if gui:IsA("LayerCollector") then
		gui:SetAttribute("ReplicaCount", #gui:GetDescendants())
		guiCount += 1
	end
end
StarterGui:SetAttribute("GuiCount", guiCount)

Net.Server.boot()
Boot.run(script.Parent:WaitForChild("Services"), ORDER, "server")
