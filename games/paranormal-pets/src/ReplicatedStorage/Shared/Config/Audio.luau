--!strict
-- Config/Audio: every sound id in the game (Batch 9). Paste an asset id ("rbxassetid://123") into a slot to turn that sound on;
-- an empty string means silent, so nothing breaks while sounds are missing. AudioController plays them (one Sound per
-- 2D slot, made once; 3D sounds are short-lived copies at the source). All sounds must be original
-- or licensed (no copyrighted music). The bark's id stays in Config/Dog.Bark.SoundId (DogController plays it).

export type Tune = { Volume: number?, Pitch: number?, Jitter: number?, Start: number?, Length: number? } -- Start/Length: play just that part (seconds)

export type AudioConfig = {
	Volume: { Music: number, Sfx: number, ScareCap: number },
	Music: { Run: string, Yard: string, Chase: string, Glitch: string, Carnival: string }, -- loops: in the house, in the yard, while chased, during the GL1TCH event, the carnival's night
	Sfx: { Footstep: string, Grab: string, Drop: string, Toss: string, Catch: string, Bank: string, Poof: string, Ping: string, Portal: string, NewForm: string, LamplighterStep: string, Spotted: string, Huh: string, Jackpot: string, Squeak: string, CageClick: string, CageClunk: string, CageOpen: string, DawnBell: string, Alarm: string, Horn: string },
	Tune: { [string]: Tune }, -- per slot: volume (0..1 of the Sfx level), pitch, random pitch jitter, and a part of the file
	LanternHum: string, -- a quiet 3D loop on the Lamplighter's lantern: you hear him before you see him
	StepEvery: { Walk: number, Chase: number }, -- seconds between his footsteps
	FootstepEvery: number,
	DawnBellSeconds: number, -- the bell rings once when this many seconds of night are left
	Ui: { [string]: string }, -- kit UI sounds (Config/Sounds names -> id), set on ReplicatedStorage.Assets.Sounds at start
}

-- Sources (all free on the Creator Store, licensed for experiences): ProSoundEffects (PSE) and APM Music / DistroKid (licensed partners),
-- plus a few free community uploads (bark, steps, coins, clicks, whooshes). Swap any id here; "" turns a sound off.
local Audio: AudioConfig = {
	Volume = { Music = 0.3, Sfx = 0.7, ScareCap = 0.5 }, -- ScareCap: the Spotted sting is never louder than this (all-ages rule)
	Music = {
		Run = "rbxassetid://1843867314", -- APM "Tension Repeat Drones 29": a quiet spooky drone in the lighthouse
		Yard = "rbxassetid://111631783838916", -- "Spooky cartoon music": cozy-spooky lobby
		Chase = "rbxassetid://1839622618", -- APM "Fighting Fear": faster while he chases you
		Glitch = "rbxassetid://9125636146", -- PSE magic force field hum during the GL1TCH event
		Carnival = "rbxassetid://129369550234275", -- "Haunting Lullaby" (free, Creator Store): the carnival's night. Playtest 2026-12-12: "scary, not exciting" (was "Moonlit Masquerade" 113866405561573)
	},
	Sfx = {
		Footstep = "", -- your dog's own paws: left off (Roblox's character sounds already play, and quiet paws keep the Lamplighter's steps readable)
		Grab = "rbxassetid://9120880067", -- PSE soft wood grab thud: a mouth closes on something
		Drop = "rbxassetid://9120935651", -- PSE light wood tap
		Toss = "rbxassetid://127183292018512", -- whoosh, louder with more charge
		Catch = "rbxassetid://135385970610304", -- twinkle on a mid-air catch
		Bank = "rbxassetid://107443561096401", -- coins into the boat
		Poof = "rbxassetid://138890894929151", -- a soft whoosh when a dog becomes a ghost (never loud)
		Ping = "rbxassetid://8755785692", -- a ghost's ping
		Portal = "rbxassetid://9125636146", -- the GL1TCH portal hum
		NewForm = "rbxassetid://90618709727045", -- a small reveal for a new Form
		LamplighterStep = "rbxassetid://137111704760724", -- his heavy wooden steps, pitched down, louder as he gets close
		Spotted = "rbxassetid://1846885889", -- APM orchestral sting when he spots someone (capped by ScareCap)
		Huh = "rbxassetid://9114135682", -- PSE door creak, low: he heard something and turns to check
		Jackpot = "rbxassetid://111974671007131", -- jackpot creature banked
		Squeak = "rbxassetid://9125994773", -- PSE squeaky toy: a spook squeaks when grabbed (cute, not scary)
		CageClick = "rbxassetid://134410911353980", -- the dial ticking while a dog unlocks a cage (rises in pitch with progress)
		CageClunk = "rbxassetid://71972501479612", -- an old lock clicking: a tumbler drops
		CageOpen = "rbxassetid://9114135682", -- PSE door creak: the cage door swings open
		DawnBell = "rbxassetid://120413506077245", -- an old bell: 30 seconds to dawn
		Alarm = "rbxassetid://9113421645", -- PSE "Bell Rings 2": a quick ringing bell when a rare spook is grabbed (not a siren: kid-friendly)
		Horn = "rbxassetid://9119077419", -- PSE ship horn: the boat leaves at dawn (60 s left)
	},
	Tune = {
		Grab = { Volume = 0.7, Pitch = 1.2, Length = 0.5 },
		Drop = { Volume = 0.5, Pitch = 1.1 },
		Toss = { Volume = 0.6, Jitter = 0.05 },
		Catch = { Volume = 0.8 },
		Bank = { Volume = 0.8, Jitter = 0.05 },
		Poof = { Volume = 0.4, Pitch = 0.8 },
		Ping = { Volume = 0.5, Pitch = 1.3 },
		Portal = { Volume = 0.5, Length = 3 },
		LamplighterStep = { Volume = 1, Pitch = 0.75, Jitter = 0.06, Length = 0.6 },
		Spotted = { Volume = 0.5 },
		Huh = { Volume = 0.6, Pitch = 0.7, Length = 1.2 },
		Squeak = { Volume = 0.6, Jitter = 0.1 },
		CageClick = { Volume = 0.5 },
		CageClunk = { Volume = 0.8, Length = 0.5 },
		CageOpen = { Volume = 0.8, Length = 1.4 },
		DawnBell = { Volume = 0.7, Length = 4 },
		Alarm = { Volume = 0.55, Length = 2 },
		Horn = { Volume = 0.5, Length = 3.5 },
	},
	LanternHum = "rbxassetid://9112823813", -- PSE light bulb buzz loop on his lantern
	StepEvery = { Walk = 0.55, Chase = 0.36 },
	FootstepEvery = 0.32, -- seconds between paw steps while moving
	DawnBellSeconds = 30,
	Ui = {
		Click = "rbxassetid://8755785692",
		Open = "rbxassetid://9120935651",
		Close = "rbxassetid://9120935651",
		Toast = "rbxassetid://135385970610304",
		Coin = "rbxassetid://136801468492726",
		Purchase = "rbxassetid://111974671007131",
	},
}

return Audio
