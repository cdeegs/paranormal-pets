--!strict
-- Pets/ComebackRules: the daily gift ladder and the Pet of the Week as plain math (Config/Comeback). No Instances, so the spec tests it.
local Comeback = require(script.Parent.Parent.Config.Comeback)

export type GiftSave = { Last: number, Streak: number, Forgiven: boolean }
export type EventSave = { Week: number, Count: number, Got: { [string]: boolean } }

local ComebackRules = {}

-- Day and week numbers (UTC) from a unix time. The week rolls over like ExtrasService's weekly goal.
function ComebackRules.day(t: number): number
	return math.floor(t / 86400)
end

function ComebackRules.week(t: number): number
	return math.floor(t / 604800)
end

-- Seconds until the next day / week starts.
function ComebackRules.untilNextDay(t: number): number
	return (ComebackRules.day(t) + 1) * 86400 - t
end

function ComebackRules.untilNextWeek(t: number): number
	return (ComebackRules.week(t) + 1) * 604800 - t
end

-- Can today's gift be claimed? Returns (canClaim, the streak after claiming, whether a missed day is being forgiven).
function ComebackRules.status(gift: GiftSave, today: number): (boolean, number, boolean)
	if gift.Last == today then
		return false, gift.Streak, false
	end
	local gap = today - gift.Last
	if gift.Last > 0 and gap == 1 then
		return true, gift.Streak + 1, false
	end
	if gift.Last > 0 and gap >= 2 and gap - 1 <= Comeback.ForgiveDays and not gift.Forgiven then
		return true, gift.Streak + 1, true
	end
	return true, 1, false
end

-- The ladder day (1..7) for a streak.
function ComebackRules.ladderDay(streak: number): number
	return (math.max(1, math.floor(streak)) - 1) % #Comeback.Ladder + 1
end

-- Claims today's gift in `gift` (changes it). Returns the gift, its ladder day and whether a missed day was forgiven, or nil.
function ComebackRules.claim(gift: GiftSave, today: number): (Comeback.Gift?, number, boolean)
	local can, streak, saved = ComebackRules.status(gift, today)
	if not can then
		return nil, ComebackRules.ladderDay(gift.Streak), false
	end
	gift.Last = today
	gift.Streak = streak
	if saved then
		gift.Forgiven = true
	end
	local day = ComebackRules.ladderDay(streak)
	if day == #Comeback.Ladder then
		gift.Forgiven = false -- a full week earns the safety net back
	end
	return Comeback.Ladder[day], day, saved
end

-- This week's Pet of the Week.
function ComebackRules.eventPet(week: number): string
	return Comeback.EventPets[week % #Comeback.EventPets + 1]
end

-- Moves an event save to `week` (a new week starts at 0).
function ComebackRules.ensureWeek(save: EventSave, week: number)
	if save.Week ~= week then
		save.Week = week
		save.Count = 0
		save.Got = {}
	end
end

-- One more Pet of the Week rescued: returns the steps this reached (marked as got).
function ComebackRules.addRescue(save: EventSave): { Comeback.EventStep }
	save.Count += 1
	local reached: { Comeback.EventStep } = {}
	for i, step in Comeback.EventSteps do
		local key = tostring(i)
		if save.Count >= step.Need and not save.Got[key] then
			save.Got[key] = true
			table.insert(reached, step)
		end
	end
	return reached
end

return ComebackRules
