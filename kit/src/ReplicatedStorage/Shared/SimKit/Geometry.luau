--!strict
-- Shared/SimKit/Geometry: distance and path math on plain X/Y/Z records (Vector3 works; so do the test fakes). Pure.
export type Point = { X: number, Y: number, Z: number }

local Geometry = {}

function Geometry.distance(a: Point, b: Point): number
	local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Flat (XZ) distance: plots and pads are judged on the ground plane, so jumping doesn't break a check.
function Geometry.flat(a: Point, b: Point): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- Point at fraction t (0..1) of a polyline's LENGTH: (x, y, z, i) where i is the segment index it lies on.
function Geometry.along(points: { Point }, t: number): (number, number, number, number)
	local n = #points
	if n == 0 then
		return 0, 0, 0, 0
	elseif n == 1 then
		return points[1].X, points[1].Y, points[1].Z, 1
	end
	local total = 0
	for i = 1, n - 1 do
		total += Geometry.distance(points[i], points[i + 1])
	end
	local want = math.clamp(t, 0, 1) * total
	for i = 1, n - 1 do
		local a, b = points[i], points[i + 1]
		local len = Geometry.distance(a, b)
		if want <= len or i == n - 1 then
			local f = if len > 0 then math.clamp(want / len, 0, 1) else 0
			return a.X + (b.X - a.X) * f, a.Y + (b.Y - a.Y) * f, a.Z + (b.Z - a.Z) * f, i
		end
		want -= len
	end
	local last = points[n]
	return last.X, last.Y, last.Z, n - 1
end

return Geometry
