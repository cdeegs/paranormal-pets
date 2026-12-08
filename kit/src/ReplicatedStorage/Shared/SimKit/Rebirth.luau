--!strict
-- Shared/SimKit/Rebirth: prestige. cost(r) = Base * Growth^r (r = rebirths so far); each rebirth adds BonusPerRebirth to
-- the income multiplier, one more slot (Slots.PerRebirth) and more lock time (Steal.LockPerRebirth). The preview lists
-- exactly what is KEPT and what is LOST before the player confirms (Progression Screens: never surprise a reset).
-- Pure; the shell spends the money through EconomyService and calls apply. Spec: SimEconomy.
local Types = require(script.Parent.Types)

type SimData = Types.SimData
type Config = Types.Config

export type Preview = {
	Next: number, -- the rebirth number this would be
	Cost: number,
	CanAfford: boolean,
	Ready: boolean, -- affordable AND requirements met AND under Max
	Missing: { string }, -- required unit ids not owned
	MultNow: number,
	MultAfter: number,
	SlotsNow: number,
	SlotsAfter: number,
	LockAfter: number, -- seconds (0 when stealing is off)
	Keep: { string }, -- player-facing lines
	Lose: { string },
}

local Rebirth = {}

function Rebirth.cost(rebirths: number, cfg: Config): number
	return math.floor(cfg.Rebirth.Base * cfg.Rebirth.Growth ^ rebirths + 0.5)
end

function Rebirth.bonus(rebirths: number, cfg: Config): number
	return rebirths * cfg.Rebirth.BonusPerRebirth
end

function Rebirth.slots(rebirths: number, cfg: Config): number
	return math.min(cfg.Slots.Max, cfg.Slots.Start + cfg.Slots.PerRebirth * rebirths)
end

local function owns(sim: SimData, unitId: string): boolean
	for _, u in sim.Units do
		if u.Id == unitId then
			return true
		end
	end
	return false
end

-- multNow/multAfter need the parts that rebirth does not change: the index bonus and the pass multiplier.
function Rebirth.preview(sim: SimData, money: number, cfg: Config, indexBonus: number, passMult: number): Preview
	local r = sim.Rebirths
	local cost = Rebirth.cost(r, cfg)
	local missing: { string } = {}
	for _, id in cfg.Rebirth.Requires do
		if not owns(sim, id) then
			table.insert(missing, id)
		end
	end
	local names = cfg.Names
	local keep = { `Your {names.Index}`, "Passes and cosmetics", `Rebirth bonus x{1 + Rebirth.bonus(r + 1, cfg)}` }
	local lose = { `All {names.Currency}` }
	if cfg.Rebirth.KeepUnits then
		table.insert(keep, `Your {names.Units}`)
	else
		table.insert(lose, `Every {names.Unit} on your {names.Base}`)
	end
	if not cfg.Rebirth.KeepItems then
		table.insert(lose, "Your backpack items")
	end
	local canAfford = money >= cost
	return {
		Next = r + 1,
		Cost = cost,
		CanAfford = canAfford,
		Ready = canAfford and #missing == 0 and r < cfg.Rebirth.Max and cfg.Rebirth.Enabled,
		Missing = missing,
		MultNow = (1 + Rebirth.bonus(r, cfg) + indexBonus) * passMult,
		MultAfter = (1 + Rebirth.bonus(r + 1, cfg) + indexBonus) * passMult,
		SlotsNow = Rebirth.slots(r, cfg),
		SlotsAfter = Rebirth.slots(r + 1, cfg),
		LockAfter = if cfg.Steal.Enabled then cfg.Steal.LockSeconds + cfg.Steal.LockPerRebirth * (r + 1) else 0,
		Keep = keep,
		Lose = lose,
	}
end

-- Resets what rebirth loses (money is the shell's job) and counts the rebirth. Index, milestones, stats stay.
function Rebirth.apply(sim: SimData, cfg: Config)
	sim.Rebirths += 1
	sim.Bank = 0
	if not cfg.Rebirth.KeepUnits then
		table.clear(sim.Units)
	end
	if not cfg.Rebirth.KeepItems then
		table.clear(sim.Items)
	end
end

return Rebirth
