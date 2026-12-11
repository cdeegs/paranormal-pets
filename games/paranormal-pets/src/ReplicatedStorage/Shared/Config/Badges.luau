--!strict
-- Config/Badges: Roblox badges a dog earns (v135 review add 6). Kids love them and Roblox shows them on their profile.
-- Make each badge in the Creator Hub (Experience > Engagement > Badges), then paste its id here. Id 0 = not made yet: nothing is
-- awarded (the same rule as Config/Products). ExtrasService.awardBadge gives them; the server decides.

export type Badge = { Id: number, Name: string, Description: string }

local Badges: { [string]: Badge } = {
	FirstRescue = { Id = 0, Name = "First Rescue", Description = "Brought your first pet home to the boat." },
	FullMoon = { Id = 0, Name = "Full Moon", Description = "Earned a star on the Full Moon, the last night of a Moon Week." },
	SavedFriend = { Id = 0, Name = "Saved a Friend", Description = "Carried a caught friend's spirit back to the boat." },
	BookComplete = { Id = 0, Name = "Pet Collector", Description = "Filled every page of the Pet Book." },
}

return Badges
