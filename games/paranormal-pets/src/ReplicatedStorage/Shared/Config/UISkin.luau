--!strict
-- Config/UISkin: the voxel UI kit (Blender renders, tools/blender/make_ui_*.py, packed by pack_ui.py).
-- Every screen in the game is drawn from these images: 9-slice panels, cards, buttons and bars, a tiled night texture,
-- an icon sheet and a portrait sheet (creatures, relics, the dog, the Lamplighter), the logo and the loading backdrop.
-- Ids: upload art/ui/pp_*.png (Studio Asset Manager > Bulk Import) and paste each image id below. While an id is 0 the
-- game keeps the old flat look for that piece, so nothing breaks before the upload.
-- Data only.

local Ids = {
	panel = 74216372628109,
	card = 80780670676484,
	chip = 83219216269366,
	title = 97041265212121,
	bar_track = 100504139056268,
	bar_fill = 110077173402712,
	tile_night = 105756061533492,
	btn_teal = 79055777096857,
	btn_gold = 96827513769344,
	btn_purple = 125735696353022,
	btn_red = 76740483053826,
	btn_green = 129295252977821,
	btn_orange = 81681584718056,
	btn_slate = 133951289014916,
	btn_white = 124144169039632,
	icons = 103312622262172,
	pets = 119826659556164,
	pets2 = 120823738832559, -- art/ui/pp_pets2.png (pets pass: the 48 new pet portraits); 0 = those pets show no picture yet
	pets3 = 113005823784791, -- art/ui/pp_pets3.png (the 24 greenhouse pet portraits, 128 px cells); 0 = those pets show no picture until it is uploaded
	logo = 90292558543757,
	loading_bg = 89734283054189,
	-- lobby app tiles (tools/blender/make_ui_tiles.py): one white-grey tile the game tints, its glow ring, the PLAY arrow
	tile = 125267548642664,
	tile_glow = 77784834548985,
	play_arrow = 117018445316066,
}

-- Pixel sizes of each image and its 9-slice centre (left, top, right, bottom), from slices.json.
local Slices: { [string]: { Size: Vector2, Center: Rect? } } = {
	bar_fill = { Size = Vector2.new(96, 32), Center = Rect.new(8, 8, 88, 24) },
	bar_track = { Size = Vector2.new(128, 48), Center = Rect.new(24, 16, 104, 32) },
	btn_gold = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_green = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_orange = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_purple = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_red = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_slate = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_teal = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	btn_white = { Size = Vector2.new(128, 96), Center = Rect.new(36, 36, 92, 68) },
	card = { Size = Vector2.new(96, 96), Center = Rect.new(24, 24, 72, 72) },
	chip = { Size = Vector2.new(96, 96), Center = Rect.new(24, 24, 72, 72) },
	panel = { Size = Vector2.new(192, 192), Center = Rect.new(40, 40, 152, 152) },
	tile_night = { Size = Vector2.new(64, 64) },
	title = { Size = Vector2.new(128, 64), Center = Rect.new(24, 24, 104, 40) },
	tile = { Size = Vector2.new(112, 112) },
	tile_glow = { Size = Vector2.new(128, 128) },
	play_arrow = { Size = Vector2.new(112, 128) },
}

-- On-screen scale of the slice borders (1 voxel = 8 px in the image, 4 px on screen at 0.5).
local SliceScale = {
	panel = 0.75,
	card = 0.5,
	chip = 0.5,
	title = 0.6,
	button = 0.5,
	bar = 0.5,
}

-- Top-left pixel of each 128 x 128 icon in the icon sheet.
local IconCell = 128
local Icons: { [string]: Vector2 } = {
	bark = Vector2.new(0, 0),
	bolt = Vector2.new(128, 0),
	bone = Vector2.new(256, 0),
	book = Vector2.new(384, 0),
	check = Vector2.new(512, 0),
	close = Vector2.new(640, 0),
	coin = Vector2.new(768, 0),
	eye = Vector2.new(896, 0),
	friends = Vector2.new(0, 128),
	gear = Vector2.new(128, 128),
	ghost = Vector2.new(256, 128),
	gift = Vector2.new(384, 128),
	hat = Vector2.new(512, 128),
	hourglass = Vector2.new(640, 128),
	house = Vector2.new(768, 128),
	lantern = Vector2.new(896, 128),
	lock = Vector2.new(0, 256),
	moon = Vector2.new(128, 256),
	paw = Vector2.new(256, 256),
	pumpkin = Vector2.new(384, 256),
	star = Vector2.new(512, 256),
	trophy = Vector2.new(640, 256),
}

-- Top-left pixel of each 256 x 256 portrait in the portrait sheet.
local PortraitCell = 256
local Portraits: { [string]: Vector2 } = {
	chew_toy = Vector2.new(0, 0),
	dog = Vector2.new(256, 0),
	dog_treat = Vector2.new(512, 0),
	glitch_kitten = Vector2.new(768, 0),
	golden_bone = Vector2.new(0, 256),
	lamplighter = Vector2.new(256, 256),
	moth_bunny = Vector2.new(512, 256),
	pumpkin_hound = Vector2.new(768, 256),
	sheet_pup = Vector2.new(0, 512),
	sneaker = Vector2.new(256, 512),
}

-- Pets pass (2026-12-11): the new pets and the Moonlit / Rainbow variants, 128 x 128 cells in pp_pets2 (render_pets.py makes it).
-- Keyed by game id.
local Portrait2Cell = 128
-- The greenhouse pets and their variants (2026-12-13), 128 x 128 cells in pp_pets3.
local Portraits3: { [string]: Vector2 } = {
	SproutPup = Vector2.new(0, 0),
	LadybugKitten = Vector2.new(128, 0),
	ToadstoolMouse = Vector2.new(256, 0),
	PetalPiglet = Vector2.new(384, 0),
	FireflyFawn = Vector2.new(512, 0),
	SnailPup = Vector2.new(640, 0),
	BrambleBear = Vector2.new(768, 0),
	DewdropDrake = Vector2.new(896, 0),
	MoonlitSproutPup = Vector2.new(0, 128),
	MoonlitLadybugKitten = Vector2.new(128, 128),
	MoonlitToadstoolMouse = Vector2.new(256, 128),
	MoonlitPetalPiglet = Vector2.new(384, 128),
	MoonlitFireflyFawn = Vector2.new(512, 128),
	MoonlitSnailPup = Vector2.new(640, 128),
	MoonlitBrambleBear = Vector2.new(768, 128),
	MoonlitDewdropDrake = Vector2.new(896, 128),
	RainbowSproutPup = Vector2.new(0, 256),
	RainbowLadybugKitten = Vector2.new(128, 256),
	RainbowToadstoolMouse = Vector2.new(256, 256),
	RainbowPetalPiglet = Vector2.new(384, 256),
	RainbowFireflyFawn = Vector2.new(512, 256),
	RainbowSnailPup = Vector2.new(640, 256),
	RainbowBrambleBear = Vector2.new(768, 256),
	RainbowDewdropDrake = Vector2.new(896, 256),
}
local Portraits2: { [string]: Vector2 } = {
	JellyKitty = Vector2.new(0, 0),
	LanternDuckling = Vector2.new(128, 0),
	HermitHamster = Vector2.new(256, 0),
	FogFox = Vector2.new(384, 0),
	MoonSeal = Vector2.new(512, 0),
	AnchorTurtle = Vector2.new(640, 0),
	KrakenKitten = Vector2.new(768, 0),
	BalloonPup = Vector2.new(896, 0),
	PopcornHamster = Vector2.new(0, 128),
	CottonCandyLamb = Vector2.new(128, 128),
	ClownPoodle = Vector2.new(256, 128),
	TicketBat = Vector2.new(384, 128),
	CarouselPony = Vector2.new(512, 128),
	StarmaneCub = Vector2.new(640, 128),
	MoonlitJellyKitty = Vector2.new(768, 128),
	RainbowJellyKitty = Vector2.new(896, 128),
	MoonlitLanternDuckling = Vector2.new(0, 256),
	RainbowLanternDuckling = Vector2.new(128, 256),
	MoonlitHermitHamster = Vector2.new(256, 256),
	RainbowHermitHamster = Vector2.new(384, 256),
	MoonlitFogFox = Vector2.new(512, 256),
	RainbowFogFox = Vector2.new(640, 256),
	MoonlitMoonSeal = Vector2.new(768, 256),
	RainbowMoonSeal = Vector2.new(896, 256),
	MoonlitAnchorTurtle = Vector2.new(0, 384),
	RainbowAnchorTurtle = Vector2.new(128, 384),
	MoonlitKrakenKitten = Vector2.new(256, 384),
	RainbowKrakenKitten = Vector2.new(384, 384),
	MoonlitBalloonPup = Vector2.new(512, 384),
	RainbowBalloonPup = Vector2.new(640, 384),
	MoonlitPopcornHamster = Vector2.new(768, 384),
	RainbowPopcornHamster = Vector2.new(896, 384),
	MoonlitCottonCandyLamb = Vector2.new(0, 512),
	RainbowCottonCandyLamb = Vector2.new(128, 512),
	MoonlitClownPoodle = Vector2.new(256, 512),
	RainbowClownPoodle = Vector2.new(384, 512),
	MoonlitTicketBat = Vector2.new(512, 512),
	RainbowTicketBat = Vector2.new(640, 512),
	MoonlitCarouselPony = Vector2.new(768, 512),
	RainbowCarouselPony = Vector2.new(896, 512),
	MoonlitStarmaneCub = Vector2.new(0, 640),
	RainbowStarmaneCub = Vector2.new(128, 640),
	MoonlitSheetPup = Vector2.new(256, 640),
	RainbowSheetPup = Vector2.new(384, 640),
	MoonlitMothBunny = Vector2.new(512, 640),
	RainbowMothBunny = Vector2.new(640, 640),
	MoonlitPumpkinHound = Vector2.new(768, 640),
	RainbowPumpkinHound = Vector2.new(896, 640),
}

-- Game ids (creatures, relics) -> portrait.
local PortraitOf: { [string]: string } = {
	SheetPup = "sheet_pup",
	MothBunny = "moth_bunny",
	PumpkinHound = "pumpkin_hound",
	GlitchKitten = "glitch_kitten",
	DogTreat = "dog_treat",
	ChewToy = "chew_toy",
	Sneaker = "sneaker",
	GoldenBone = "golden_bone",
}

-- Icons the skin puts on buttons found by name (builders and kit screens keep their names).
local ButtonIcons: { [string]: string } = {
	BookButton = "book",
	GiftsButton = "gift",
	FriendsButton = "friends",
	SettingsButton = "gear",
	OpenDoghouse = "house",
	Invite = "friends",
	InviteFriends = "friends",
	Sprint = "bolt",
	Bark = "bark",
	Grab = "bone",
	Toss = "paw",
	Close = "close",
	Revive = "ghost",
}

-- Perks, roles, shop rows and stats -> icon.
local PerkIcons: { [string]: string } = {
	StrongJaw = "bone",
	SneakyPaws = "paw",
	FastPaws = "bolt",
	QuickRevive = "ghost",
	GoldenCollar = "coin",
	Carrier = "bone",
	Scout = "eye",
	Decoy = "bark",
}

-- Button colours: a flat BackgroundColor3 from older code is matched to the nearest of these.
local ButtonColors: { [string]: Color3 } = {
	teal = Color3.fromRGB(46, 211, 176),
	gold = Color3.fromRGB(255, 201, 60),
	purple = Color3.fromRGB(138, 79, 214),
	red = Color3.fromRGB(232, 72, 79),
	green = Color3.fromRGB(91, 203, 91),
	orange = Color3.fromRGB(255, 138, 43),
	slate = Color3.fromRGB(74, 63, 107),
}

local UISkin = {
	Ids = Ids,
	Slices = Slices,
	SliceScale = SliceScale,
	IconCell = IconCell,
	Icons = Icons,
	PortraitCell = PortraitCell,
	Portraits = Portraits,
	Portrait2Cell = Portrait2Cell,
	Portraits2 = Portraits2,
	Portraits3 = Portraits3,
	PortraitOf = PortraitOf,
	ButtonIcons = ButtonIcons,
	PerkIcons = PerkIcons,
	ButtonColors = ButtonColors,
	-- One button language (overhaul batch 3). A colour means the same thing on every screen:
	--   purple = opens a menu (the lobby's side buttons)      gold = the main thing to do here, or spend coins
	--   green = yes / claim / equip                            red = close or leave
	--   teal = the dog's own actions (Grab, Toss, Sprint)      slate = cannot be pressed now
	-- Words on buttons are always the round body font (the pixel font is for titles only: it was on some buttons and not on
	-- others, by how wide the button happened to be).
	-- The lobby's side buttons are found by name and all get this size; true = also this colour, false = the code picks the
	-- colour (the on/off buttons).
	RailButton = {
		Size = Vector2.new(150, 48),
		TextSize = 22,
		Color = "purple",
		Names = { BookButton = true, OpenDoghouse = true, GiftsButton = true, FriendsButton = true, SettingsButton = true, Invite = true } :: { [string]: boolean },
		-- Lobby overhaul: the side buttons are square app tiles (big picture, short word under it), each its own colour so a
		-- kid finds "the orange house" without reading. Laid out two to a row by HudLayoutController. 0 id = old wide look.
		Tile = {
			Size = 84, -- px at 1280x720 (HudLayout scales it)
			TextSize = 17,
			IconShare = 0.56, -- the picture is this share of the tile
			Colors = {
				BookButton = Color3.fromRGB(138, 79, 214), -- purple
				OpenDoghouse = Color3.fromRGB(255, 138, 43), -- orange
				GiftsButton = Color3.fromRGB(232, 72, 79), -- red
				FriendsButton = Color3.fromRGB(46, 211, 176), -- teal
				Invite = Color3.fromRGB(91, 203, 91), -- green
				SettingsButton = Color3.fromRGB(110, 97, 148), -- slate
			} :: { [string]: Color3 },
		},
	},
	-- Lobby signs over the portals (LobbySignsController): PLAY! over the next one, a lock and "3 pets" over locked ones.
	-- Width/Height/Above/MaxDistance in studs; Bob is a share of the sign's height; Refresh in seconds.
	LobbySigns = {
		Width = 18,
		Height = 13,
		Above = 1, -- studs above the top of the portal's arch
		MaxDistance = 260,
		PlayText = "PLAY!",
		NeedText = "{n} more pet{s}",
		Bob = 0.06,
		BobSpeed = 4,
		Refresh = 1,
	},
	-- The Pet Book is a grid of picture tiles (it was one pet per row: three pets on a phone screen, now nine).
	BookGrid = { Columns = 3, Gap = 8, TileHeight = 164, Portrait = 84, NameSize = 18, ButtonHeight = 36 },
	LogoSize = Vector2.new(1024, 446),
	BackdropSize = Vector2.new(1024, 576),
	TileSize = 32, -- on-screen px of one night-texture tile (64 px image at half size)
	-- Fonts: titles use the built-in pixel font; buttons and all other words are Fredoka (easy to read at 7).
	PixelFont = "rbxasset://fonts/families/PressStart2P.json",
	BodyFont = "rbxasset://fonts/families/FredokaOne.json",
	Ink = Color3.fromRGB(13, 8, 24),
	TitleText = Color3.fromRGB(255, 232, 154),
	Gold = Color3.fromRGB(255, 216, 74),
	Muted = Color3.fromRGB(217, 204, 245),
	Panel = Color3.fromRGB(34, 22, 57),
	-- Frames at least this big (offset px at 1280x720) that sit directly in a ScreenGui count as windows (panel look).
	WindowMinSize = Vector2.new(300, 180),
}

return UISkin
