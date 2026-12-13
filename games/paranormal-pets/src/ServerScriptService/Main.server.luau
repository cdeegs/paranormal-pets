--!strict
-- Paranormal Pets overlay of kit Main.server: same file, game services in ORDER instead of TableKit/SimKit.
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
	-- Paranormal Pets (after Data/Analytics/Economy). TableKit and SimKit are not used by this game.
	"Pets/NoiseService", -- who made a noise where (barks, loud creatures)
	"Pets/DogService", -- stamina, sprint, bark
	"Pets/CarryService", -- grab, drop, toss (the server owns who carries what)
	"Pets/CageService", -- spook cages you unlock (before CreatureService, which cages each spook it spawns)
	"Pets/CreatureService", -- creature and relic spawns, run-back
	"Pets/SquadPoolService", -- the shared coin pool for one run
	"Pets/ExpeditionService", -- the run itself: Dawn timer, banking, end of run
	"Pets/LamplighterService", -- the monster
	"Pets/GardenerService", -- map 3's monster, her lanterns and vines
	"Pets/SeaEelService", -- the ghost eel of the lighthouse sea
	"Pets/TideService", -- the lighthouse's tide, storm and lamp beam (Config/MapRules)
	"Pets/RidesService", -- the carnival's moving rides and the cages that ride them
	"Pets/ParadeService", -- the carnival's midnight parade: ride a float, safe from his lights
	"Pets/PetTraitService", -- one pet trait per map: lighthouse pets scared of water, carnival pets floaty
	"Pets/GhostService", -- caught players float and ping
	"Pets/ExtrasService", -- rare nights, push your luck, book, weekly goal, cosmetics
	"Pets/ComebackService", -- daily gifts, Pet of the Week, treats (Config/Comeback)
	"Pets/PackService", -- join a friend, the Pack bonus, "your friend is here!" (Config/Extras.Friends)
	"Pets/SquadService", -- lobby squads: the Squad tab, invites, the night waits for squad mates (Config/Squad)
	"Pets/GrowService", -- grow pets, snacks, coin cosmetics (Config/PetGrow)
	"Pets/ProgressionService", -- stars, quota and the Doghouse perks
	"Pets/FormService", -- Forms unlock and equip
	"Pets/GlitchService", -- the GL1TCH Kitten event
	"Pets/SettingsService", -- Reduce Flashing
	"Pets/MoveGuardService", -- speed hacks and teleports (Batch 10)
	"Pets/BoatService", -- the drivable bank boat
	"Pets/PetFollowService", -- your equipped pet trots behind you
	"Pets/ShowcaseService", -- lobby plots that show off your collection
	"Pets/LobbyService", -- the lobby portal that starts the game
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
