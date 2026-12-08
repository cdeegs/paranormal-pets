--!strict
-- DataDelta.spec: path deltas (Bible 56a). Nested set/delete, arrays, whole-key collapse, and apply(diff(a, b)) == b
-- for seeded random nested tables.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataDelta = require(ReplicatedStorage.Shared.DataDelta)
local T = require(script.Parent.T)

-- any: compares arbitrary nested data.
local function same(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function pathText(change: DataDelta.Change): string
	local parts = {}
	for _, k in change.p do
		table.insert(parts, tostring(k))
	end
	return table.concat(parts, ".")
end

return function(t: T.Context)
	-- No change, scalar change
	t.eq(#DataDelta.diffKey("Money", 5, 5, 32), 0, "same scalar -> no changes")
	local scalar = DataDelta.diffKey("Money", 5, 70, 32)
	t.ok(#scalar == 1 and pathText(scalar[1]) == "Money" and scalar[1].v == 70, "scalar -> one whole-key change")
	local same1 = { A = { B = 1 }, List = { 1, 2, 3 } }
	t.eq(#DataDelta.diffKey("Sim", same1, DataDelta.copy(same1), 32), 0, "equal tables (different refs) -> no changes")

	-- Nested set and delete only touch their paths
	local old = { Units = { u1 = { Id = "ember", Slot = 1 }, u2 = { Id = "frost", Slot = 2 } }, Bank = 10, Rebirths = 0 }
	local new = DataDelta.copy(old)
	new.Units.u1.Slot = 4
	new.Units.u2 = nil
	new.Bank = 12
	local changes = DataDelta.diffKey("Sim", old, new, 32)
	t.eq(#changes, 3, "three paths changed")
	local byPath: { [string]: DataDelta.Change } = {}
	for _, c in changes do
		byPath[pathText(c)] = c
	end
	t.ok(byPath["Sim.Units.u1.Slot"] ~= nil and byPath["Sim.Units.u1.Slot"].v == 4, "nested set path")
	t.ok(byPath["Sim.Units.u2"] ~= nil and byPath["Sim.Units.u2"].v == nil, "delete = path without v")
	t.ok(byPath["Sim.Bank"] ~= nil and byPath["Sim.Bank"].v == 12, "sibling scalar")
	t.eq(byPath["Sim.Rebirths"], nil, "unchanged sibling not sent")
	local mirror: { [string]: any } = { Sim = DataDelta.copy(old), Money = 1 }
	local touched = DataDelta.apply(mirror, changes)
	t.ok(#touched == 1 and touched[1] == "Sim", "apply reports the touched top-level key once")
	t.ok(same(mirror.Sim, new), "apply reproduces the new value")
	t.eq(mirror.Money, 1, "untouched keys stay")

	-- Copies: the change owns its value (later edits on the server never leak into a queued change)
	local src = { Units = {} :: { [string]: any } }
	local grown = { Units = { u9 = { Id = "nova" } } }
	local add = DataDelta.diffKey("Sim", src, grown, 32)
	grown.Units.u9.Id = "changed"
	local added: any = if #add == 1 then add[1].v else nil
	t.ok(type(added) == "table" and added.Id == "nova", "change values are deep copies")

	-- Arrays grow and shrink (numeric path keys, trailing deletes)
	local a1 = { Items = { "a", "b", "c", "d", "e" } }
	local a2 = { Items = { "a", "x", "c" } }
	local shrink = DataDelta.diffKey("Bag", a1, a2, 32)
	t.eq(#shrink, 3, "index 2 set + indices 4 and 5 deleted")
	local bag: { [string]: any } = { Bag = DataDelta.copy(a1) }
	DataDelta.apply(bag, shrink)
	t.ok(same(bag.Bag, a2) and #bag.Bag.Items == 3, "array shrinks to length 3")
	local grow = DataDelta.diffKey("Bag", a2, a1, 32)
	DataDelta.apply(bag, grow)
	t.ok(same(bag.Bag, a1) and #bag.Bag.Items == 5, "array grows back to length 5")
	t.eq(type(shrink[1].p[3]), "number", "array index stays a number in the path")

	-- Whole-key collapse: over budget, or a shape change
	local big1, big2 = {}, {}
	for i = 1, 50 do
		big1[i] = i
		big2[i] = i + 1
	end
	local collapsed = DataDelta.diffKey("Fruit", big1, big2, 32)
	t.ok(#collapsed == 1 and pathText(collapsed[1]) == "Fruit" and same(collapsed[1].v, big2), "50 changes > 32 -> one whole-key change")
	t.eq(#DataDelta.diffKey("Fruit", big1, big2, 64), 50, "under the budget -> per-path changes")
	local shape = DataDelta.diffKey("X", { 1 }, 7, 32)
	t.ok(#shape == 1 and shape[1].v == 7, "table -> scalar collapses")
	local created = DataDelta.diffKey("X", nil, { A = 1 }, 32)
	t.ok(#created == 1 and same(created[1].v, { A = 1 }), "a new key is sent whole")
	local removed = DataDelta.diffKey("X", { A = 1 }, nil, 32)
	t.ok(#removed == 1 and removed[1].v == nil and #removed[1].p == 1, "a removed key is one delete")

	-- apply creates missing intermediate tables and ignores malformed paths
	local fresh: { [string]: any } = {}
	DataDelta.apply(fresh, { { p = { "Sim", "Index", "nova" }, v = true } })
	t.eq(fresh.Sim.Index.nova, true, "intermediate tables created")
	t.eq(#DataDelta.apply(fresh, { { p = { 1, "x" }, v = 1 } }), 0, "a numeric top-level key is ignored")

	-- Seeded random nested tables: apply(diff(a, b)) == b, and never more than the budget unless collapsed
	local seed = 12345
	local function rand(n: number): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed % n
	end
	local function randomValue(depth: number): any
		local roll = rand(10)
		if depth <= 0 or roll < 5 then
			if roll < 3 then
				return rand(100)
			elseif roll < 4 then
				return rand(2) == 0
			end
			return `s{rand(20)}`
		end
		local out: { [any]: any } = {}
		if rand(2) == 0 then
			for i = 1, rand(5) do
				out[i] = randomValue(depth - 1)
			end
		else
			for _ = 1, rand(5) do
				out[`k{rand(8)}`] = randomValue(depth - 1)
			end
		end
		return out
	end
	local function mutate(value: any, depth: number): any
		if type(value) ~= "table" or depth <= 0 then
			if rand(3) == 0 then
				return randomValue(1)
			end
			return value
		end
		local out = DataDelta.copy(value)
		for k, v in value do
			local roll = rand(6)
			if roll == 0 then
				out[k] = nil
			elseif roll == 1 then
				out[k] = randomValue(2)
			elseif roll == 2 then
				out[k] = mutate(v, depth - 1)
			end
		end
		if rand(3) == 0 then
			out[`k{rand(8)}`] = randomValue(2)
		end
		return out
	end
	local roundTrips, withinBudget = 0, 0
	for _ = 1, 300 do
		local a = randomValue(4)
		local b = mutate(a, 4)
		local delta = DataDelta.diffKey("Key", a, b, 16)
		local root: { [string]: any } = { Key = DataDelta.copy(a) }
		DataDelta.apply(root, delta)
		if same(root.Key, b) then
			roundTrips += 1
		end
		if #delta <= 16 then
			withinBudget += 1
		end
	end
	t.eq(roundTrips, 300, "apply(diff(a, b)) reproduces b for 300 seeded random tables")
	t.eq(withinBudget, 300, "every delta respects the budget (or collapsed to one change)")
end
