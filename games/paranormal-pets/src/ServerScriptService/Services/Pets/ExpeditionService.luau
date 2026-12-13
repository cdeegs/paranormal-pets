--!strict
-- ExpeditionService: one run (Batch 4): Lobby, Countdown, Running (the Dawn timer, banking at the van), Results, then Lobby again.
-- The state is a pair of Workspace attributes (RunState, RunEndsAt = server time) so late joiners see it; the
-- ExpeditionStateChanged remote tells the clients the moment it changes. Ghosts, the Lamplighter and the results screen come later.
-- Banking rules are in Pets/BankRules; "Auto" (default) banks an item the moment you carry it into the van zone.
-- (Named Expedition because "RunService" is a built-in Roblox service.)
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CarryConfig = require(ReplicatedStorage.Shared.Config.Carry)
local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local SquadConfig = require(ReplicatedStorage.Shared.Config.Squad)
local SquadService = require(script.Parent.SquadService)
local Expedition = require(ReplicatedStorage.Shared.Config.Expedition)
local Lamp = require(ReplicatedStorage.Shared.Config.Lamplighter)
local BankRules = require(ReplicatedStorage.Shared.Pets.BankRules)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local CarryService = require(script.Parent.CarryService)
local CreatureService = require(script.Parent.CreatureService)
local LamplighterService = require(script.Parent.LamplighterService)
local GardenerService = require(script.Parent.GardenerService)
local TideService = require(script.Parent.TideService)
local RidesService = require(script.Parent.RidesService)
local ParadeService = require(script.Parent.ParadeService)
local PetTraitService = require(script.Parent.PetTraitService)
local GreenhouseConfig = require(ReplicatedStorage.Shared.Config.Greenhouse)
local GhostService = require(script.Parent.GhostService)
local PurchaseService = require(script.Parent.Parent.PurchaseService)
local EconomyService = require(script.Parent.Parent.EconomyService)
local FormService = require(script.Parent.FormService)
local ProgressionService = require(script.Parent.ProgressionService)
local ExtrasService = require(script.Parent.ExtrasService)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)
local ProgressionRules = require(ReplicatedStorage.Shared.Pets.ProgressionRules)
local GlitchService = require(script.Parent.GlitchService)
local SquadPoolService = require(script.Parent.SquadPoolService)
local BoatService = require(script.Parent.BoatService)
local LobbyService = require(script.Parent.LobbyService)
local MapPlaces = require(ReplicatedStorage.Shared.Pets.MapPlaces)
local Fun = require(ReplicatedStorage.Shared.Config.Fun)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)

local Comeback = require(ReplicatedStorage.Shared.Config.Comeback)
local ComebackService = require(script.Parent.ComebackService)
local PackService = require(script.Parent.PackService)
local GrowService = require(script.Parent.GrowService)

local ExpeditionService = {}

local state = "Lobby"
local soloGhostSince: number? = nil -- os.clock() when the lone dog was caught
local comboCount = 0
local lastBankAt = -math.huge
local nightNumber = 1 -- the squad streak + 1 (shown in the results)
local runLevel = 0 -- the squad's streak level for the current night (0 = a fresh night)
local runSquad = 1 -- dogs that went in tonight (the quota scales with it, Config/Progression.SquadScale)
local starMomentDone = false -- tonight's star pet has appeared (Config/Fun.StarMoment)
local allRescuedDone = false -- every pet is out: dawn came early tonight (Config/Expedition.Escape.AllRescued)
local firstNightCalm = false -- a brand-new dog's first night: the Lamplighter sleeps until the first pet is on the boat
local runFreeStar = false -- a rookie is in the squad: rescuing anything earns star 1 (Config/Onboarding.Rookie.FreeStarNights)
local endsAt = 0
local restingSince: { [Instance]: number } = {} -- "Drop" mode: when a loose item first sat in the zone

-- Returns the center of the run map's bank disc (the boat at the lighthouse, the train at the carnival), or nil if it isn't built.
local function zoneCenter(): Vector3?
	local zone = MapPlaces.bankZone()
	return if zone then zone.Position else nil
end

-- The map's monster. Lighthouse: the Lamplighter. Carnival: the Ringmaster (the same brain, Config/Lamplighter.Ringmaster).
-- Greenhouse: the Gardener (her own brain: GardenerService).
local function spawnMonster(mapId: string)
	if mapId == "Greenhouse" then
		GardenerService.spawn()
	else
		LamplighterService.spawn(mapId)
	end
end

-- A greenhouse lantern is carried like a pet but never banks.
local function banks(item: Instance?): boolean
	return item ~= nil and item:GetAttribute(CarryConfig.ItemIdAttribute) ~= GreenhouseConfig.ItemId
end

-- Flat (ground) distance between two points.
local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- Moves to a new state, publishes it, and tells every player.
local function setState(new: string, seconds: number)
	state = new
	endsAt = Workspace:GetServerTimeNow() + seconds
	Workspace:SetAttribute("RunState", state)
	Workspace:SetAttribute("RunEndsAt", endsAt)
	Net.Server.fireAll("ExpeditionStateChanged", state, endsAt)
end

-- A little burst of sparkles over the bank disc when something banks (made on the server so everyone sees it).
local function bankSparkle()
	local center = zoneCenter()
	if center == nil then
		return
	end
	local part = Instance.new("Part")
	part.Name = "BankSparkle"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.Position = center + Vector3.new(0, 3, 0)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.6, 1.1)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Acceleration = Vector3.new(0, -14, 0)
	emitter.Size = NumberSequence.new(0.7, 0)
	emitter.LightEmission = 1
	emitter.Color = ColorSequence.new(Color3.fromRGB(255, 226, 120), Color3.fromRGB(255, 255, 255))
	emitter.Parent = part
	part.Parent = Workspace
	emitter:Emit(26)
	task.delay(2, function()
		part:Destroy()
	end)
end

-- True if this item is the night's jackpot creature (Config/Fun.Jackpot).
local function isJackpot(item: Instance?): boolean
	return item ~= nil and item:GetAttribute(Fun.Jackpot.Attribute) == true
end

-- Banks one item: the coins go into the pool. A jackpot creature pays Fun.Jackpot.Multiplier times its value.
local function bankItem(itemId: string, jackpot: boolean?, spiritOf: any?, carrier: Player?)
	if itemId == Expedition.Rescue.ItemId then
		-- A friend's spirit reached the boat (Config/Expedition.Rescue): they are back on their paws on the boat. No coins for the pool.
		local center = zoneCenter()
		local saved = if type(spiritOf) == "number" and center then GhostService.rescue(spiritOf, center) else nil
		if saved then
			bankSparkle()
			if carrier and carrier ~= saved and Expedition.Rescue.RescueCoins > 0 then
				EconomyService.AddMoney(carrier, Expedition.Rescue.RescueCoins, "Rescue")
			end
			if carrier and carrier ~= saved then
				ExtrasService.awardBadge(carrier, "SavedFriend")
			end
			for _, p in Players:GetPlayers() do
				if LobbyService.isInMap(p) then
					local text = if p == saved then (if carrier then `{carrier.DisplayName} saved you!` else "You're back!")
						elseif p == carrier then `You saved {saved.DisplayName}! +{Expedition.Rescue.RescueCoins}`
						else `{saved.DisplayName} is back!`
					Net.Server.fire(p, "Notify", text, if p == carrier then "Reward" else "Good")
				end
			end
		end
		return
	end
	local value = BankRules.valueOf(itemId)
	if value and jackpot then
		value *= Fun.Jackpot.Multiplier
		for _, player in Players:GetPlayers() do
			if LobbyService.isInMap(player) then
				Net.Server.fire(player, "Notify", "Jackpot pet rescued!", "Reward")
			end
		end
	end
	if value and itemId == ComebackService.eventPet() then
		value *= Comeback.EventValue -- the Pet of the Week (Config/Comeback)
	end
	if value then
		-- Combo: banking again soon, with no chase in between, pays a little more each time.
		local nowc = os.clock()
		if nowc - lastBankAt > Extras.Combo.Window then
			comboCount = 0
		end
		comboCount += 1
		lastBankAt = nowc
		local comboMult = math.min(Extras.Combo.Max, 1 + Extras.Combo.Step * (comboCount - 1))
		value = math.floor(value * comboMult)
		Workspace:SetAttribute("Combo", comboMult)
		Workspace:SetAttribute("ComboEnds", Workspace:GetServerTimeNow() + Extras.Combo.Window)
		bankSparkle()
		local inRun: { Player } = {}
		for _, player in Players:GetPlayers() do
			if LobbyService.isInMap(player) then
				table.insert(inRun, player)
			end
		end
		ProgressionService.onBanked(inRun, itemId, value)
		if firstNightCalm then
			firstNightCalm = false
			LamplighterService.endSafeIn(Lamp.FirstNightAfterRescue)
			for _, player in inRun do
				Net.Server.fire(player, "Notify", "The Lamplighter woke up!", "Info")
			end
		end
		SquadPoolService.add(value, itemId)
		FormService.onBanked(itemId, inRun)
	end
end

-- Runs every frame while a run is on: banks what is carried (or loose, per Config) inside the van zone.
local function checkBanking(center: Vector3)
	local running = state == "Running"
	if Expedition.Bank.Mode == "Auto" then
		for _, player in Players:GetPlayers() do
			local item = CarryService.carriedItem(player)
			local root = if item then item.PrimaryPart else nil
			if item and root and banks(item) then
				local ok = BankRules.shouldBank({
					running = running,
					carried = true,
					thrown = false,
					distance = flatDistance(root.Position, center),
					restSeconds = 0,
				})
				if ok then
					local jackpot, spiritOf = isJackpot(item), item:GetAttribute("SpiritOf")
					local id = CarryService.consume(player)
					if id then
						bankItem(id, jackpot, spiritOf, player)
					end
				end
			end
		end
		-- A throw that hits the boat (or lands on it) is collected on the spot instead of bouncing away.
		for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
			local root = (item :: Model).PrimaryPart
			local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
			-- only things a dog has carried (thrown or dropped at the boat); a spook still in its cage or never picked up never banks itself
			if root and type(id) == "string" and banks(item) and item:GetAttribute("WasCarried") == true and item:GetAttribute("Caged") ~= true then
				local carried = item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil
				local flat = flatDistance(root.Position, center)
				if BankRules.looseItemBanks(running, carried, flat, root.Position.Y - center.Y) then
					local jackpot, spiritOf = isJackpot(item), item:GetAttribute("SpiritOf")
					item:Destroy()
					bankItem(id, jackpot, spiritOf, nil)
				end
			end
		end
		return
	end
	local now = os.clock()
	for _, item in CollectionService:GetTagged(CarryConfig.Tag) do
		local root = (item :: Model).PrimaryPart
		local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
		if root and type(id) == "string" and banks(item) and item:GetAttribute("WasCarried") == true and item:GetAttribute("Caged") ~= true then
			local carried = item:GetAttribute(CarryConfig.CarriedByAttribute) ~= nil
			local thrown = item:GetAttribute("Thrown") == true
			local distance = flatDistance(root.Position, center)
			if distance <= Expedition.BankZoneRadius and restingSince[item] == nil then
				restingSince[item] = now
			elseif distance > Expedition.BankZoneRadius then
				restingSince[item] = nil
			end
			local since = restingSince[item]
			local ok = BankRules.shouldBank({
				running = running,
				carried = carried,
				thrown = thrown,
				distance = distance,
				restSeconds = if since then now - since else 0,
			})
			if ok then
				restingSince[item] = nil
				local jackpot, spiritOf = isJackpot(item), item:GetAttribute("SpiritOf")
				item:Destroy()
				bankItem(id, jackpot, spiritOf, nil)
			end
		end
	end
end

-- Starts a run: empty pool, fresh creatures and relics.
local function startRun()
	SquadPoolService.reset()
	CarryService.resetNight()
	comboCount = 0
	lastBankAt = -math.huge
	starMomentDone = false
	allRescuedDone = false
	Workspace:SetAttribute("StarPetAt", nil)
	Workspace:SetAttribute("Combo", 1)
	-- (The boat is NOT reset here: players are already on the dock or driving by the time the countdown ends. It goes back to its berth when everyone returns to the lobby.)
	restingSince = {}
	local mapId = MapPlaces.runMap()
	local placed = CreatureService.spawnRun(mapId)
	if placed == 0 then
		warn(`[ExpeditionService] nothing spawned on {mapId}: run builders 80_house and 60_test_items (carnival: CarnivalArt.apply(), greenhouse: GreenhouseArt.apply())`)
	end
	spawnMonster(mapId)
	-- each map's own rule (Config/MapRules, fun review 2026-12-13): the lighthouse tide and storm, the carnival's moving rides
	-- and parade, and the map's pet trait
	TideService.startNight(mapId)
	RidesService.startNight(mapId)
	ParadeService.startNight(mapId)
	PetTraitService.startNight(mapId)
	local rookieStart = Workspace:GetAttribute("RunRookieStart") == true and mapId == "Lighthouse"
	firstNightCalm = rookieStart
	if rookieStart then
		LamplighterService.extendSafe(Lamp.FirstNightSafeSeconds)
		local dock = BoatService.lighthouseDock()
		if dock then
			CreatureService.spawnGift(dock.Position + Onboarding.Rookie.GiftOffset) -- night 1: a free Sheet Pup right by the boat
		end
	end
	if mapId == "Lighthouse" then
		GlitchService.onRunStart() -- the GL1TCH Kitten event lives in the lighthouse (its exits and glitch portal)
	end
	local going: { Player } = {}
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			table.insert(going, player)
		end
	end
	nightNumber = ProgressionService.levelFor(going) + 1
	-- The Moon Week (Config/Expedition.Week): which night of the week this is, and whether it is the Full Moon finale.
	local weekNight = (nightNumber - 1) % Expedition.Week.Nights + 1
	local finale = weekNight == Expedition.Week.Nights
	-- The star goal follows the week (night 1 easiest, Full Moon hardest), not the endless streak: every new week starts easy again.
	runLevel = weekNight - 1 + ExtrasService.startNight(going, weekNight)
	PackService.startNight(going) -- the Pack bonus: real friends in the squad
	runSquad = math.max(1, #going)
	runFreeStar = false
	for _, player in going do
		if FormService.runsOf(player) < Onboarding.Rookie.FreeStarNights then
			runFreeStar = true
		end
	end
	Workspace:SetAttribute("RunSquad", runSquad)
	Workspace:SetAttribute("RunFreeStar", runFreeStar)
	Workspace:SetAttribute("RunWeekNight", weekNight)
	Workspace:SetAttribute("RunWeekNights", Expedition.Week.Nights)
	Workspace:SetAttribute("RunFinale", finale)
	local theme = Extras.EventById[(Workspace:GetAttribute("RunEvent") :: string?) or ""]
	if finale then
		CreatureService.setJackpots(Expedition.Week.FinaleJackpots)
	elseif theme and theme.Jackpots then
		CreatureService.setJackpots(theme.Jackpots)
	end
	if Workspace:GetAttribute("RunRookie") == true then
		LamplighterService.extendSafe(Lamp.RookieSafeSeconds)
	else
		-- the jackpot note is for dogs past their first nights (one thing at a time for new dogs)
		for _, player in going do
			Net.Server.fire(player, "Notify", "A gold pet is loose tonight!", "Info")
		end
	end
	Workspace:SetAttribute("RunMap", mapId)
	Workspace:SetAttribute("RunLevel", runLevel)
	Workspace:SetAttribute("RunQuota", ProgressionRules.starTarget(mapId, 1, runLevel, runSquad) or 0)
	setState("Running", Expedition.DawnSeconds)
end

-- Ends a run: everyone lets go, items are cleared, and the squad's payout is announced (the results screen is Batch 6).
-- Dawn's escape (Config/Expedition.Escape): who made it to the boat, who was left out, and what went back in its cage.
-- Only the mouthful is ever at risk: a dog left out still gets its full pay, it just loses what it was carrying.
local function escapeCheck(inRun: { Player }): ({ number }, { number }, { string })
	local home: { number } = {}
	local left: { number } = {}
	local recaged: { string } = {}
	local center = zoneCenter()
	for _, player in inRun do
		local character = player.Character
		local root: any = if character then character.PrimaryPart else nil
		local humanoid: any = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if GhostService.isGhost(player) or root == nil then
			continue -- caught: not home, not "left behind" either
		end
		local onBoat = center ~= nil
			and flatDistance(root.Position, center) <= Expedition.Escape.HomeRadius
			and math.abs(root.Position.Y - center.Y) <= Expedition.Bank.VerticalReach
		local seat: any = if humanoid then humanoid.SeatPart else nil
		if seat and seat:IsDescendantOf(Workspace) and seat.Name == "HelmSeat" then
			onBoat = true
		end
		if onBoat then
			table.insert(home, player.UserId)
		else
			table.insert(left, player.UserId)
			local item = CarryService.carriedItem(player)
			local id = if item then item:GetAttribute(CarryConfig.ItemIdAttribute) else nil
			if type(id) == "string" then
				table.insert(recaged, id)
			end
		end
	end
	return home, left, recaged
end

local function endRun(reason: string)
	Workspace:SetAttribute("RushMult", 1)
	local present: { Player } = {}
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			table.insert(present, player)
		end
	end
	local home, left, recaged = escapeCheck(present)
	local homeSet: { [number]: boolean } = {}
	for _, id in home do
		homeSet[id] = true
	end
	CarryService.dropEveryone()
	LamplighterService.despawn()
	GardenerService.despawn()
	TideService.endNight()
	RidesService.endNight()
	ParadeService.endNight()
	PetTraitService.endNight()
	GlitchService.onRunEnd()
	local total = SquadPoolService.total()
	local share = BankRules.share(total, LobbyService.inMapCount())
	local banked = SquadPoolService.bankedList()
	local inRun: { Player } = {}
	for _, player in Players:GetPlayers() do
		if LobbyService.isInMap(player) then
			table.insert(inRun, player)
		end
	end
	local mapId = MapPlaces.runMap()
	local stars = ProgressionService.recordRun(inRun, mapId, total, runLevel, runSquad, runFreeStar) -- 0..3 stars from the squad pool; moves each streak
	local paid: { [string]: number } = {}
	-- Config/Fun.Pay: coins for each star earned, and new players earn more on their first nights.
	local weekNight: number = (Workspace:GetAttribute("RunWeekNight") :: number?) or 1
	local finale = Workspace:GetAttribute("RunFinale") == true
	local chainBonus = 0
	if stars > 0 then
		chainBonus = if finale then Expedition.Week.FinaleBonus else (Expedition.Week.StepBonus[weekNight] or 0)
		if finale then
			for _, player in inRun do
				ExtrasService.awardBadge(player, "FullMoon")
			end
		end
	end
	local starBonus = 0
	for i = 1, math.min(stars, #Fun.Pay.StarBonus) do
		starBonus += Fun.Pay.StarBonus[i]
	end
	for _, player in inRun do
		local amount = math.floor(ProgressionService.boostedShare(player, share, runLevel) * ExtrasService.nightMultiplier(#inRun)) + starBonus
		if FormService.runsOf(player) < Fun.Pay.NewPlayerNights then
			amount = math.floor(amount * Fun.Pay.NewPlayerMultiplier)
		end
		amount = math.floor(amount * PackService.multiplier(player)) -- the Pack bonus (Config/Extras.Friends)
		amount = math.floor(amount * GrowService.useLucky(player)) -- a Lucky Bone bought in the Doghouse (Config/PetGrow)
		amount += chainBonus -- the Moon Week: a bigger bonus every starred night, a big one on the Full Moon
		if reason == "Dawn" and homeSet[player.UserId] then
			amount += Expedition.Escape.HomeBonus -- made it to the boat before it left
		end
		paid[tostring(player.UserId)] = amount
		FormService.onRunFinished(player, amount)
	end
	-- daily goals pay on their own during the night: the results card shows them too, so the coins add up (v163 review)
	local goals: { [string]: number } = {}
	for _, player in inRun do
		goals[tostring(player.UserId)] = ProgressionService.takeGoalCoins(player)
	end
	CreatureService.clearRun()
	setState("Results", Expedition.ResultsSeconds)
	Net.Server.fireAll("ResultsShown", {
		total = total,
		share = share,
		banked = banked,
		reason = reason,
		stars = stars,
		quota = ProgressionRules.starTarget(mapId, 1, runLevel, runSquad) or 0,
		night = nightNumber,
		event = Workspace:GetAttribute("RunEvent"),
		pushed = Workspace:GetAttribute("RunPush") == true,
		friends = math.max(0, #inRun - 1),
		paid = paid,
		goals = goals,
		home = home,
		left = left,
		recaged = recaged,
		homeBonus = Expedition.Escape.HomeBonus,
		weekNight = weekNight,
		weekNights = Expedition.Week.Nights,
		finale = finale,
		chainBonus = chainBonus,
	})
	ExtrasService.endNight()
end

-- How many dogs in the lobby (not in the map yet) are near tonight's portal: the countdown only waits for them.
local function friendsNearPortal(): number
	local portal = MapPlaces.portal(MapPlaces.runMap())
	if portal == nil then
		return 0
	end
	local n = 0
	for _, player in Players:GetPlayers() do
		if not LobbyService.isInMap(player) then
			local character = player.Character
			local root: any = if character then character.PrimaryPart else nil
			if root and flatDistance(root.Position, portal.Position) <= Expedition.PortalWaitRadius then
				n += 1
			end
		end
	end
	return n
end

-- Advances the run clock once a frame: the lobby waits for players, the others wait for their timer.
-- Pets still waiting on the map: in a cage or loose and not in anyone's mouth. Relics don't count.
local function creaturesLeft(): number
	local live = Workspace:FindFirstChild("Live")
	local items = if live then live:FindFirstChild("Items") else nil
	if items == nil then
		return 0
	end
	local n = 0
	for _, item in items:GetChildren() do
		local id = item:GetAttribute(CarryConfig.ItemIdAttribute)
		if type(id) == "string" and Creatures.ById[id] and item:GetAttribute(CarryConfig.CarriedByAttribute) == nil then
			n += 1
		end
	end
	return n
end

local function onFrame()
	local now = Workspace:GetServerTimeNow()
	local count = LobbyService.inMapCount() -- only dogs that went through the lobby portal
	if state == "Lobby" then
		if count >= Expedition.MinPlayersToStart then
			-- A lone dog does not wait for friends that are not coming (nobody else near the portal), and a brand-new dog's first
			-- night starts even sooner.
			local solo = if Workspace:GetAttribute("RunRookieStart") == true then Onboarding.Rookie.Countdown else Expedition.SoloCountdownSeconds
			setState("Countdown", if friendsNearPortal() == 0 and SquadService.waiting() == 0 then solo else Expedition.CountdownSeconds)
		end
	elseif state == "Countdown" then
		if count < Expedition.MinPlayersToStart then
			setState("Lobby", 0)
		elseif now >= endsAt and SquadService.holdCountdown() then
			setState("Countdown", SquadConfig.HoldSeconds) -- a squad mate is not in yet: wait for them (Config/Squad.MaxWait at most)
		elseif now >= endsAt then
			startRun()
		elseif endsAt - now > Expedition.SoloCountdownSeconds + 0.1 and friendsNearPortal() == 0 and SquadService.waiting() == 0 then
			setState("Countdown", Expedition.SoloCountdownSeconds) -- the friends it was waiting for are in (or walked off): go soon
		end
	elseif state == "Running" then
		-- The last minute: he speeds up, so the final trips are a rush.
		Workspace:SetAttribute("RushMult", if endsAt - now < Expedition.RushSeconds then Expedition.RushSpeed else 1)
		-- Halfway: the star moment (Config/Fun.StarMoment). The clients see StarPetAt and raise the beam.
		if not starMomentDone and endsAt - now <= Fun.StarMoment.SecondsLeft then
			starMomentDone = true
			if CreatureService.starPet() then
				Workspace:SetAttribute("StarPetAt", Workspace:GetServerTimeNow())
				for _, p in Players:GetPlayers() do
					if LobbyService.isInMap(p) then
						Net.Server.fire(p, "Notify", "A Star Pet appeared! Follow the golden beam!", "Reward")
					end
				end
			end
		end
		-- Every pet rescued (none left in a cage or on the ground; one in a dog's mouth still counts as out): the escape starts now.
		if Expedition.Escape.AllRescued and not allRescuedDone and endsAt - now > Expedition.RushSeconds and creaturesLeft() == 0 then
			allRescuedDone = true
			endsAt = now + Expedition.RushSeconds
			Workspace:SetAttribute("RunEndsAt", endsAt)
			Net.Server.fireAll("ExpeditionStateChanged", state, endsAt)
			local text = string.gsub(Expedition.Escape.AllRescuedText, "{ride}", MapPlaces.ride())
			for _, p in Players:GetPlayers() do
				if LobbyService.isInMap(p) then
					Net.Server.fire(p, "Notify", text, "Reward")
				end
			end
		end
		if Workspace:GetAttribute("LamplighterState") == "Chase" then
			comboCount = 0 -- a chase breaks the combo
			Workspace:SetAttribute("Combo", 1)
		end
		if RunService:IsStudio() and Workspace:GetAttribute("StudioEndNight") == true then
			-- Studio only (tools/prepublish): the pre-publish check ends a night at once instead of waiting 4 minutes.
			Workspace:SetAttribute("StudioEndNight", nil)
			endsAt = now
		end
		if count == 0 or now >= endsAt then
			endRun("Dawn")
		elseif GhostService.everyoneIsGhost() then
			if count == 1 then
				-- A lone dog that is caught does not end the night: it floats as a ghost for a few seconds, then is back on its paws.
				local soloPlayer: Player? = nil
				for _, p in Players:GetPlayers() do
					if LobbyService.isInMap(p) then
						soloPlayer = p
					end
				end
				local soloPerks = if soloPlayer then ProgressionService.perksOf(soloPlayer) else {}
				if soloGhostSince == nil then
					soloGhostSince = os.clock()
				elseif os.clock() - soloGhostSince >= math.max(3, Lamp.SoloReviveSeconds - ProgressionRules.quickRevive(soloPerks)) then
					soloGhostSince = nil
					for _, player in Players:GetPlayers() do
						if LobbyService.isInMap(player) and GhostService.reviveOne(player) then
							LamplighterService.grantGrace()
							GardenerService.grantGrace()
						end
					end
				end
			else
				endRun("AllCaught")
			end
		else
			soloGhostSince = nil
		end
	elseif state == "Results" then
		if now >= endsAt then
			local lastMap = Workspace:GetAttribute("RunMap")
			local again: { Player } = {}
			for _, player in Players:GetPlayers() do
				if player:GetAttribute("NextNight") == true then
					player:SetAttribute("NextNight", nil)
					table.insert(again, player)
				end
			end
			GhostService.reviveAll()
			Workspace:SetAttribute("RunRookieStart", false)
			LobbyService.returnAll() -- everyone back to the lobby
			BoatService.reset() -- the boat goes back to its berth at the start dock (nobody is in the map now)
			setState("Lobby", 0)
			-- The "Next night" button: straight back in, on the same map. Wait for the new body to land in the lobby first (entering in the
			-- same frame as the respawn was undone by the lobby spawn, so the button seemed to do nothing).
			task.delay(1.5, function()
				for _, player in again do
					if player.Parent ~= nil and (state == "Lobby" or state == "Countdown") then
						if player.Character == nil then
							player.CharacterAdded:Wait()
							task.wait(0.5)
						end
						LobbyService.enter(player, if type(lastMap) == "string" then lastMap else nil)
					end
				end
			end)
		end
	end
	local center = zoneCenter()
	if center and state == "Running" then
		checkBanking(center)
	end
end

-- The R button: sends what is in your mouth to the boat from up to Bank.RemoteBankRange studs past the bank disc.
local function onRequestBank(player: Player)
	local center = zoneCenter()
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	if center == nil or root == nil or not CarryService.isCarrying(player) then
		return
	end
	local distance = flatDistance(root.Position, center)
	if not BankRules.canSendFromRange(state == "Running", true, distance) then
		return
	end
	if math.abs(root.Position.Y - center.Y) > Expedition.Bank.VerticalReach + 10 then
		return
	end
	local carried = CarryService.carriedItem(player)
	if not banks(carried) then
		return
	end
	local jackpot, spiritOf = isJackpot(carried), if carried then carried:GetAttribute("SpiritOf") else nil
	local id = CarryService.consume(player)
	if id then
		bankItem(id, jackpot, spiritOf, player)
	end
end

-- Init: publish the starting state. Must not yield.
function ExpeditionService:Init()
	PurchaseService.RegisterGrant("Revive", function(player: Player, _data: any, _def: any, _purchaseId: string): boolean
		if GhostService.reviveOne(player) then
			GardenerService.grantGrace()
			LamplighterService.grantGrace() -- a few seconds before he can catch anyone again
			return true
		end
		-- Nothing to revive by the time the receipt arrived (auto-revived, or the night ended): never waste the Robux. Keep it as a
		-- saved Revive that is used the next time you are caught in a squad.
		if GhostService.addReviveToken(player) then
			Net.Server.fire(player, "Notify", "Revive saved for next time!", "Good")
			return true
		end
		error("no save loaded to keep the Revive in") -- refuse: Roblox retries the receipt later
	end)
	PurchaseService.RegisterPrecheck("Revive", function(player: Player, _data: any, _def: any): string?
		if GhostService.canBuyRevive(player) then
			return nil
		end
		return if Workspace:GetAttribute("RunState") == "Running" and GhostService.isGhost(player)
			then "You'll be back on your paws in a few seconds!"
			else "Revive is only for a caught dog during a night."
	end)
	Net.Server.on("RequestBank", Remotes.RequestBank, onRequestBank)
	Workspace:SetAttribute("RunState", "Lobby")
	Workspace:SetAttribute("RunEndsAt", 0)
end

-- Start: the per-frame run loop.
function ExpeditionService:Start()
	RunService.Heartbeat:Connect(onFrame)
end

-- Returns the current state: Lobby | Countdown | Running | Results.
function ExpeditionService.state(): string
	return state
end

return ExpeditionService
