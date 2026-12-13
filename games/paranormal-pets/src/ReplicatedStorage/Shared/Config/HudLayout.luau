--!strict
-- Config/HudLayout: how HudLayoutController packs the HUD on phones and small screens (v135 review F2/F3).
-- Each item is { ScreenGui name, object name } in PlayerGui. Change numbers here only.
export type Item = { string }
-- One channel of the message line (Shared/UI/HudLine): the highest Priority with words is the one on screen.
export type Line = { Priority: number, Color: Color3, Big: boolean? }

local HudLayout = {
	CompactHeight = 520, -- a screen shorter than this (HUD pixels) is packed even without touch
	RowShare = 0.13, -- each rail button is this share of the screen height...
	MinRow = 44, -- ...but never shorter than this (44 px is the smallest thing a thumb hits; it was 34)
	MaxRow = 56, -- ...or taller than this
	Gap = 6, -- pixels between stacked things
	Edge = 10, -- pixels from the screen edge
	ThumbstickTop = 0.62, -- on touch, the left rail wraps to a new column before this share of the height
	-- The lobby's app tiles (Config/UISkin.RailButton.Tile): this many to a row, each this share of the screen height,
	-- clamped to MinTile..MaxTile px.
	TileColumns = 2,
	TileShare = 0.12,
	MinTile = 56,
	MaxTile = 84,
	Interval = 0.1, -- seconds between layout passes
	-- top-left, in order; hidden ones take no room
	LeftRail = {
		{ "MoonWeek", "WeekChip" },
		{ "FormsGui", "BookButton" },
		{ "Doghouse", "OpenDoghouse" },
		{ "Comeback", "GiftsButton" },
		{ "Pack", "FriendsButton" },
		{ "Doghouse", "Invite" },
		{ "SettingsGui", "SettingsButton" },
	} :: { Item },
	-- top-right, under the coin chip
	RightRail = {
		{ "CarryChip", "Chip" },
		{ "Guide", "Combo" },
	} :: { Item },
	-- The windows (ScreenGui name, window name). Each one is fitted to the screen: shrunk until it fits with WindowMargin px
	-- to spare (the Doghouse was 560 px tall on a 388 px phone), and grown on small screens up to its made size. While one is
	-- open on a phone the side buttons step off screen, and its screen draws above the top bar (WindowOrder).
	Windows = { { "FormsGui", "Book" }, { "Doghouse", "Panel" }, { "Comeback", "Panel" }, { "Pack", "Panel" }, { "SettingsGui", "Panel" } },
	WindowMargin = 6,
	WindowOrder = 20,
	-- Phones: the top bar is this much bigger than the kit's automatic scale makes it (its words were 13 px tall on an iPhone).
	TouchBarMult = 1.3,
	-- The message line under the top bar (Shared/UI/HudLine). Sizes are for a screen DesignHeight pixels tall and follow the
	-- screen height between MinScale and MaxScale. Big is the look of the loud channels.
	Line = { Height = 38, TextSize = 22, BigHeight = 50, BigTextSize = 32, PadX = 16, DesignHeight = 540, MinScale = 0.9, MaxScale = 1.2 },
	-- The channels of that line. Only the highest Priority with words shows: one message at a time.
	Lines = {
		Alert = { Priority = 100, Color = Color3.fromRGB(255, 96, 86), Big = true }, -- "RUN!", "He heard something...", "He's searching..."
		Freeze = { Priority = 95, Color = Color3.fromRGB(255, 214, 90), Big = true }, -- the carnival's "Music stopping... 3", "FREEZE!"
		Rush = { Priority = 90, Color = Color3.fromRGB(255, 96, 86), Big = true }, -- the last minute: "Get back to the boat!"
		Glitch = { Priority = 85, Color = Color3.fromRGB(190, 120, 255) },
		Pet = { Priority = 80, Color = Color3.fromRGB(255, 170, 120) }, -- the map's pet trait: "Your pet is scared of the water!" (PetTraitService)
		Lock = { Priority = 75, Color = Color3.fromRGB(255, 214, 90) }, -- "Missed!", "Under water!", "The lamp sees you!" (CageController)
		Map = { Priority = 45, Color = Color3.fromRGB(150, 230, 255) }, -- the map's big moments: tide, storm, parade
		Tip = { Priority = 70, Color = Color3.fromRGB(255, 214, 90) }, -- first-nights tips ("Hold Open at the lock")
		Rescue = { Priority = 60, Color = Color3.fromRGB(255, 220, 90) }, -- "Moth Bunny is safe!"
		Week = { Priority = 50, Color = Color3.fromRGB(255, 246, 210) }, -- "Night 3 of 5"
		Event = { Priority = 40, Color = Color3.fromRGB(255, 190, 120) }, -- rare nights
		Guide = { Priority = 20, Color = Color3.fromRGB(255, 240, 150) }, -- first-nights "what next" line
		Hint = { Priority = 10, Color = Color3.fromRGB(255, 240, 200) },
	} :: { [string]: Line },
}

return HudLayout
