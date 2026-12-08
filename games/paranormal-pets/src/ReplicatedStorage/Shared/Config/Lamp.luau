--!strict
-- Config/Lamp: the Lighthouse lamp that spins on top (LampController turns Map.House.Lighthouse.LampRotor around the up axis). Units: seconds.

export type LampConfig = {
	SecondsPerTurn: number, -- one full turn of the lamp and its two light beams
}

local Lamp: LampConfig = {
	SecondsPerTurn = 8,
}

return Lamp
