--!strict
-- tests/stubs/Engine: a deliberately small fake Roblox engine so kit specs and server simulations run in standalone
-- luau.exe. Virtual clock + cooperative scheduler (task.*), Instances with children/attributes/signals, and fakes for
-- the services the kit's server code touches. It is NOT Roblox: it only has to be faithful for what the specs check.
-- any: the fake mirrors dynamic engine objects; tests/stubs/Roblox gives kit code the typed view.
type Any = any

local Engine: Any = {}

-- Clock + scheduler --------------------------------------------------------------------------------------------------
local now = 1000
local seq = 0
local queue: { Any } = {}
local mainThread = coroutine.running()

Engine.studio = false -- RunService:IsStudio()
Engine.wallOffset = 1_700_000_000

local function schedule(at: number, thread: thread, args: Any)
	seq += 1
	table.insert(queue, { at = at, seq = seq, thread = thread, args = args })
end

-- Like Roblox: an error in a spawned/resumed thread is reported (Engine.errors + printed), never thrown into the
-- code that spawned it. Sims assert #Engine.errors == 0.
-- A spec that raises an error ON PURPOSE puts EXPECTED_ERROR in the message: it is recorded in Engine.expectedErrors
-- (so green output has no error lines) and the spec asserts it there or by its own flags.
Engine.errors = {} :: { string }
Engine.expectedErrors = {} :: { string }
Engine.EXPECTED_ERROR = "[expected]"
local function resume(thread: thread, ...: Any)
	if coroutine.status(thread) ~= "suspended" then
		return
	end
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		local text = tostring(err)
		if string.find(text, Engine.EXPECTED_ERROR, 1, true) then
			table.insert(Engine.expectedErrors, text)
			return
		end
		local message = debug.traceback(thread, text)
		table.insert(Engine.errors, message)
		print("[engine] error in a spawned thread (reported, not thrown, like Roblox): " .. message)
	end
end

local task: Any = {}
function task.spawn(fn: Any, ...: Any): thread
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	resume(thread, ...)
	return thread
end
function task.defer(fn: Any, ...: Any): thread
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	schedule(now, thread, table.pack(...))
	return thread
end
function task.delay(seconds: number?, fn: Any, ...: Any): thread
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	schedule(now + (seconds or 0), thread, table.pack(...))
	return thread
end
function task.wait(seconds: number?): number
	local thread = coroutine.running()
	if thread == mainThread or not coroutine.isyieldable() then
		error("[Engine] task.wait from the main thread: run the scenario inside Engine.run(fn)", 2)
	end
	local start = now
	schedule(now + math.max(seconds or 0, 1 / 60), thread, table.pack())
	coroutine.yield()
	return now - start
end
function task.cancel(thread: thread)
	for i = #queue, 1, -1 do
		if queue[i].thread == thread then
			table.remove(queue, i)
		end
	end
	pcall(coroutine.close, thread)
end
Engine.task = task

-- Runs every scheduled job up to now + seconds, in time order.
function Engine.advance(seconds: number)
	local target = now + seconds
	while true do
		table.sort(queue, function(a: Any, b: Any): boolean
			if a.at == b.at then
				return a.seq < b.seq
			end
			return a.at < b.at
		end)
		local job = queue[1]
		if job == nil or job.at > target then
			break
		end
		table.remove(queue, 1)
		now = math.max(now, job.at)
		resume(job.thread, table.unpack(job.args, 1, job.args.n))
	end
	now = target
end

function Engine.now(): number
	return now
end

-- Runs fn in a coroutine (so it may task.wait) and advances time until it finishes (or maxSeconds pass).
function Engine.run(fn: () -> (), maxSeconds: number?)
	local done = false
	local thread = coroutine.create(function()
		fn()
		done = true
	end)
	resume(thread)
	local limit = now + (maxSeconds or 600)
	while not done and now < limit do
		Engine.advance(0.05)
		local frame = Engine.onFrame :: ((number) -> ())?
		if frame ~= nil then
			frame(0.05) -- RunService.Heartbeat, once per 0.05 s virtual frame (set below)
		end
	end
	if not done then
		error("[Engine] scenario did not finish in time", 2)
	end
end

Engine.os = setmetatable({
	clock = function(): number
		return now
	end,
	time = function(): number
		return math.floor(Engine.wallOffset + now)
	end,
}, { __index = os })

-- Datatypes ------------------------------------------------------------------------------------------------------------
local Color3Mt: Any = {}
Color3Mt.__index = Color3Mt
local function color(r: number, g: number, b: number): Any
	return setmetatable({ R = r, G = g, B = b, __type = "Color3" }, Color3Mt)
end
function Color3Mt.Lerp(self: Any, goal: Any, alpha: number): Any
	return color(self.R + (goal.R - self.R) * alpha, self.G + (goal.G - self.G) * alpha, self.B + (goal.B - self.B) * alpha)
end
function Color3Mt.ToHex(self: Any): string
	return string.format("%02X%02X%02X", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5))
end
Color3Mt.__eq = function(a: Any, b: Any): boolean
	return a.R == b.R and a.G == b.G and a.B == b.B
end
Engine.Color3 = {
	new = function(r: number?, g: number?, b: number?): Any
		return color(r or 0, g or 0, b or 0)
	end,
	fromRGB = function(r: number, g: number, b: number): Any
		return color(r / 255, g / 255, b / 255)
	end,
	fromHex = function(hex: string): Any
		local h = string.gsub(hex, "#", "")
		assert(#h == 6, "bad hex " .. hex)
		local function byte(i: number): number
			return (tonumber(string.sub(h, i, i + 1), 16) :: number) / 255
		end
		return color(byte(1), byte(3), byte(5))
	end,
}

local function vec2(x: number, y: number): Any
	return { X = x, Y = y, Magnitude = math.sqrt(x * x + y * y), __type = "Vector2" }
end
local function vec3(x: number, y: number, z: number): Any
	return { X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z), __type = "Vector3" }
end
Engine.Vector2 = { new = function(x: number?, y: number?): Any
	return vec2(x or 0, y or 0)
end, zero = vec2(0, 0) }
Engine.Vector3 = { new = function(x: number?, y: number?, z: number?): Any
	return vec3(x or 0, y or 0, z or 0)
end, zero = vec3(0, 0, 0) }
local function udim(s: number, o: number): Any
	return { Scale = s, Offset = o, __type = "UDim" }
end
Engine.Rect = { new = function(x0: number?, y0: number?, x1: number?, y1: number?): Any
	return { Min = Engine.Vector2.new(x0, y0), Max = Engine.Vector2.new(x1, y1), Width = (x1 or 0) - (x0 or 0), Height = (y1 or 0) - (y0 or 0), __type = "Rect" }
end }
Engine.UDim = { new = function(s: number?, o: number?): Any
	return udim(s or 0, o or 0)
end }
local function udim2(xs: number, xo: number, ys: number, yo: number): Any
	return { X = udim(xs, xo), Y = udim(ys, yo), __type = "UDim2" }
end
Engine.UDim2 = {
	new = function(xs: number?, xo: number?, ys: number?, yo: number?): Any
		return udim2(xs or 0, xo or 0, ys or 0, yo or 0)
	end,
	fromScale = function(x: number, y: number): Any
		return udim2(x, 0, y, 0)
	end,
	fromOffset = function(x: number, y: number): Any
		return udim2(0, x, 0, y)
	end,
}
Engine.CFrame = { new = function(x: number?, y: number?, z: number?): Any
	return { Position = vec3(x or 0, y or 0, z or 0), __type = "CFrame" }
end, lookAt = function(at: Any, _target: Any, _up: Any?): Any
	return { Position = vec3(at.X, at.Y, at.Z), __type = "CFrame" }
end }
Engine.TweenInfo = { new = function(t: number?, style: Any?, dir: Any?): Any
	return { Time = t or 1, EasingStyle = style, EasingDirection = dir, __type = "TweenInfo" }
end }
Engine.Font = { new = function(family: string, weight: Any?): Any
	return { Family = family, Weight = weight, __type = "Font" }
end }
Engine.Random = { new = function(seed: number?): Any
	local state = seed or 1
	local function nextFloat(): number
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
	return {
		NextNumber = function(_self: Any, a: number?, b: number?): number
			local lo, hi = a or 0, b or 1
			return lo + (hi - lo) * nextFloat()
		end,
		NextInteger = function(_self: Any, a: number, b: number): number
			return a + math.floor(nextFloat() * (b - a + 1))
		end,
	}
end }
Engine.ColorSequence = { new = function(a: Any, b: Any?): Any
	if type(a) == "table" and a.__type ~= "Color3" then
		return { Keypoints = a, __type = "ColorSequence" }
	end
	return { Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = b or a } }, __type = "ColorSequence" }
end }
Engine.ColorSequenceKeypoint = { new = function(time: number, value: Any): Any
	return { Time = time, Value = value, __type = "ColorSequenceKeypoint" }
end }
Engine.NumberSequence = { new = function(a: Any, b: Any?): Any
	if type(a) == "table" then
		return { Keypoints = a, __type = "NumberSequence" }
	end
	return { Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = b or a } }, __type = "NumberSequence" }
end }
Engine.NumberRange = { new = function(min: number, max: number?): Any
	return { Min = min, Max = max or min, __type = "NumberRange" }
end }
Engine.NumberSequenceKeypoint = { new = function(time: number, value: number): Any
	return { Time = time, Value = value, __type = "NumberSequenceKeypoint" }
end }
Engine.DateTime = { now = function(): Any
	return { UnixTimestamp = math.floor(Engine.wallOffset + now), UnixTimestampMillis = math.floor((Engine.wallOffset + now) * 1000) }
end }
Engine.tick = function(): number
	return Engine.wallOffset + now
end

-- Signals -------------------------------------------------------------------------------------------------------------
local function newSignal(): Any
	local signal: Any = { __type = "RBXScriptSignal", _listeners = {} }
	function signal.Connect(self: Any, fn: Any): Any
		local conn: Any = { Connected = true, __type = "RBXScriptConnection" }
		local entry = { fn = fn, conn = conn }
		table.insert(self._listeners, entry)
		function conn.Disconnect(c: Any)
			c.Connected = false
			local i = table.find(self._listeners, entry)
			if i then
				table.remove(self._listeners, i)
			end
		end
		return conn
	end
	function signal.Once(self: Any, fn: Any): Any
		local conn: Any
		conn = self:Connect(function(...: Any)
			conn:Disconnect()
			fn(...)
		end)
		return conn
	end
	function signal.Wait(self: Any): Any
		local thread = coroutine.running()
		self:Once(function(...: Any)
			schedule(now, thread, table.pack(...))
		end)
		return coroutine.yield()
	end
	function signal.Fire(self: Any, ...: Any)
		for _, entry: Any in table.clone(self._listeners) do
			if entry.conn.Connected then
				task.spawn(entry.fn, ...)
			end
		end
	end
	return signal
end
Engine.newSignal = newSignal

-- Instances ------------------------------------------------------------------------------------------------------------
local SUPER: { [string]: string } = {
	Folder = "Instance", ModuleScript = "LuaSourceContainer", Script = "LuaSourceContainer", LocalScript = "LuaSourceContainer",
	LuaSourceContainer = "Instance", RemoteEvent = "Instance", UnreliableRemoteEvent = "Instance", RemoteFunction = "Instance",
	BindableEvent = "Instance", Player = "Instance", Configuration = "Instance", Model = "PVInstance", PVInstance = "Instance",
	Part = "BasePart", BasePart = "PVInstance", Sound = "Instance", TeleportOptions = "Instance", ScreenGui = "LayerCollector",
	LayerCollector = "GuiBase2d", GuiBase2d = "Instance", Frame = "GuiObject", GuiObject = "GuiBase2d", TextLabel = "GuiObject",
	ImageLabel = "GuiObject", TextButton = "GuiButton", ImageButton = "GuiButton", GuiButton = "GuiObject", UIScale = "Instance",
	DataModel = "Instance", PlayerGui = "Instance",
}
local function isA(className: string, wanted: string): boolean
	local c: string? = className
	while c do
		if c == wanted then
			return true
		end
		c = SUPER[c]
	end
	return wanted == "Instance"
end

local InstanceMt: Any = {}
local Methods: Any = {}

local function newInstance(className: string, name: string?): Any
	local self: Any = {
		__type = "Instance",
		_props = { Name = name or className, ClassName = className },
		_children = {},
		_attrs = {},
		_attrSignals = {},
		_propSignals = {},
		ChildAdded = newSignal(),
		DescendantAdded = newSignal(),
		Destroying = newSignal(),
		AttributeChanged = newSignal(),
	}
	return setmetatable(self, InstanceMt)
end

InstanceMt.__index = function(self: Any, key: string): Any
	local props: Any = rawget(self, "_props")
	local v = props[key]
	if v ~= nil then
		return v
	end
	local m = Methods[key]
	if m ~= nil then
		return m
	end
	local children: Any = rawget(self, "_children")
	for _, child in children do
		if child._props.Name == key then
			return child
		end
	end
	return nil
end
InstanceMt.__newindex = function(self: Any, key: string, value: Any)
	if key == "Parent" then
		local old = self._props.Parent
		if old == value then
			return
		end
		if old then
			local list = old._children
			local i = table.find(list, self)
			if i then
				table.remove(list, i)
			end
		end
		self._props.Parent = value
		if value then
			table.insert(value._children, self)
			value.ChildAdded:Fire(self)
			local node = value
			while node do
				node.DescendantAdded:Fire(self)
				node = node._props.Parent
			end
		end
	else
		self._props[key] = value
	end
	local sig = self._propSignals[key]
	if sig then
		sig:Fire()
	end
end
InstanceMt.__tostring = function(self: Any): string
	return self._props.Name
end

function Methods.IsA(self: Any, className: string): boolean
	return isA(self._props.ClassName, className)
end
function Methods.FindFirstChild(self: Any, name: string, recursive: boolean?): Any
	for _, child in self._children do
		if child._props.Name == name then
			return child
		end
	end
	if recursive then
		for _, child in self._children do
			local found = child:FindFirstChild(name, true)
			if found then
				return found
			end
		end
	end
	return nil
end
function Methods.FindFirstChildOfClass(self: Any, className: string): Any
	for _, child in self._children do
		if child._props.ClassName == className then
			return child
		end
	end
	return nil
end
function Methods.FindFirstChildWhichIsA(self: Any, className: string): Any
	for _, child in self._children do
		if isA(child._props.ClassName, className) then
			return child
		end
	end
	return nil
end
function Methods.FindFirstAncestorOfClass(self: Any, className: string): Any
	local node = self._props.Parent
	while node do
		if node._props.ClassName == className then
			return node
		end
		node = node._props.Parent
	end
	return nil
end
function Methods.FindFirstAncestorWhichIsA(self: Any, className: string): Any
	local node = self._props.Parent
	while node do
		if isA(node._props.ClassName, className) then
			return node
		end
		node = node._props.Parent
	end
	return nil
end
function Methods.WaitForChild(self: Any, name: string, timeout: number?): Any
	local found = self:FindFirstChild(name)
	if found or not coroutine.isyieldable() or coroutine.running() == mainThread then
		return found
	end
	local deadline = now + (timeout or 5)
	while now < deadline do
		task.wait(0.1)
		found = self:FindFirstChild(name)
		if found then
			return found
		end
	end
	return nil
end
function Methods.GetChildren(self: Any): Any
	return table.clone(self._children)
end
function Methods.GetDescendants(self: Any): Any
	local out = {}
	local function walk(node: Any)
		for _, c in node._children do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Methods.IsDescendantOf(self: Any, ancestor: Any): boolean
	local node = self._props.Parent
	while node do
		if node == ancestor then
			return true
		end
		node = node._props.Parent
	end
	return false
end
function Methods.GetFullName(self: Any): string
	local parts = {}
	local node = self
	while node and node._props.ClassName ~= "DataModel" do
		table.insert(parts, 1, node._props.Name)
		node = node._props.Parent
	end
	return table.concat(parts, ".")
end
function Methods.SetAttribute(self: Any, name: string, value: Any)
	if self._attrs[name] == value then
		return
	end
	self._attrs[name] = value
	self.AttributeChanged:Fire(name)
	local sig = self._attrSignals[name]
	if sig then
		sig:Fire()
	end
end
function Methods.GetAttribute(self: Any, name: string): Any
	return self._attrs[name]
end
function Methods.GetAttributes(self: Any): Any
	return table.clone(self._attrs)
end
function Methods.GetAttributeChangedSignal(self: Any, name: string): Any
	local sig = self._attrSignals[name] or newSignal()
	self._attrSignals[name] = sig
	return sig
end
function Methods.GetPropertyChangedSignal(self: Any, name: string): Any
	local sig = self._propSignals[name] or newSignal()
	self._propSignals[name] = sig
	return sig
end
-- CollectionService tags (the CollectionService fake below reads the same registry).
local tagged: { [string]: { Any } } = {}
local tagAdded: { [string]: Any } = {}
local tagRemoved: { [string]: Any } = {}
local function tagSignal(map: { [string]: Any }, tag: string): Any
	local sig = map[tag] or newSignal()
	map[tag] = sig
	return sig
end
function Methods.AddTag(self: Any, tag: string)
	local list = tagged[tag] or {}
	tagged[tag] = list
	if table.find(list, self) == nil then
		table.insert(list, self)
		tagSignal(tagAdded, tag):Fire(self)
	end
end
function Methods.RemoveTag(self: Any, tag: string)
	local list = tagged[tag]
	local i = list and table.find(list, self)
	if list and i then
		table.remove(list, i)
		tagSignal(tagRemoved, tag):Fire(self)
	end
end
function Methods.HasTag(self: Any, tag: string): boolean
	local list = tagged[tag]
	return list ~= nil and table.find(list, self) ~= nil
end
function Methods.GetTags(self: Any): { string }
	local out = {}
	for tag, list in tagged do
		if table.find(list, self) then
			table.insert(out, tag)
		end
	end
	return out
end
-- Pivots: a Model keeps its pivot; a part's pivot is its Position (sims read X/Y/Z only).
function Methods.GetPivot(self: Any): Any
	local pivot = self._props.Pivot
	if pivot then
		return pivot
	end
	local p = self._props.Position or vec3(0, 0, 0)
	return { Position = p, __type = "CFrame" }
end
function Methods.PivotTo(self: Any, cf: Any)
	self._props.Pivot = cf
	if self._props.Position ~= nil or isA(self._props.ClassName, "BasePart") then
		self._props.Position = cf.Position
	end
end
function Methods.Destroy(self: Any)
	for _, tag in Methods.GetTags(self) do
		Methods.RemoveTag(self, tag)
	end
	self.Destroying:Fire()
	for _, c: Any in table.clone(self._children) do
		c:Destroy()
	end
	self.Parent = nil
	rawset(self, "_destroyed", true)
end
function Methods.ClearAllChildren(self: Any)
	for _, c: Any in table.clone(self._children) do
		c:Destroy()
	end
end
function Methods.Clone(self: Any): Any
	local copy = newInstance(self._props.ClassName, self._props.Name)
	for k, v in self._props do
		if k ~= "Parent" then
			copy._props[k] = v
		end
	end
	for k, v in self._attrs do
		copy._attrs[k] = v
	end
	for _, tag in Methods.GetTags(self) do
		Methods.AddTag(copy, tag)
	end
	for _, c in self._children do
		c:Clone().Parent = copy
	end
	return copy
end

-- Remotes: FireClient/FireAllClients are recorded in Engine.sent; Engine.clientFire simulates a client.
Engine.sent = {} :: { Any }
function Methods.FireClient(self: Any, player: Any, ...: Any)
	table.insert(Engine.sent, { remote = self._props.Name, player = player, args = table.pack(...) })
end
function Methods.FireAllClients(self: Any, ...: Any)
	table.insert(Engine.sent, { remote = self._props.Name, player = "all", args = table.pack(...) })
end
function Methods.FireServer(_self: Any, ...: Any)
	error("[Engine] FireServer is client-side; use Engine.clientFire in server sims")
end

local function remoteSignals(inst: Any)
	inst._props.OnServerEvent = newSignal()
	inst._props.OnClientEvent = newSignal()
end

Engine.Instance = {
	new = function(className: string, parent: Any?): Any
		local inst = newInstance(className)
		if className == "RemoteEvent" or className == "UnreliableRemoteEvent" then
			remoteSignals(inst)
		elseif className == "TeleportOptions" then
			inst._props.SetTeleportData = function(o: Any, data: Any)
				o._props.TeleportData = data
			end
		elseif className == "BindableEvent" then
			inst._props.Event = newSignal()
			inst._props.Fire = function(o: Any, ...: Any)
				o._props.Event:Fire(...)
			end
		end
		if parent then
			inst.Parent = parent
		end
		return inst
	end,
}

-- The data model + services -------------------------------------------------------------------------------------------
local game = newInstance("DataModel", "Game")
game._props.JobId = "test-job"
game._props.PlaceId = 0
game._props.PrivateServerId = ""
game._props.PrivateServerOwnerId = 0
game._props.CreatorId = 0
Engine.closeCallbacks = {} :: { Any }
game._props.BindToClose = function(_self: Any, fn: Any)
	table.insert(Engine.closeCallbacks, fn)
end
Engine.game = game

local services: { [string]: Any } = {}
local function service(name: string): Any
	local s = services[name]
	if s then
		return s
	end
	s = newInstance(name, name)
	s.Parent = game
	services[name] = s
	return s
end
game._props.GetService = function(_self: Any, name: string): Any
	return service(name)
end
Engine.service = service

-- Players
local Players = service("Players")
Players._props.PlayerAdded = newSignal()
Players._props.PlayerRemoving = newSignal()
Players._props.GetPlayers = function(self: Any): Any
	local out = {}
	for _, c in self._children do
		if c._props.ClassName == "Player" then
			table.insert(out, c)
		end
	end
	return out
end
Players._props.GetPlayerByUserId = function(self: Any, userId: number): Any
	for _, p in self:GetPlayers() do
		if p._props.UserId == userId then
			return p
		end
	end
	return nil
end
Engine.kicks = {} :: { [number]: string }
function Engine.addPlayer(userId: number, name: string?): Any
	local p = newInstance("Player", name or ("Player" .. userId))
	p._props.UserId = userId
	p._props.DisplayName = name or ("Player" .. userId)
	p._props.JoinData = {}
	p._props.CharacterAdded = newSignal()
	p._props.CharacterRemoving = newSignal()
	p._props.GetJoinData = function(o: Any): Any
		return o._props.JoinData
	end
	p._props.Kick = function(o: Any, message: string?)
		Engine.kicks[o._props.UserId] = message or ""
		Engine.removePlayer(o)
	end
	p.Parent = Players
	Players._props.PlayerAdded:Fire(p)
	return p
end
function Engine.removePlayer(p: Any)
	if p._props.Parent ~= Players then
		return
	end
	Players._props.PlayerRemoving:Fire(p)
	p.Parent = nil
end

-- RunService
local RunService = service("RunService")
RunService._props.IsStudio = function(): boolean
	return Engine.studio
end
RunService._props.IsServer = function(): boolean
	return true
end
RunService._props.IsClient = function(): boolean
	return false
end
RunService._props.Heartbeat = newSignal()
Engine.onFrame = function(dt: number)
	RunService._props.Heartbeat:Fire(dt)
end

-- CollectionService (same registry as Instance:AddTag)
local Collection = service("CollectionService")
Collection._props.GetTagged = function(_self: Any, tag: string): Any
	return table.clone(tagged[tag] or {})
end
Collection._props.HasTag = function(_self: Any, inst: Any, tag: string): boolean
	return Methods.HasTag(inst, tag)
end
Collection._props.AddTag = function(_self: Any, inst: Any, tag: string)
	Methods.AddTag(inst, tag)
end
Collection._props.RemoveTag = function(_self: Any, inst: Any, tag: string)
	Methods.RemoveTag(inst, tag)
end
Collection._props.GetTags = function(_self: Any, inst: Any): Any
	return Methods.GetTags(inst)
end
Collection._props.GetInstanceAddedSignal = function(_self: Any, tag: string): Any
	return tagSignal(tagAdded, tag)
end
Collection._props.GetInstanceRemovedSignal = function(_self: Any, tag: string): Any
	return tagSignal(tagRemoved, tag)
end

-- MarketplaceService
local Market = service("MarketplaceService")
Market._props.PromptGamePassPurchaseFinished = newSignal()
Market._props.PromptProductPurchaseFinished = newSignal()
Engine.prompts = {} :: { Any }
Engine.ownedPasses = {} :: { [number]: { [number]: boolean } }
Engine.passApiFails = 0 -- the next N UserOwnsGamePassAsync calls error
Market._props.PromptProductPurchase = function(_self: Any, player: Any, id: number)
	table.insert(Engine.prompts, { kind = "Product", player = player, id = id })
end
Market._props.PromptGamePassPurchase = function(_self: Any, player: Any, id: number)
	table.insert(Engine.prompts, { kind = "Pass", player = player, id = id })
end
Market._props.UserOwnsGamePassAsync = function(_self: Any, userId: number, passId: number): boolean
	if Engine.passApiFails > 0 then
		Engine.passApiFails -= 1
		error("HTTP 500 (fake)")
	end
	local owned = Engine.ownedPasses[userId]
	return owned ~= nil and owned[passId] == true
end
Engine.trialPasses = {} :: { [number]: { [number]: boolean } } -- [userId][passId] = true: owned only via a free trial
Market._props.GetPassOwnershipAsync = function(_self: Any, player: Any, passId: number): Any
	local owned = Engine.ownedPasses[player.UserId]
	local trial = Engine.trialPasses[player.UserId]
	local active = owned ~= nil and owned[passId] == true
	return { Owned = active and not (trial ~= nil and trial[passId] == true), Active = active }
end
Market._props.GetProductInfoAsync = function(_self: Any, id: number, _infoType: Any?): Any
	return { PriceInRobux = 99, ProductId = id, Name = "Product " .. id }
end

-- DataStoreService (in memory)
local DataStoreService = service("DataStoreService")
Engine.dataStores = {} :: { [string]: { [string]: Any } }
DataStoreService._props.GetDataStore = function(_self: Any, name: string): Any
	local data = Engine.dataStores[name] or {}
	Engine.dataStores[name] = data
	return {
		GetAsync = function(_s: Any, key: string): Any
			return data[key]
		end,
		SetAsync = function(_s: Any, key: string, value: Any)
			data[key] = value
		end,
		UpdateAsync = function(_s: Any, key: string, fn: Any): Any
			local result = fn(data[key])
			if result ~= nil then
				data[key] = result
			end
			return data[key]
		end,
	}
end

-- MessagingService
local Messaging = service("MessagingService")
local topics: { [string]: { Any } } = {}
Messaging._props.SubscribeAsync = function(_self: Any, topic: string, fn: Any): Any
	topics[topic] = topics[topic] or {}
	table.insert(topics[topic], fn)
	return { Disconnect = function() end, Connected = true }
end
Messaging._props.PublishAsync = function(_self: Any, topic: string, message: Any)
	local subscribers: { Any } = topics[topic] or {}
	for _, fn in subscribers do
		task.spawn(fn, { Data = message, Sent = now })
	end
end

-- AnalyticsService (Roblox's): every call recorded
local RobloxAnalytics = service("AnalyticsService")
Engine.analytics = {} :: { Any }
for _, method in { "LogOnboardingFunnelStepEvent", "LogFunnelStepEvent", "LogEconomyEvent", "LogCustomEvent", "LogProgressionEvent" } do
	RobloxAnalytics._props[method] = function(_self: Any, ...: Any)
		table.insert(Engine.analytics, { method = method, args = table.pack(...) })
	end
end

-- Others
local Teleport = service("TeleportService")
Teleport._props.TeleportInitFailed = newSignal()
Engine.teleports = {} :: { Any }
Teleport._props.TeleportAsync = function(_self: Any, placeId: number, players: Any, options: Any?): Any
	table.insert(Engine.teleports, { placeId = placeId, players = players, options = options })
	return {}
end
service("PolicyService")._props.GetPolicyInfoForPlayerAsync = function(_self: Any, _player: Any): Any
	return { ArePaidRandomItemsRestricted = false, IsPaidItemTradingAllowed = true }
end
local guid = 0
service("HttpService")._props.GenerateGUID = function(_self: Any, _wrap: boolean?): string
	guid += 1
	return string.format("guid-%04d", guid)
end
service("Workspace")._props.GetServerTimeNow = function(): number
	return Engine.wallOffset + now
end
for _, name in { "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui", "StarterPlayer", "Lighting", "SoundService" } do
	service(name)
end

-- Kit tree: a ModuleScript node for every kit module path (generated _Manifest), so instance paths resolve.
function Engine.scriptAt(path: string): Any
	if path == "" then
		return nil
	end
	local parts = string.split(path, "/")
	local node = service(parts[1])
	for i = 2, #parts do
		local child = node:FindFirstChild(parts[i])
		if child == nil then
			child = newInstance(if i == #parts then "ModuleScript" else "Folder", parts[i])
			child.Parent = node
		elseif i == #parts and child._props.ClassName == "Folder" then
			child._props.ClassName = "ModuleScript"
		end
		node = child
	end
	return node
end
-- _Manifest.luau is written into the build copy of this folder by kit/tools/check.py.
local manifest: { string } = require("./_Manifest")
for _, path in manifest do
	if not string.find(path, "Main$") then
		Engine.scriptAt(path)
	end
end

-- Simulated client actions ----------------------------------------------------------------------------------------------
function Engine.remote(name: string): Any
	local folder = service("ReplicatedStorage"):FindFirstChild("Remotes")
	return folder and folder:FindFirstChild(name)
end
function Engine.clientFire(player: Any, name: string, ...: Any)
	local remote = Engine.remote(name)
	assert(remote, "[Engine] no remote " .. name)
	remote._props.OnServerEvent:Fire(player, ...)
end
function Engine.clientInvoke(player: Any, name: string, ...: Any): ...Any
	local remote = Engine.remote(name)
	assert(remote ~= nil, "[Engine] no remote " .. name)
	local handler: (...Any) -> ...Any = remote._props.OnServerInvoke
	assert(handler ~= nil, "[Engine] no handled RemoteFunction " .. name)
	return handler(player, ...)
end
-- Messages sent to a player on a remote since index `from`.
function Engine.sentTo(player: Any, name: string): { Any }
	local out = {}
	for _, s in Engine.sent do
		if s.remote == name and (s.player == player or s.player == "all") then
			table.insert(out, s.args)
		end
	end
	return out
end

-- typeof that knows the fakes.
function Engine.typeof(value: Any): string
	if type(value) == "table" then
		local tag: string? = rawget(value, "__type") :: any
		if tag ~= nil then
			return tag
		end
		if rawget(value, "EnumType") ~= nil then
			return "EnumItem"
		end
	end
	return typeof(value)
end

local warnings: { string } = {}
Engine.warnings = warnings
Engine.quiet = true -- warn() lines are collected instead of printed
function Engine.warn(...: Any)
	local parts = {}
	for i = 1, select("#", ...) do
		table.insert(parts, tostring((select(i, ...))))
	end
	local line = table.concat(parts, " ")
	table.insert(warnings, line)
	if not Engine.quiet then
		print("WARN " .. line)
	end
end

return Engine
