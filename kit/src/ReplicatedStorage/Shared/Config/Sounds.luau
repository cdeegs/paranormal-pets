--!strict
-- Shared/Config/Sounds: named UI/game sounds. Data only. Each name points at an AUTHORED Sound instance under
-- ReplicatedStorage/Assets/Sounds (put the SoundId on that instance in Studio); SoundController plays it locally
-- with SoundService:PlayLocalSound. Volume/pitch here are mix decisions (kit defaults from race-ducks Config/Audio:
-- clicks quiet and varied so 50 taps don't grate).
export type SoundDef = {
	Path: string, -- under ReplicatedStorage/Assets/Sounds, "/" separated
	Volume: number,
	PitchJitter: number?, -- +/- fraction applied to PlaybackSpeed per play
	MinGap: number?, -- seconds; a repeat inside this is skipped (hover spam)
}

local Sounds = {
	Folder = "Assets/Sounds", -- under ReplicatedStorage
	Defs = {
		Click = { Path = "UI/Click", Volume = 0.5, PitchJitter = 0.06 },
		Hover = { Path = "UI/Hover", Volume = 0.25, PitchJitter = 0.04, MinGap = 0.05 },
		Open = { Path = "UI/Open", Volume = 0.45 },
		Close = { Path = "UI/Close", Volume = 0.4 },
		Toast = { Path = "UI/Toast", Volume = 0.4 },
		Coin = { Path = "Game/Coin", Volume = 0.35, PitchJitter = 0.1, MinGap = 0.03 },
		Purchase = { Path = "Game/Purchase", Volume = 0.6 },
		Error = { Path = "UI/Error", Volume = 0.45 },
	} :: { [string]: SoundDef },
}

return Sounds
