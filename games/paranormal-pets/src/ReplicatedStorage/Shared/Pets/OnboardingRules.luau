--!strict
-- OnboardingRules: which side systems a player can see yet (Config/Onboarding). Pure functions; client and server both use them.
local Onboarding = require(script.Parent.Parent.Config.Onboarding)

local OnboardingRules = {}

-- True if a player with `runs` finished nights can see `id`. Unknown ids are always shown (never hide by mistake).
function OnboardingRules.unlocked(runs: number?, id: string): boolean
	local u = Onboarding.ById[id]
	if u == nil then
		return true
	end
	return (runs or 0) >= u.Nights
end

-- The unlocks that opened going from `before` to `after` finished nights, in config order (only ones with a title).
function OnboardingRules.newlyUnlocked(before: number, after: number): { string }
	local out: { string } = {}
	if after <= before then
		return out
	end
	for _, u in Onboarding.Unlocks do
		if u.Title ~= "" and u.Nights > before and u.Nights <= after then
			table.insert(out, u.Id)
		end
	end
	return out
end

-- True while just-in-time tips still show for this player.
function OnboardingRules.tipsOn(runs: number?): boolean
	return (runs or 0) < Onboarding.TipNights
end

-- True if `banked` (Pets.Banked: item id -> count) is empty: the squad has never banked anything for this player.
function OnboardingRules.neverBanked(banked: { [string]: number }?): boolean
	if banked == nil then
		return true
	end
	for _, n in banked do
		if n > 0 then
			return false
		end
	end
	return true
end

-- "Phone", "Pad" or "Pc" from UserInputService.PreferredInput.Name ("Touch", "Gamepad", "KeyboardAndMouse").
function OnboardingRules.deviceOf(lastInputName: string): string
	if lastInputName == "Touch" then
		return "Phone"
	elseif string.sub(lastInputName, 1, 7) == "Gamepad" then
		return "Pad"
	end
	return "Pc"
end

-- The tip text for the device: "Phone", "Pad" or anything else (PC).
function OnboardingRules.tipText(tipId: string, device: string): string?
	local t = Onboarding.Tips[tipId]
	if t == nil then
		return nil
	end
	return if device == "Phone" then t.Phone elseif device == "Pad" then t.Pad else t.Pc
end

return OnboardingRules
