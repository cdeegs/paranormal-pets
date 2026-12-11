--!strict
-- Config/HudLayout: how HudLayoutController packs the HUD on phones and small screens (v135 review F2/F3).
-- Each item is { ScreenGui name, object name } in PlayerGui. Change numbers here only.
export type Item = { string }

local HudLayout = {
	CompactHeight = 520, -- a screen shorter than this (HUD pixels) is packed even without touch
	RowShare = 0.13, -- each rail button is this share of the screen height...
	MinRow = 34, -- ...but never shorter than this
	MaxRow = 56, -- ...or taller than this
	Gap = 6, -- pixels between stacked things
	Edge = 10, -- pixels from the screen edge
	ThumbstickTop = 0.62, -- on touch, the left rail wraps to a new column before this share of the height
	Interval = 0.1, -- seconds between layout passes
	-- top-left, in order; hidden ones take no room
	LeftRail = {
		{ "MoonWeek", "WeekChip" },
		{ "FormsGui", "BookButton" },
		{ "Doghouse", "OpenDoghouse" },
		{ "Comeback", "GiftsButton" },
		{ "Pack", "FriendsButton" },
		{ "Doghouse", "PushLuck" },
		{ "Doghouse", "Role" },
		{ "Doghouse", "Invite" },
		{ "SettingsGui", "SettingsButton" },
	} :: { Item },
	-- top-right, under the coin chip
	RightRail = {
		{ "CarryChip", "Chip" },
		{ "Guide", "Combo" },
	} :: { Item },
	-- one slot under the top bar, shared (the guide line hides while a tip shows)
	CentreLine = {
		{ "Onboarding", "Tip" },
		{ "Guide", "Line" },
	} :: { Item },
}

return HudLayout
