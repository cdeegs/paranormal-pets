--!strict
-- Config/Mix: the player's Music and Sounds sliders (Settings panel, playtest 2026-12-12). Every Sound in the game sits in one of two
-- SoundGroups (SoundMixController): music loops in Music, everything else (barks, steps, the Lamplighter, cage clicks, UI clicks)
-- in Sfx. A slider saves a level from 0 to 1 in PlayerData.Settings (Music / Sfx); the group's volume is that level divided by its
-- Default, so the default level plays the mix exactly as made and the top of the slider is a bit louder.
-- Data only.
export type MixConfig = {
	Default: { Music: number, Sfx: number }, -- the kit's saved defaults (Config/Data Settings): this level = the mix as made
	Step: number, -- the slider snaps to this
	SliderColor: Color3,
	MusicPrefix: string, -- a Sound whose name starts with this goes in the Music group (AudioController names its loops Music_<slot>)
}

local Mix: MixConfig = {
	Default = { Music = 0.5, Sfx = 0.8 },
	Step = 0.05,
	SliderColor = Color3.fromRGB(60, 255, 208),
	MusicPrefix = "Music_",
}

return Mix
