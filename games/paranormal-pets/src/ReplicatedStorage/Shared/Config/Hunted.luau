--!strict
-- Config/Hunted: what your screen does while a monster is after you, and the card that explains each monster when a night starts
-- (playtest 2026-12-12: "an effect on your screen when you're being hunted... like a heartbeat, red, not a hard flash" and "make it
-- clear what each boss does"). Pets/HuntedController and Pets/MonsterCardController. Data only.
export type Card = { Name: string, Rule: string, Tip: string }

export type HuntedConfig = {
	Range: number, -- studs: a chasing monster this close counts as hunting you
	Tint: Color3, -- the screen tint at the top of a beat
	Strength: number, -- 0..1: how far toward Tint a beat goes
	ReducedStrength: number, -- with Reduce Flashing on: a still, faint tint instead of a beat
	BeatsPerMinute: number,
	FadeIn: number, -- seconds to fade the effect in / out
	Card: { Seconds: number, Maps: { [string]: Card } },
}

local Hunted: HuntedConfig = {
	Range = 60,
	Tint = Color3.fromRGB(255, 150, 150),
	Strength = 0.55,
	ReducedStrength = 0.25,
	BeatsPerMinute = 80,
	FadeIn = 0.5,
	Card = {
		Seconds = 9,
		Maps = {
			Lighthouse = {
				Name = "The Lamplighter",
				Rule = "Stay out of his lantern light. If he sees you, SPRINT away!",
				Tip = "Down by the water, the sea monster splashes inside glowing rings. Step out of them!",
			},
			Carnival = {
				Name = "The Ringmaster",
				Rule = "Stay out of his SPOTLIGHT! It glides after you. Stand in it and he comes running.",
				Tip = "The glowing ring around the train is safe.",
			},
			Greenhouse = {
				Name = "The Gardener",
				Rule = "Stay out of her glowing watering circle! Stand by a lantern post to open the vines.",
				Tip = "She stops to water at every stop. Slip past while she is busy.",
			},
		},
	},
}

return Hunted
