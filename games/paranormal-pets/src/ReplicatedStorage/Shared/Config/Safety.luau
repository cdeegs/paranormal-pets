--!strict
-- Config/Safety: the all-ages rules as numbers, so every effect can check them (build prompt section 3.4).

export type SafetyConfig = {
	MaxFlashesPerSecond: number,
	ReduceFlashingDefault: boolean,
	CaughtEffect: "Poof",
}

local Safety: SafetyConfig = {
	MaxFlashesPerSecond = 2.5, -- rule: under 3 per second; leave headroom
	ReduceFlashingDefault = false, -- players can turn it on in Settings (Batch 8)
	CaughtEffect = "Poof", -- getting caught is a poof into a ghost: no blood, gore or death animations
}

return Safety
