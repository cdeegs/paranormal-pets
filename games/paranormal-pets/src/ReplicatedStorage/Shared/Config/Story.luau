--!strict
-- Config/Story: every word of the story, in one place (overhaul batch 8). The story itself is in STORY.md next to STATUS.md.
--
-- The short version: Pawprint Hollow is where pets who were loved very much come to rest, each under its own candle. The
-- Lamplighter was the Hollow's keeper and Old Wick was his dog. When Wick became a ghost the keeper could not see him any
-- more (dogs can see ghosts, grown-ups can't). He was so sad that he locked the other pets away "to keep them safe", and his
-- light has been looking for Wick ever since. The Ringmaster is the same kind of sad: he will not let his show end. Nobody is
-- wicked. The grown-ups can't say goodbye, and every pet you bring home shows them how.
--
-- It is told while you play: Old Wick remembers one more thing after each night you finish (Beats), the monsters talk to
-- themselves and to you (Barks), each map is a chapter (Chapters), and the loading screen repeats what you have heard so far.
-- Words for kids of 7 to 12: nobody "dies", pets "rest" and "come home". Lines stay under about 40 letters (a phone bubble).
-- Data only.

export type Barks = {
	Name: string, -- shown over the bubble
	Color: Color3, -- the name's colour
	Patrol: { string }, -- now and then while he walks his round (he does not know you are there)
	Chase: { string }, -- the moment he sees a dog
	Search: { string }, -- he lost you and is looking
	Catch: { string }, -- he caught a dog
}

export type StoryConfig = {
	Beats: { string }, -- Old Wick's memories, in order: beat N is told after N finished nights
	Chapters: { [string]: { Title: string } }, -- by map id: the loading screen says it on the way in
	HomeTitle: string, -- the loading screen on the way back to the lobby
	Tips: { string }, -- loading screen lines for a dog who has heard no memory yet
	Barks: { [string]: Barks }, -- by monster id (the Monster attribute on Workspace.Live.Lamplighter)
	BarkSeconds: number, -- a bubble stays this long
	MutterEvery: { number }, -- seconds between Patrol lines: { min, max }
	BarkDistance: number, -- studs: bubbles show to dogs this close
}

local Story: StoryConfig = {
	Beats = {
		"You did it! That pet is home now.",
		"Loved pets come to rest in the Hollow.",
		"Every candle is a pet who came home.",
		"The Lamplighter was the keeper here.",
		"He lit a candle for every pet.",
		"I was his dog. We walked every night.",
		"Then I became a ghost. He can't see me.",
		"He got so sad he locked the pets away.",
		"He thinks a cage will keep them safe.",
		"His light is still looking for me.",
		"The Ringmaster is sad in his own way.",
		"He won't let his show end. Ever.",
		"The Gardener grew a flower for each pet.",
		"She can't cut one back. Not even one.",
		"Stand by her lantern. The vines shy away.",
		"They aren't bad. They can't say goodbye.",
		"Each pet you bring home shows them how.",
		"One day he will see me. Keep going, pup.",
	},
	Chapters = {
		Lighthouse = { Title = "Chapter 1: The Keeper's Light" },
		Carnival = { Title = "Chapter 2: The Show That Never Ends" },
		Greenhouse = { Title = "Chapter 3: The Garden That Grew Too Much" },
	},
	HomeTitle = "Home to Pawprint Hollow...",
	Tips = {
		"Dogs can see ghosts. Grown-ups can't.",
		"Every pet you rescue comes home.",
		"Old Wick knows the way. Ask him.",
	},
	Barks = {
		Lamplighter = {
			Name = "The Lamplighter",
			Color = Color3.fromRGB(255, 214, 120),
			Patrol = {
				"Wick? Where are you, boy?",
				"All locked up. All safe.",
				"I won't lose one more.",
				"Here, boy... here, Wick...",
			},
			Chase = {
				"Wick?! Is that you?",
				"Who's there? Come to the light!",
				"A dog! Wait! Come back!",
			},
			Search = {
				"Not Wick. Never Wick.",
				"Come back. It's safe with me.",
			},
			Catch = {
				"There now. Safe and sound.",
				"Stay. I'll keep you safe.",
			},
		},
		Ringmaster = {
			Name = "The Ringmaster",
			Color = Color3.fromRGB(255, 120, 170),
			Patrol = {
				"The show must go on!",
				"Places, my little stars!",
				"One more show. Just one more.",
				"Nobody goes home tonight!",
			},
			Chase = {
				"A new star for my show!",
				"You there! Back on stage!",
			},
			Search = {
				"The show isn't over...",
				"Where did my star go?",
			},
			Catch = {
				"Take a bow, little star!",
				"You'll love the show. You'll see.",
			},
		},
		Gardener = {
			Name = "The Gardener",
			Color = Color3.fromRGB(150, 255, 140),
			Patrol = {
				"A flower for every pet...",
				"Grow, my darlings. Grow.",
				"I can't cut a single one.",
				"Hush now. Roots and all.",
			},
			Chase = {
				"Who is in my watering circle?",
				"Little paws in my garden!",
			},
			Search = {
				"Back on your post, little light.",
				"There. All tidy again.",
			},
			Catch = {
				"I'll plant you somewhere safe.",
				"Stay and grow with us.",
			},
		},
	},
	BarkSeconds = 3.5,
	MutterEvery = { 16, 28 },
	BarkDistance = 80,
}

return Story
