--!nocheck
-- Z-fight scanner (run in Studio, Edit or Server, with execute_luau or the command bar).
-- Finds pairs of visible parts whose faces lie in the same plane, face the same way and overlap, with a different colour or
-- material (the flicker Charlie keeps seeing). Axis-aligned boxes only: Parts with Shape Block and MeshParts by their bounding box.
-- Set FIX = true to nudge the smaller face's part out along the face normal by NUDGE studs (tagged with attribute ZNudged).
-- ROOTS: the folders to scan. Prints "zfight: N pairs" and the first pairs found.
local ROOTS = ROOTS or { workspace }
local FIX = FIX or false
local NUDGE = 0.03
local EPS = 0.012
local MIN_AREA = 0.04

local function axisAligned(cf)
	local r, u, b = cf.RightVector, cf.UpVector, cf.LookVector
	local function ok(v)
		local a = math.max(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
		return a > 0.9999
	end
	return ok(r) and ok(u) and ok(b)
end

local parts = {}
for _, root in ROOTS do
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.98 and not d:IsA("Terrain") then
			local okShape = d:IsA("MeshPart") or (d.ClassName == "Part" and d.Shape == Enum.PartType.Block)
			if okShape and axisAligned(d.CFrame) and not d:FindFirstAncestorOfClass("Tool") then
				table.insert(parts, d)
			end
		end
	end
end

-- world AABB of an axis-aligned part
local function box(p)
	local cf, s = p.CFrame, p.Size
	local half = (cf.RightVector * s.X):Abs() / 2 + (cf.UpVector * s.Y):Abs() / 2 + (cf.LookVector * s.Z):Abs() / 2
	return cf.Position - half, cf.Position + half
end

local AX = { "X", "Y", "Z" }
local buckets = {}
local faces = {}
for i, p in parts do
	local lo, hi = box(p)
	for a = 1, 3 do
		local k = AX[a]
		for sgn = -1, 1, 2 do
			local plane = if sgn < 0 then lo[k] else hi[k]
			local key = a * 10 + (sgn + 1) .. ":" .. math.floor(plane / EPS + 0.5)
			local f = { part = p, a = a, sgn = sgn, plane = plane, lo = lo, hi = hi }
			buckets[key] = buckets[key] or {}
			table.insert(buckets[key], f)
		end
	end
	if i % 2000 == 0 then
		task.wait()
	end
end

local function overlap(f, g)
	local area = 1
	for b = 1, 3 do
		if b ~= f.a then
			local k = AX[b]
			local d = math.min(f.hi[k], g.hi[k]) - math.max(f.lo[k], g.lo[k])
			if d <= 0.02 then
				return 0
			end
			area *= d
		end
	end
	return area
end

local pairsFound = {}
local seen = {}
for key, list in buckets do
	-- also compare against the neighbouring rounding bucket
	local a, idx = string.match(key, "^(%d+):(%-?%d+)$")
	local near = buckets[a .. ":" .. (tonumber(idx) + 1)]
	local all = table.clone(list)
	if near then
		for _, g in near do
			table.insert(all, g)
		end
	end
	for i = 1, #list do
		local f = list[i]
		for j = i + 1, #all do
			local g = all[j]
			if f.part ~= g.part and math.abs(f.plane - g.plane) <= EPS then
				local p, q = f.part, g.part
				local differ = p.Color ~= q.Color or p.Material ~= q.Material or p:IsA("MeshPart") ~= q:IsA("MeshPart")
				local area = overlap(f, g)
				if differ and area >= MIN_AREA then
					local id = if p:GetDebugId() < q:GetDebugId() then p:GetDebugId() .. q:GetDebugId() else q:GetDebugId() .. p:GetDebugId()
					local k2 = id .. f.a .. f.sgn
					if not seen[k2] then
						seen[k2] = true
						table.insert(pairsFound, { f = f, g = g, area = area })
					end
				end
			end
		end
	end
end

local lines = {}
local fixed = 0
for n, pr in pairsFound do
	local f, g = pr.f, pr.g
	if n <= 60 then
		table.insert(lines, string.format("%s | %s  %s%s %.1f", f.part:GetFullName(), g.part:GetFullName(), f.sgn > 0 and "+" or "-", AX[f.a], pr.area))
	end
	if FIX then
		-- nudge the part whose face is smaller, outwards along the shared normal
		local function faceArea(h)
			local s = 1
			for b = 1, 3 do
				if b ~= h.a then
					s *= h.hi[AX[b]] - h.lo[AX[b]]
				end
			end
			return s
		end
		local small = if faceArea(f) <= faceArea(g) then f else g
		local p = small.part
		if not p:GetAttribute("ZNudgedRC") then
			local dir = Vector3.zero
			if small.a == 1 then dir = Vector3.new(small.sgn, 0, 0) elseif small.a == 2 then dir = Vector3.new(0, small.sgn, 0) else dir = Vector3.new(0, 0, small.sgn) end
			p.CFrame = p.CFrame + dir * NUDGE
			p:SetAttribute("ZNudgedRC", true)
			fixed += 1
		end
	end
end
return string.format("zfight: %d pairs in %d parts (fixed %d)\n%s", #pairsFound, #parts, fixed, table.concat(lines, "\n"))
