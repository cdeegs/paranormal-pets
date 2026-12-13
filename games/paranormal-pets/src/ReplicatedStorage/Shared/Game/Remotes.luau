--!strict
-- Shared/Game/Remotes: Paranormal Pets' remote list (Shared/Net/Remotes merges it into the one registry).
-- After editing, run kit/tools/build_remotes.luau in Studio Edit mode and save; nothing makes remotes at runtime.
-- The client asks and the server decides: every ToServer remote only says what the player WANTS to do. Net checks
-- the rate limit and every argument (type, range) before a handler runs; handlers still check distance and state.
local Validate = require(script.Parent.Parent.Util.Validate)
local Creatures = require(script.Parent.Parent.Config.Creatures)
local Progression = require(script.Parent.Parent.Config.Progression)
local Extras = require(script.Parent.Parent.Config.Extras)
local PetGrow = require(script.Parent.Parent.Config.PetGrow)

export type Def = {
	dir: "ToServer" | "ToClient",
	kind: "Event" | "Unreliable" | "Function",
	args: { Validate.Validator }?,
	rate: number?,
	burst: number?,
	check: ((player: Player, ...any) -> (boolean, string?))?,
	beforeLoad: boolean?,
	note: string?,
}

local MAP_RADIUS = 2048 -- no real map position is further than this from the origin

local Remotes: { [string]: Def } = {
	-- Batch 1: dog controller
	RequestSprint = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 6,
		burst = 10,
		note = "(wantsSprint: boolean) server checks stamina and sets WalkSpeed",
	},
	RequestBark = {
		dir = "ToServer",
		kind = "Event",
		args = {},
		rate = 2,
		burst = 3,
		note = "() server checks the cooldown and an empty mouth, plays the bark for everyone, makes noise",
	},

	-- Batches 2 and 3: grab, drop, toss
	RequestGrab = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.instance("Model") },
		rate = 4,
		burst = 6,
		note = "(target: Model) server checks range from the MouthAttachment, empty mouth, speed, and that it is grabbable",
	},
	RequestDrop = {
		dir = "ToServer",
		kind = "Event",
		args = {},
		rate = 4,
		burst = 6,
		note = "() drop whatever is in your mouth",
	},
	RequestBank = {
		dir = "ToServer",
		kind = "Event",
		args = {},
		rate = 2,
		burst = 3,
		note = "() send what is in your mouth to the boat; server checks you are within Bank.RemoteBankRange of the bank disc",
	},
	RequestToss = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.number({ min = 0, max = 1 }) },
		rate = 2,
		burst = 4,
		note = "(charge: 0..1) server turns the charge into a throw speed from Config/Carry",
	},

	RequestPushLuck = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 2,
		burst = 4,
		note = "(want: boolean) lobby vote for a harder, better paying night; the server tallies it when the night starts",
	},
	RequestEquip = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Extras.CosmeticById) },
		rate = 2,
		burst = 4,
		note = "(cosmeticId: string) wear or take off a cosmetic you own",
	},

	RequestPet = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Creatures.ById) },
		rate = 2,
		burst = 4,
		note = "(creatureId: string) equip that creature as your pet (or put it away if it is already equipped); needs at least one banked",
	},
	RequestRole = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Extras.RoleById) },
		rate = 2,
		burst = 4,
		note = "(roleId: string) lobby only: Carrier, Scout or Decoy",
	},
	RequestNextNight = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 2,
		burst = 4,
		note = "(want: boolean) on the results screen: go straight into the next night when the results end",
	},
	RequestCageHold = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 6,
		burst = 10,
		note = "(hold: boolean) work (or let go of) the nearest closed cage lock in reach: the Action button, and E when the padlock is off screen",
	},

	RequestBuyPerk = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Progression.PerkById) },
		rate = 2,
		burst = 4,
		note = "(perkId: string) Doghouse: buy the next level of a dog perk; the server checks the level cap, your coins and that you are in the lobby",
	},

	-- Batch 6: ghosts
	RequestPing = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.vector3(MAP_RADIUS) },
		rate = 1,
		burst = 3,
		note = "(position: Vector3) ghosts only; server checks you are a ghost and the cooldown",
	},

	-- Boat (bank boat)
	BoatInput = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.number({ min = -1, max = 1 }), Validate.number({ min = -1, max = 1 }) },
		rate = 30,
		burst = 45,
		note = "(throttle -1..1, steer -1..1) only the seated driver's keys count; server drives the boat",
	},

	-- Batch 7: Forms
	RequestEquipForm = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Creatures.ById) },
		rate = 2,
		burst = 4,
		note = "(formId: string) server checks you unlocked it",
	},

	-- Map 2 testing: the Studio Admin bar (F2) teleport buttons. LobbyService ignores it outside Studio.
	RequestStudioTeleport = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.enum({ "Carnival", "Lobby" }) },
		rate = 1,
		burst = 2,
		note = "(where: 'Carnival' | 'Lobby') Studio only: the server moves your dog there",
	},

	-- Batch 8: settings
	RequestSetReduceFlashing = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 1,
		burst = 3,
		note = "(on: boolean) saved in your profile",
	},
	RequestSetMusic = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 1,
		burst = 3,
		note = "(on: boolean) music on/off, saved in your profile (Settings.Music)",
	},
	RequestSetSfx = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 1,
		burst = 3,
		note = "(on: boolean) sound effects on/off, saved in your profile (Settings.Sfx)",
	},
	RequestSquadAnswer = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.number({ min = 1, max = 1e13, integer = true }), Validate.boolean() },
		rate = 2,
		burst = 4,
		note = "(fromUserId: number, yes: boolean) answer a lobby squad invite",
	},
	RequestSquadInvite = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.number({ min = 1, max = 1e13, integer = true }) },
		rate = 2,
		burst = 4,
		note = "(userId: number) ask a dog in the lobby to join your squad (the Squad tab)",
	},
	RequestSquadLeave = {
		dir = "ToServer",
		kind = "Event",
		args = {},
		rate = 1,
		burst = 3,
		note = "() leave your lobby squad",
	},
	RequestSquadReady = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 2,
		burst = 4,
		note = "(on: boolean) the Ready button in the Squad tab / squad chip: when every dog in the squad is ready, they all go in together",
	},
	RequestSquadMap = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.enum({ "Lighthouse", "Carnival", "Greenhouse" }) },
		rate = 2,
		burst = 4,
		note = "(mapId) the squad leader picks where the squad goes (the map button in the Squad tab)",
	},
	RequestEndingSeen = {
		dir = "ToServer",
		kind = "Event",
		args = {},
		rate = 1,
		burst = 2,
		note = "() the ending played to the end (or was skipped): saved as Pets.EndingSeen so it does not play by itself again",
	},
	SquadInvite = {
		dir = "ToClient",
		kind = "Event",
		note = "(fromUserId: number, fromName: string) a dog asked you to join its squad",
	},
	SquadChanged = {
		dir = "ToClient",
		kind = "Event",
		note = "({ names: {string}, ready: {boolean}, map: string, leader: number, going: number? }) your squad, who is ready (pressed Ready or in the map), where it goes, who picks, and when it goes in (server time); empty = no squad",
	},
	RequestSetMouseTurn = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.boolean() },
		rate = 2,
		burst = 4,
		note = "(on: boolean) PC camera: the mouse turns the camera during a night (Settings.MouseTurn)",
	},
	RequestSetVolume = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.enum({ "Music", "Sfx" }), Validate.number({ min = 0, max = 1 }) },
		rate = 4,
		burst = 8,
		note = "(key: 'Music' | 'Sfx', level: 0..1) the Settings sliders, saved in your profile (Settings.Music / Settings.Sfx)",
	},

	-- Come back tomorrow, pet growing, snacks and friends (2026-12-11)
	RequestClaimGift = {
		dir = "ToServer",
		kind = "Event",
		args = {},
		rate = 1,
		burst = 3,
		note = "() claim today's daily gift; the server checks the day (Config/Comeback)",
	},
	RequestGrowPet = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Creatures.ById) },
		rate = 2,
		burst = 4,
		note = "(creatureId: string) lobby only: grow that pet one stage; the server checks you rescued it, its level, your coins and treats",
	},
	RequestNamePet = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Creatures.ById) },
		rate = 3,
		burst = 6,
		note = "(creatureId: string) lobby only: give that rescued pet a new name; the server picks it from Config/PetNames (nothing is typed)",
	},
	RequestBuySnack = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(PetGrow.SnackById) },
		rate = 2,
		burst = 4,
		note = "(snackId: string) lobby only: a Lucky Bone or a Treat Bag for coins",
	},
	RequestBuyCosmetic = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.keyOf(Extras.CosmeticById) },
		rate = 2,
		burst = 4,
		note = "(cosmeticId: string) lobby only: buy a coin cosmetic (one with Coins in Config/Extras)",
	},
	RequestJoinFriend = {
		dir = "ToServer",
		kind = "Event",
		args = { Validate.number({ min = 1, max = 1e13, integer = true }) },
		rate = 0.5,
		burst = 2,
		note = "(userId: number) lobby only: teleport to the server a Roblox friend is playing in",
	},

	-- Server -> client facts
	StaminaSync = {
		dir = "ToClient",
		kind = "Unreliable",
		note = "(value: number, sprinting: boolean) the server's stamina, 10 per second; your screen predicts and then eases toward it",
	},
	BarkPlayed = {
		dir = "ToClient",
		kind = "Event",
		note = "(userId: number) play that dog's bark sound and bark effect",
	},
	NoiseMade = {
		dir = "ToClient",
		kind = "Unreliable",
		note = "(position: Vector3, radius: number) for the noise ring effect",
	},
	CarryChanged = {
		dir = "ToClient",
		kind = "Event",
		note = "(carrierUserId: number, itemId: string?) nil itemId = mouth is empty",
	},
	CarryRefused = {
		dir = "ToClient",
		kind = "Event",
		note = "(reason: string) why the server turned down your grab, shown as a short toast",
	},
	ExpeditionStateChanged = {
		dir = "ToClient",
		kind = "Event",
		note = "(state: string, endsAt: number) Lobby | Countdown | Running | Glitch | Results; endsAt is server time",
	},
	SquadPoolChanged = {
		dir = "ToClient",
		kind = "Event",
		note = "(total: number, delta: number, itemId: string)",
	},
	BecameGhost = {
		dir = "ToClient",
		kind = "Event",
		note = "(userId: number) play the poof",
	},
	PingPlaced = {
		dir = "ToClient",
		kind = "Event",
		note = "(position: Vector3, fromUserId: number)",
	},
	ResultsShown = {
		dir = "ToClient",
		kind = "Event",
		note = "(results: { total: number, share: number, banked: { string } })",
	},
	FormUnlocked = {
		dir = "ToClient",
		kind = "Event",
		note = "(formId: string) the big New Form! pop-up",
	},
}

return Remotes
