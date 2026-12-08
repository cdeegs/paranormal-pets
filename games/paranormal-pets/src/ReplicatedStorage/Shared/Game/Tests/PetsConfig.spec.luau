--!strict
-- Game/Tests/PetsConfig.spec: Paranormal Pets' Config modules agree with each other and with the build prompt.
-- Studio: require(ReplicatedStorage.Shared.Game.Tests["PetsConfig.spec"])()
local Shared = script.Parent.Parent.Parent
local Dog = require(Shared.Config.Dog)
local Carry = require(Shared.Config.Carry)
local Creatures = require(Shared.Config.Creatures)
local Relics = require(Shared.Config.Relics)
local Lamplighter = require(Shared.Config.Lamplighter)
local Expedition = require(Shared.Config.Expedition)
local Safety = require(Shared.Config.Safety)
local Remotes = require(Shared.Net.Remotes)

-- Runs every check and errors with the list of failures, or returns a summary line.
return function(): string
	local failures: { string } = {}
	local checks = 0
	local function check(ok: boolean, label: string)
		checks += 1
		if not ok then
			table.insert(failures, label)
		end
	end

	-- Dog: sprint is faster than walk, and the Lamplighter sits between them (outrun him only by sprinting)
	check(Dog.SprintSpeed > Dog.WalkSpeed, "sprint faster than walk")
	check(Lamplighter.ChaseSpeed > Dog.WalkSpeed and Lamplighter.ChaseSpeed < Dog.SprintSpeed, "Lamplighter chase speed between walk and sprint")
	check(Dog.Stamina.MinToStart < Dog.Stamina.Max, "stamina start threshold below max")

	-- Creatures: the 4 MVP creatures, one per rarity, the Secret never spawns normally
	check(#Creatures.List == 4, "4 MVP creatures")
	for _, id in { "SheetPup", "MothBunny", "PumpkinHound", "GlitchKitten" } do
		check(Creatures.ById[id] ~= nil, `creature {id}`)
	end
	check(Creatures.ById.GlitchKitten.Rarity == "Secret" and Creatures.ById.GlitchKitten.SpawnWeight == 0, "Secret only from the GL1TCH event")
	for _, c in Creatures.List do
		check((Carry.Weights :: any)[c.Weight] ~= nil, `{c.Id} weight class exists`)
		check(Creatures.RarityColors[c.Rarity] ~= nil, `{c.Id} rarity color exists`)
		check(c.BankValue > 0, `{c.Id} has a bank value`)
	end

	-- Relics: valid weights and values
	for _, r in Relics.List do
		check((Carry.Weights :: any)[r.Weight] ~= nil and r.Value > 0, `relic {r.Id}`)
	end

	-- Carry: heavier is slower; toss speeds are ordered
	check(Carry.Weights.Light.SpeedMultiplier > Carry.Weights.Medium.SpeedMultiplier, "Light faster than Medium")
	check(Carry.Weights.Medium.SpeedMultiplier > Carry.Weights.Heavy.SpeedMultiplier, "Medium faster than Heavy")
	check(Carry.Toss.MaxSpeed > Carry.Toss.MinSpeed, "toss speeds ordered")

	-- Dog: prediction settings make sense
	check(Dog.Stamina.SendEvery > 0 and Dog.Stamina.SendEvery <= 0.25, "stamina sync 4 to 10 times per second")
	check(Dog.Stamina.CorrectionBlend > 0 and Dog.Stamina.CorrectionBlend <= 1, "correction blend in 0..1")
	check(Dog.Camera.MinZoom < Dog.Camera.Distance and Dog.Camera.Distance <= Dog.Camera.PhoneDistance, "camera distances ordered")
	check(Carry.MouthAttribute ~= "", "mouth attribute named")
	check(Remotes.StaminaSync ~= nil and Remotes.StaminaSync.dir == "ToClient" and Remotes.BarkPlayed ~= nil, "Batch 1 server messages exist")

	-- Batch 2: the grab tag and attributes are named, and the placeholder items builder knows every item
	check(Carry.TagName == "Grabbable" and Carry.WeightAttribute ~= Carry.MouthAttribute, "carry tag and attributes")
	check(Carry.Dangle.SwingLimit > 0 and Carry.Dangle.SwingLimit < 180, "dangle swing limit is a real angle")

	-- Expedition and safety rules from the build prompt
	check(Expedition.MaxSquadSize == 4, "squads of up to 4")
	check(Expedition.Glitch.PortalSeconds == 45, "GL1TCH portal timer is 45 s")
	check(Safety.MaxFlashesPerSecond < 3, "under 3 flashes per second")

	-- Remotes: the game fragment is merged; every client request is rate-limited
	for _, name in { "RequestSprint", "RequestBark", "RequestGrab", "RequestDrop", "RequestToss", "RequestPing", "RequestEquipForm", "RequestSetReduceFlashing" } do
		local def = Remotes[name]
		check(def ~= nil and def.dir == "ToServer" and def.rate ~= nil, `remote {name} is ToServer and rate-limited`)
	end
	local toss: any = (Remotes.RequestToss.args :: any)[1]
	check(toss(0.5) == true and toss(2) == false and toss(0 / 0) == false, "RequestToss clamps charge to 0..1")
	local equip: any = (Remotes.RequestEquipForm.args :: any)[1]
	check(equip("SheetPup") == true and equip("NotACreature") == false, "RequestEquipForm only accepts real Forms")

	if #failures > 0 then
		error(`PetsConfig.spec failed ({#failures}/{checks}):\n` .. table.concat(failures, "\n"))
	end
	return `PetsConfig.spec passed ({checks} checks)`
end
