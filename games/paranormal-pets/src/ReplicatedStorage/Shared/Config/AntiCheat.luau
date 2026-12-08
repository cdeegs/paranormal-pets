--!strict
-- Config/AntiCheat: movement checks that catch speed hacks and teleports (Batch 10). Units: studs and seconds.
-- The server samples each dog's flat (ground) position. Anything faster than the fastest legal speed, plus slack, is
-- snapped back to the last good spot. Falling and being thrown are not flat movement, so only X/Z are checked.

export type AntiCheatConfig = {
	CheckEvery: number, -- seconds between position samples
	SpeedSlack: number, -- multiplier on the fastest legal speed (lag spikes, slopes, physics bumps)
	MinAllowedStuds: number, -- never flag a hop shorter than this per sample
	StrikesToAct: number, -- bad samples in a row before the dog is snapped back
	StrikesToKick: number, -- total snaps in one run before the player is removed (0 = never kick)
	StrikeDecaySeconds: number, -- one strike is forgiven this often while the dog behaves
	ResetJumpPower: boolean, -- put JumpPower/WalkSpeed back every sample if a client changed them
	MaxCarryReach: number, -- a grabbed item further than this from the mouth is dropped (teleported item)
}

local AntiCheat: AntiCheatConfig = {
	CheckEvery = 0.25,
	SpeedSlack = 1.6,
	MinAllowedStuds = 3,
	StrikesToAct = 2,
	StrikesToKick = 8,
	StrikeDecaySeconds = 10,
	ResetJumpPower = true,
	MaxCarryReach = 14,
}

return AntiCheat
