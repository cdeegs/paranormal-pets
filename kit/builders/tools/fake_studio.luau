--!nonstrict
-- kit/builders/tools/fake_studio.luau: a tiny fake Roblox DataModel so edit-time builders can EXECUTE under luau.exe
-- (kit/tools/check.py builders). It catches what the type checker cannot: nil indexing, missing
-- children, bad ColorSequence keypoints, malformed hex colors, a builder exceeding ~1,200 instances, and duplicates on
-- a second run (idempotency). It does NOT know every Roblox property: Studio's get_script_analysis + a real run are
-- still the final check.
local Fake = {}

local created = 0
function Fake.created(): number
	return created
end

---------------------------------------------------------------- datatypes
local Color3 = {}
Color3.__index = Color3
local function color(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, Color3)
end
function Color3.new(r, g, b)
	return color(r or 0, g or 0, b or 0)
end
function Color3.fromRGB(r, g, b)
	return color(r / 255, g / 255, b / 255)
end
function Color3.fromHex(hex)
	local h = string.gsub(hex, "^#", "")
	assert(string.match(h, "^%x%x%x%x%x%x$"), `Color3.fromHex: bad hex "{hex}"`)
	return color(tonumber(string.sub(h, 1, 2), 16) / 255, tonumber(string.sub(h, 3, 4), 16) / 255, tonumber(string.sub(h, 5, 6), 16) / 255)
end
function Color3:Lerp(other, t)
	return color(self.R + (other.R - self.R) * t, self.G + (other.G - self.G) * t, self.B + (other.B - self.B) * t)
end

local Vector3 = {}
Vector3.__index = function(v, k)
	if k == "Magnitude" then
		return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
	elseif k == "Unit" then
		local m = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
		return Vector3.new(v.X / m, v.Y / m, v.Z / m)
	end
	return rawget(Vector3, k)
end
function Vector3.new(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3)
end
Vector3.__add = function(a, b)
	return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
Vector3.__sub = function(a, b)
	return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
Vector3.__mul = function(a, b)
	if type(a) == "number" then
		return Vector3.new(a * b.X, a * b.Y, a * b.Z)
	elseif type(b) == "number" then
		return Vector3.new(a.X * b, a.Y * b, a.Z * b)
	end
	return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
Vector3.__div = function(a, b)
	return Vector3.new(a.X / b, a.Y / b, a.Z / b)
end
Vector3.__unm = function(a)
	return Vector3.new(-a.X, -a.Y, -a.Z)
end

local function cross(a, b)
	return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
end

-- CFrame: position + rotation columns (right, up, back).
local CFrame = {}
CFrame.__index = function(cf, k)
	if k == "Position" then
		return cf.p
	elseif k == "LookVector" then
		return -cf.zv
	elseif k == "RightVector" then
		return cf.xv
	elseif k == "UpVector" then
		return cf.yv
	end
	return rawget(CFrame, k)
end
local function cframe(p, xv, yv, zv)
	return setmetatable({ p = p, xv = xv, yv = yv, zv = zv }, CFrame)
end
function CFrame.new(x, y, z)
	local p = if type(x) == "table" then x else Vector3.new(x or 0, y or 0, z or 0)
	return cframe(p, Vector3.new(1, 0, 0), Vector3.new(0, 1, 0), Vector3.new(0, 0, 1))
end
function CFrame.lookAt(at, target)
	local look = (target - at).Unit
	local zv = -look
	local up = Vector3.new(0, 1, 0)
	if math.abs(look.Y) > 0.999 then
		up = Vector3.new(0, 0, 1)
	end
	local xv = cross(up, zv).Unit
	local yv = cross(zv, xv)
	return cframe(at, xv, yv, zv)
end
function CFrame.Angles(rx, ry, rz)
	local function rot(axis, a)
		local c, s = math.cos(a), math.sin(a)
		if axis == "x" then
			return cframe(Vector3.new(), Vector3.new(1, 0, 0), Vector3.new(0, c, s), Vector3.new(0, -s, c))
		elseif axis == "y" then
			return cframe(Vector3.new(), Vector3.new(c, 0, -s), Vector3.new(0, 1, 0), Vector3.new(s, 0, c))
		end
		return cframe(Vector3.new(), Vector3.new(c, s, 0), Vector3.new(-s, c, 0), Vector3.new(0, 0, 1))
	end
	return rot("x", rx) * rot("y", ry) * rot("z", rz)
end
local function apply(cf, v)
	return cf.p + cf.xv * v.X + cf.yv * v.Y + cf.zv * v.Z
end
CFrame.__mul = function(a, b)
	if getmetatable(b) == Vector3 then
		return apply(a, b)
	end
	local origin = Vector3.new()
	local function dir(v)
		return apply(a, v) - apply(a, origin)
	end
	return cframe(apply(a, b.p), dir(b.xv), dir(b.yv), dir(b.zv))
end

local UDim = {}
function UDim.new(s, o)
	return { Scale = s or 0, Offset = o or 0 }
end
local UDim2 = {}
function UDim2.new(xs, xo, ys, yo)
	return { X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }
end
function UDim2.fromOffset(x, y)
	return UDim2.new(0, x, 0, y)
end
function UDim2.fromScale(x, y)
	return UDim2.new(x, 0, y, 0)
end
local Vector2 = {}
function Vector2.new(x, y)
	return { X = x or 0, Y = y or 0 }
end
Vector2.zero = Vector2.new(0, 0)

local ColorSequenceKeypoint = {}
function ColorSequenceKeypoint.new(t, c)
	assert(type(t) == "number" and t >= 0 and t <= 1, "ColorSequenceKeypoint time must be 0..1")
	assert(getmetatable(c) == Color3, "ColorSequenceKeypoint needs a Color3")
	return { Time = t, Value = c }
end
local ColorSequence = {}
function ColorSequence.new(a, b)
	if getmetatable(a) == Color3 then
		return { Keypoints = { ColorSequenceKeypoint.new(0, a), ColorSequenceKeypoint.new(1, b or a) } }
	end
	assert(type(a) == "table" and #a >= 2, "ColorSequence needs >= 2 keypoints")
	assert(a[1].Time == 0 and a[#a].Time == 1, "ColorSequence must start at 0 and end at 1")
	for i = 2, #a do
		assert(a[i].Time >= a[i - 1].Time, "ColorSequence keypoints must be sorted")
	end
	return { Keypoints = a }
end

local Font = {}
function Font.new(family, weight)
	assert(type(family) == "string" and string.find(family, "^rbxasset://fonts/families/"), "Font family path")
	assert(not string.find(family, "Gotham"), "Gotham is banned (Bible 33)")
	return { Family = family, Weight = weight }
end

local function enumProxy(path)
	return setmetatable({}, {
		__index = function(_, k)
			return enumProxy(path .. "." .. k)
		end,
		__tostring = function()
			return path
		end,
	})
end
local Enum = enumProxy("Enum")

---------------------------------------------------------------- instances
local ISA = {
	Part = { "BasePart" }, Seat = { "Part", "BasePart" }, TextButton = { "GuiButton", "GuiObject" },
	ImageButton = { "GuiButton", "GuiObject" }, TextLabel = { "GuiObject" }, ImageLabel = { "GuiObject" },
	Frame = { "GuiObject" }, ScrollingFrame = { "GuiObject" }, TextBox = { "GuiObject" },
	ScreenGui = { "LayerCollector" }, BillboardGui = { "LayerCollector" }, SurfaceGui = { "LayerCollector" },
	Model = { "PVInstance" },
}
local SINGLE_TEXT = { TextLabel = true, TextButton = true, TextBox = true }

local Instance = {}
local tags = {} -- [tag] = { [inst] = true }
local mt = {}

local function new(class, name)
	local self = setmetatable({ __class = class, __props = { Name = name or class }, __children = {}, __attrs = {}, __tags = {}, __parent = false }, mt)
	created += 1
	return self
end

local methods = {}
function methods:FindFirstChild(name, recursive)
	for _, c in self.__children do
		if c.__props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in self.__children do
			local found = c:FindFirstChild(name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function methods:WaitForChild(name)
	return assert(self:FindFirstChild(name), `WaitForChild {name} would hang in the fake`)
end
function methods:FindFirstChildOfClass(class)
	for _, c in self.__children do
		if c.__class == class then
			return c
		end
	end
	return nil
end
function methods:GetChildren()
	return table.clone(self.__children)
end
function methods:GetDescendants()
	local out = {}
	local function walk(n)
		for _, c in n.__children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function methods:IsA(class)
	if self.__class == class or class == "Instance" then
		return true
	end
	for _, base in ISA[self.__class] or {} do
		if base == class then
			return true
		end
	end
	return false
end
function methods:IsDescendantOf(other)
	local p = self.__parent
	while p do
		if p == other then
			return true
		end
		p = p.__parent
	end
	return false
end
function methods:SetAttribute(k, v)
	assert(type(k) == "string", "attribute name")
	local t = type(v)
	assert(v == nil or t == "string" or t == "number" or t == "boolean" or type(v) == "table", `attribute {k}: unsupported value`)
	self.__attrs[k] = v
end
function methods:GetAttribute(k)
	return self.__attrs[k]
end
function methods:GetAttributes()
	return table.clone(self.__attrs)
end
function methods:Destroy()
	self.Parent = nil
	for _, c in table.clone(self.__children) do
		c:Destroy()
	end
	for tag in self.__tags do
		tags[tag][self] = nil
	end
end
function methods:ClearAllChildren()
	for _, c in table.clone(self.__children) do
		c:Destroy()
	end
end
function methods:Clone()
	local copy = new(self.__class)
	for k, v in self.__props do
		copy.__props[k] = v
	end
	for k, v in self.__attrs do
		copy.__attrs[k] = v
	end
	for tag in self.__tags do
		copy.__tags[tag] = true
		tags[tag][copy] = true
	end
	for _, c in self.__children do
		c:Clone().Parent = copy
	end
	return copy
end
function methods:AddTag(tag)
	tags[tag] = tags[tag] or {}
	tags[tag][self] = true
	self.__tags[tag] = true
end
function methods:PivotTo(cf)
	self.__props.Pivot = cf
end
function methods:GetPivot()
	return self.__props.Pivot or CFrame.new()
end
function methods:GetFullName()
	local parts = {}
	local n = self
	while n do
		table.insert(parts, 1, n.__props.Name)
		n = n.__parent
	end
	return table.concat(parts, ".")
end

mt.__index = function(self, k)
	if type(k) == "string" and string.sub(k, 1, 2) == "__" then
		return nil -- internal fields that are currently nil (e.g. __parent)
	end
	if methods[k] then
		return methods[k]
	elseif k == "ClassName" then
		return self.__class
	elseif k == "Parent" then
		return self.__parent or nil
	end
	local v = self.__props[k]
	if v ~= nil then
		return v
	end
	local child = self:FindFirstChild(k)
	if child then
		return child
	end
	if k == "Visible" or k == "Enabled" then
		return true
	end
	if k == "Text" and SINGLE_TEXT[self.__class] then
		return ""
	end
	error(`fake: {self.__class} "{self.__props.Name}" has no property or child "{k}"`, 2)
end
mt.__newindex = function(self, k, v)
	if k == "Parent" then
		if self.__parent then
			local siblings = self.__parent.__children
			local i = table.find(siblings, self)
			if i then
				table.remove(siblings, i)
			end
		end
		rawset(self, "__parent", v or false)
		if v then
			table.insert(v.__children, self)
		end
		return
	end
	assert(k ~= "ClassName", "ClassName is read-only")
	if k == "TextSize" then
		assert(type(v) == "number" and v >= 1 and v <= 100, `TextSize {v}: Roblox clamps TextSize to 1..100`)
	end
	self.__props[k] = v
end
mt.__tostring = function(self)
	return self.__props.Name
end

function Instance.new(class, parent)
	local inst = new(class)
	if parent then
		inst.Parent = parent
	end
	return inst
end

---------------------------------------------------------------- services
local game = new("DataModel", "Game")
local services = {}
for _, name in { "Workspace", "StarterGui", "ReplicatedStorage", "ServerStorage", "Lighting", "ServerScriptService", "Players", "StarterPlayer" } do
	local s = new(name, name)
	s.Parent = game
	services[name] = s
end
local CollectionService = new("CollectionService", "CollectionService")
function CollectionService:AddTag(inst, tag)
	inst:AddTag(tag)
end
function CollectionService:GetTagged(tag)
	local out = {}
	for inst in tags[tag] or {} do
		table.insert(out, inst)
	end
	return out
end
function CollectionService:HasTag(inst, tag)
	return inst.__tags[tag] == true
end
rawset(CollectionService, "AddTag", CollectionService.AddTag)
services.CollectionService = CollectionService
function game:GetService(name)
	return assert(services[name], `fake: service {name} not faked`)
end
rawset(game, "GetService", game.GetService)
created = 0

Fake.env = {
	game = game,
	workspace = services.Workspace,
	Instance = Instance,
	Enum = Enum,
	Color3 = Color3,
	Vector3 = Vector3,
	Vector2 = Vector2,
	CFrame = CFrame,
	UDim = UDim,
	UDim2 = UDim2,
	Font = Font,
	ColorSequence = ColorSequence,
	ColorSequenceKeypoint = ColorSequenceKeypoint,
}
Fake.services = services
Fake.tags = tags

-- Count every instance under the roots builders write to (for idempotency checks).
function Fake.census(): number
	local n = 0
	for _, name in { "Workspace", "StarterGui", "ReplicatedStorage", "ServerStorage", "Lighting" } do
		n += #services[name]:GetDescendants()
	end
	return n
end

return Fake
