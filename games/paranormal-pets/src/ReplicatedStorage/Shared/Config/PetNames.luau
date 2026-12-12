--!strict
-- Config/PetNames: the names a player can give a rescued pet (overhaul batch 6). A name is always one from this list, never
-- typed, so there is nothing to filter and nothing rude can appear over a pet (core player: kids 7-12).
-- Saved data keeps the position in this list (Pets.Names[creatureId] = index), so NEVER reorder or remove a name.
-- Add new names at the end only.
local PetNames: { string } = {
	"Biscuit", "Mochi", "Pickles", "Waffles", "Noodle", "Peanut", "Pumpkin", "Marshmallow",
	"Sprout", "Button", "Pebble", "Muffin", "Clover", "Jellybean", "Nugget", "Pepper",
	"Cookie", "Bubbles", "Twinkle", "Shadow", "Boo", "Misty", "Comet", "Luna",
	"Star", "Pip", "Dot", "Fig", "Bean", "Tofu", "Maple", "Hazel",
	"Willow", "Poppy", "Daisy", "Coco", "Ziggy", "Zuzu", "Momo", "Kiki",
	"Lulu", "Bingo", "Scout", "Socks", "Mittens", "Whiskers", "Toffee", "Truffle",
	"Cinnamon", "Ginger", "Honey", "Olive", "Pudding", "Dumpling", "Pancake", "Sprinkles",
	"Cupcake", "Gizmo", "Widget", "Echo", "Ember", "Frost", "Glimmer", "Nova",
	"Pixel", "Spooky", "Wisp", "Moonbeam", "Stardust", "Captain", "Sailor", "Acorn",
	"Berry", "Fluff", "Snowy", "Sunny", "Patches", "Dizzy", "Zoom",
}

return PetNames
