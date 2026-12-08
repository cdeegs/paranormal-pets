--!strict
-- Shared/SimKit/Plots: plot assignment rules. Plots are AUTHORED slots (tag Config/SimKit.Plots.Tag, attribute PlotId);
-- the first free id goes to a joining player (Steal a X: "first free plot by index"), and leaving frees it. Pure.
local Plots = {}

-- Lowest free plot id, or nil when every authored plot is taken (the server should be sized plots = max players).
function Plots.pick(ids: { number }, owners: { [number]: number }): number?
	local best: number? = nil
	for _, id in ids do
		if owners[id] == nil and (best == nil or id < (best :: number)) then
			best = id
		end
	end
	return best
end

-- Authored slot part name: "Slot_01".
function Plots.slotName(prefix: string, slot: number): string
	return string.format("%s%02d", prefix, slot)
end

-- Slot number from an authored name ("Slot_07" -> 7), or nil.
function Plots.slotOf(prefix: string, name: string): number?
	if string.sub(name, 1, #prefix) ~= prefix then
		return nil
	end
	local n = tonumber(string.sub(name, #prefix + 1))
	if n == nil or n < 1 or n ~= math.floor(n) then
		return nil
	end
	return n
end

return Plots
