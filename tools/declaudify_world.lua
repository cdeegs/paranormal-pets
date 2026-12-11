-- declaudify_world.lua: run once in Studio's command bar (Edit mode), then save. Safe to run again.
-- Tidies the world's text in place, without re-running any builder (80_house would wipe the Blender art):
--   1. shorter lobby sign words (no "(H)" key hints on stone signs),
--   2. removes the always-on "Bank Here" / "Bank on the Train" labels (a voxel coin shows while carrying now),
--   3. removes the "Name (Weight)" labels over loot and loot templates (the item you'd grab shows its name now),
--   4. the boat prompt reads "Row / Boat" (the G key shows on the prompt itself).
local RENAME = {
	["THE DOGHOUSE  (H)"] = "Doghouse",
	["THE DOGHOUSE (H)"] = "Doghouse",
	["WARDROBE  (H)"] = "Wardrobe",
	["WARDROBE (H)"] = "Wardrobe",
	["COLLECTION BOOK  (H)"] = "Pet Book",
	["COLLECTION BOOK (H)"] = "Pet Book",
	["ENTER THE LIGHTHOUSE"] = "The Lighthouse",
	["MOONLIGHT CARNIVAL - NEEDS 6 STARS"] = "Moonlight Carnival",
}
local renamed, removed, prompts = 0, 0, 0
local roots = { workspace, game:GetService("ServerStorage"), game:GetService("ReplicatedStorage") }
for _, root in roots do
	for _, d in root:GetDescendants() do
		if d:IsA("TextLabel") and RENAME[d.Text] then
			d.Text = RENAME[d.Text]
			renamed += 1
		elseif d:IsA("BillboardGui") and d.Name == "Label" and d.Parent then
			local p = d.Parent
			if p.Name == "BankZone" or p:FindFirstChild("GrabPoint") then
				d:Destroy()
				removed += 1
			end
		elseif d:IsA("ProximityPrompt") and d.Name == "DrivePrompt" then
			d.ActionText = "Row"
			d.ObjectText = "Boat"
			prompts += 1
		end
	end
end
print(`[declaudify] signs renamed {renamed}, labels removed {removed}, boat prompts {prompts}`)
