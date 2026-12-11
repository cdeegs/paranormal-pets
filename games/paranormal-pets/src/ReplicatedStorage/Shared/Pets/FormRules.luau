--!strict
-- Pets/FormRules: Forms and the Collection Book as plain math (Batch 7). FormService decides with it; no Instances here, so
-- the spec can test every rule outside Studio. A Form is a skin you wear, one per creature id (Config/Creatures).
local Creatures = require(script.Parent.Parent.Config.Creatures)

local FormRules = {}

-- True if banking this item unlocks a new Form for someone who already has `unlocked`. Only creatures have Forms (not relics).
function FormRules.unlocksOnBank(unlocked: { [string]: boolean }, itemId: string): boolean
	return Creatures.ById[itemId] ~= nil and unlocked[itemId] ~= true
end

-- True if this player may wear this Form.
function FormRules.canEquip(unlocked: { [string]: boolean }, formId: string): boolean
	return Creatures.ById[formId] ~= nil and unlocked[formId] == true
end

-- What a player wears after asking for `formId`: asking for the one you already wear takes it off ("" = plain dog).
function FormRules.nextEquipped(current: string, formId: string): string
	return if current == formId then "" else formId
end

-- How many of the normal pets are unlocked, and how many there are (for "2 / 18" in the Book). Moonlit and Rainbow Forms are
-- bonus Forms: they don't count, so the Book can always be finished.
function FormRules.progress(unlocked: { [string]: boolean }): (number, number)
	local have, total = 0, 0
	for _, c in Creatures.List do
		if c.Variant == nil then
			total += 1
			if unlocked[c.Id] == true then
				have += 1
			end
		end
	end
	return have, total
end

return FormRules
