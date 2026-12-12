--!strict
-- Config/Dog: every tunable number for the Dog (Batch 1: walk, sprint, jump, stamina, bark, camera).
-- Change numbers here, never in the code that reads them. Units: studs and seconds.

export type DogConfig = {
	WalkSpeed: number,
	SprintSpeed: number,
	JumpPower: number,
	HipHeight: number,
	TouchSprintToggle: boolean,
	Stamina: {
		Max: number,
		DrainPerSecond: number,
		RegenPerSecond: number,
		RegenDelay: number,
		MinToStart: number,
		CorrectionThreshold: number,
		CorrectionBlend: number,
		SendEvery: number,
	},
	Bark: { Cooldown: number, Loudness: number, SoundId: string },
	Camera: {
		MouseTurn: { FreeKey: Enum.KeyCode, Hint: string, OffText: string, OnText: string },
		Distance: number,
		PhoneDistance: number,
		MinZoom: number,
		MaxZoomExtra: number,
		OffsetY: number,
		IndoorDistance: number,
		CeilingCheck: number,
		FadeDistance: number,
		FadeMost: number,
	},
}

local Dog: DogConfig = {
	WalkSpeed = 16, -- Roblox default, so the dog feels normal before tuning
	SprintSpeed = 24, -- 1.5x walk
	JumpPower = 40, -- a little lower than default: dogs hop, they don't fly
	HipHeight = 1.2, -- legs are 1.2 studs tall on the placeholder dog (builders/20_placeholder_dog)
	TouchSprintToggle = true, -- phones: tap Sprint to turn it on and off (PC: hold Shift)

	Stamina = {
		Max = 100,
		DrainPerSecond = 20, -- 5 s of sprint from full
		RegenPerSecond = 25, -- 4 s back to full
		RegenDelay = 0.75, -- wait this long after sprinting before stamina comes back
		MinToStart = 15, -- can't start a sprint below this, so the bar can't flicker on and off
		-- Prediction: your own screen runs the same stamina math at once; the server's number wins when they differ.
		CorrectionThreshold = 15, -- if your screen is off by more than this, snap to the server's number
		CorrectionBlend = 0.3, -- otherwise move this share of the way toward it (hides small lag differences)
		SendEvery = 0.1, -- seconds between the server's stamina updates (10 per second)
	},

	Bark = {
		Cooldown = 1.5, -- seconds between barks (the server enforces it)
		Loudness = 0, -- noise radius in studs the Lamplighter can hear. 0 (v135 review cut 3): a bark is just for fun, it never wakes
		-- him (phones have no Bark button, so it must not matter). The Decoy role's double bark is 0 too.
		SoundId = "rbxassetid://124543554805520", -- a friendly bark (free Creator Store sound); "" = silent bark
	},

	Camera = {
		-- PC only (playtest 2026-12-12: "an option to get off right-click mode... make it clear so people don't get stuck"). Settings has
		-- "Camera: Hold right-click" (Roblox's way) and "Camera: Mouse turns". In Mouse turns, during a night the mouse turns the camera
		-- and the cursor is hidden; holding FreeKey (or any window or the results being up, or the lobby) gives the cursor back.
		MouseTurn = { FreeKey = Enum.KeyCode.LeftControl, Hint = "Hold Ctrl for your cursor", OffText = "Camera: Hold right-click to turn", OnText = "Camera: Mouse turns (Ctrl = cursor)" },
		Distance = 12, -- starting third-person distance behind the dog on PC
		PhoneDistance = 14, -- a bit further on phones so you can see around you
		MinZoom = 6, -- closest zoom: never first person
		MaxZoomExtra = 10, -- how much further than the starting distance you can zoom out
		OffsetY = 1.5, -- raise the camera's aim point a little above the dog's body
		-- Indoors (a solid ceiling within CeilingCheck studs above the dog's head) the camera comes in to IndoorDistance, so it stays in
		-- the room instead of sitting inside the walls, the stairs or a cage (v135 review F7). Outside it goes back to the normal distance.
		IndoorDistance = 9,
		CeilingCheck = 16,
		-- When a wall pushes the camera closer than FadeDistance studs to the dog's head, the dog turns see-through (up to FadeMost),
		-- so you look past your dog instead of into it (v163 review).
		FadeDistance = 6,
		FadeMost = 0.8,
	},
}

return Dog
