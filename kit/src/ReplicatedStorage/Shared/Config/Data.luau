--!strict
-- Shared/Config/Data: the save template and what replicates to the owner. Data only.
-- The template must match Shared/Types.PlayerData and its Version must equal Shared/Migrations.CURRENT_VERSION
-- (tests/Migrations.spec checks both).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)

local Template: Types.PlayerData = {
	Version = 1,
	Money = Economy.StartingMoney,
	LifetimeMoney = 0,
	Receipts = {},
	OneTime = {},
	FunnelSteps = {},
	FunnelVersion = 0,
	Stats = { RobuxSpent = 0, Joins = 0, PlaySeconds = 0, TableMatchesPlayed = 0 },
	Settings = { Music = 0.5, Sfx = 0.8, ReduceFlashing = false }, -- race-ducks default mix (music under SFX)
	LastSeen = 0,
	LastSessionSeconds = 0,
	Pets = { Forms = {}, Equipped = "", Banked = {}, Runs = 0, Stars = {}, Perks = {}, Streak = 0, BestStreak = 0, BoostUntil = 0, Daily = { Day = 0, LoginStreak = 0, Progress = {}, Done = {} }, Book = {}, BookClaimed = {}, Owned = {}, Wear = { Collar = "", Hat = "", Trail = "" }, Weekly = { Week = 0, Progress = 0, Done = false }, Pet = "", Role = "Carrier", Gift = { Last = 0, Streak = 0, Forgiven = false }, Treats = 0, EventWeek = { Week = 0, Count = 0, Got = {} }, Grow = {}, Lucky = 0 },
	Sim = {
		Units = {},
		NextUid = 1,
		Items = {},
		Bank = 0,
		Rebirths = 0,
		Index = {},
		Milestones = {},
		Shop = { Cycle = -1, Bought = {} },
		Stats = { Bought = 0, Sold = 0, Steals = 0, StolenFrom = 0, Rolls = 0, Collects = 0 },
	},
}

local Data = {
	-- Never rename on a live game: a new name means everyone starts over (Tech - Data Persistence §3).
	StoreName = "PlayerData_v1",
	KeyPrefix = "Player_", -- key = KeyPrefix .. UserId (static pattern lets Roblox's right-to-erasure find it)
	Template = Template,
	-- Top-level keys mirrored to the owning client (DataSnapshot / DataChanged). Receipts stay server-only.
	ReplicatedKeys = { "Money", "LifetimeMoney", "OneTime", "Stats", "Settings", "Sim", "Pets" }, -- Sim: SimKit (deltas only)
	LoadFailMessage = "We couldn't load your data, so nothing was changed. Please rejoin in a moment!",
	SessionLostMessage = "Your data was opened on another server. Please rejoin!",
	-- DataService sends changed paths per frame (Bible 56a); more than this many in one key -> the whole key once.
	DeltaMaxPaths = 32,
	-- How long SaveNow waits for ProfileStore to confirm a save.
	SaveTimeoutSeconds = 15,
}

return Data
