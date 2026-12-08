--!strict
-- Shared/DataDelta: path deltas for replicated save data (Game Bible 56a: "Send deltas"). Pure.
-- The server (DataService) keeps a shadow copy of what the client already has, diffs a changed top-level key against
-- it and sends only the changed paths; the client (DataController) applies them to its mirror.
--   Change = { p = { "Sim", "Units", "u12", "Slot" }, v = 3 }   -- set
--   Change = { p = { "Sim", "Units", "u12" } }                    -- v absent = delete
-- Array indices are numbers in paths. A key whose diff would need more than maxChanges paths (or whose shape changed:
-- table <-> scalar) collapses to ONE whole-key change { p = { key }, v = copy }, so a big rewrite never costs more than
-- sending the key once. Spec: tests/DataDelta.spec.
export type Path = { string | number }
export type Change = { p: Path, v: any? }

local DataDelta = {}

-- any: copies whatever shape it is given (save data, replicated values).
function DataDelta.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = DataDelta.copy(v)
	end
	return out
end

local function extend(path: Path, key: any): Path
	local out = table.clone(path)
	table.insert(out, key)
	return out
end

-- Appends the changes that turn `old` into `new` under `path`; false once more than `budget` changes were needed.
local function walk(old: any, new: any, path: Path, out: { Change }, budget: number): boolean
	if old == new then
		return true
	end
	if type(old) ~= "table" or type(new) ~= "table" then
		table.insert(out, { p = path, v = DataDelta.copy(new) })
		return #out <= budget
	end
	for k, v in new do
		if old[k] ~= v and not walk(old[k], v, extend(path, k), out, budget) then
			return false
		end
	end
	for k in old do
		if new[k] == nil then
			table.insert(out, { p = extend(path, k) })
			if #out > budget then
				return false
			end
		end
	end
	return true
end

-- The changes under top-level `key` that turn `old` into `new`: {} when nothing changed, one whole-key change when
-- the diff would exceed maxChanges or the value changed shape (or was created/removed).
function DataDelta.diffKey(key: string, old: any, new: any, maxChanges: number): { Change }
	if old == new then
		return {}
	end
	local whole: { Change } = { { p = { key }, v = DataDelta.copy(new) } }
	if type(old) ~= "table" or type(new) ~= "table" then
		return whole
	end
	local out: { Change } = {}
	if not walk(old, new, { key }, out, math.max(maxChanges, 1)) then
		return whole
	end
	return out
end

-- Applies changes to `root` (the client mirror, or a shadow copy). Missing intermediate tables are created. Returns
-- the top-level keys it touched, deduped, in first-touch order.
function DataDelta.apply(root: { [string]: any }, changes: { Change }): { string }
	local touched: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, change in changes do
		local path = change.p
		local top = path[1]
		if type(top) ~= "string" then
			continue -- malformed: top-level keys are strings
		end
		if not seen[top] then
			seen[top] = true
			table.insert(touched, top)
		end
		local node: any = root
		for i = 1, #path - 1 do
			local k = path[i]
			local child = node[k]
			if type(child) ~= "table" then
				child = {}
				node[k] = child
			end
			node = child
		end
		node[path[#path]] = DataDelta.copy(change.v)
	end
	return touched
end

return DataDelta
