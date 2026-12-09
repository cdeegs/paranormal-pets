--!strict
-- tests/stubs/Roblox: the typed Roblox surface the kit uses, for luau-analyze outside Studio, plus the fake engine
-- values (tests/stubs/Engine) for specs. kit/tools/check.py binds these as locals in a one-line prelude of every
-- build copy, so kit code is checked against these types. They follow the Roblox API reference for the members the
-- kit touches; add members here (not `any` casts in kit code) when kit code needs more of the engine.
local Engine = require("./Engine")
local Enum = require("./Enum")

export type EnumItem = Enum.EnumItem

-- Datatypes ------------------------------------------------------------------------------------------------------------
export type RBXScriptConnection = { Connected: boolean, Disconnect: (self: RBXScriptConnection) -> () }
export type RBXScriptSignal = {
	Connect: (self: RBXScriptSignal, fn: (...any) -> ()) -> RBXScriptConnection,
	Once: (self: RBXScriptSignal, fn: (...any) -> ()) -> RBXScriptConnection,
	Wait: (self: RBXScriptSignal) -> ...any,
}
export type Color3 = {
	R: number,
	G: number,
	B: number,
	Lerp: (self: Color3, goal: Color3, alpha: number) -> Color3,
	ToHex: (self: Color3) -> string,
}
-- Vector2 / Vector3 / CFrame / UDim2 carry their operators as metatable types (the standard Luau "class" pattern, so
-- both solvers accept `a - b`, `v * 2`, `cf * cf`, `cf * v`). Only the types matter: specs never do engine math.
local V2 = {}
V2.__index = V2
type V2Data = { X: number, Y: number, Magnitude: number, Unit: any }
export type Vector2 = typeof(setmetatable({} :: V2Data, V2))
function V2.__add(a: Vector2, _b: Vector2): Vector2
	return a
end
function V2.__sub(a: Vector2, _b: Vector2): Vector2
	return a
end
function V2.__mul(a: Vector2, _b: Vector2 | number): Vector2
	return a
end
function V2.__div(a: Vector2, _b: Vector2 | number): Vector2
	return a
end
function V2.__unm(a: Vector2): Vector2
	return a
end
function V2.Lerp(self: Vector2, _goal: Vector2, _alpha: number): Vector2
	return self
end
function V2.Dot(_self: Vector2, _other: Vector2): number
	return 0
end

local V3 = {}
V3.__index = V3
type V3Data = { X: number, Y: number, Z: number, Magnitude: number, Unit: any }
export type Vector3 = typeof(setmetatable({} :: V3Data, V3))
function V3.__add(a: Vector3, _b: Vector3): Vector3
	return a
end
function V3.__sub(a: Vector3, _b: Vector3): Vector3
	return a
end
function V3.__mul(a: Vector3, _b: Vector3 | number): Vector3
	return a
end
function V3.__div(a: Vector3, _b: Vector3 | number): Vector3
	return a
end
function V3.__unm(a: Vector3): Vector3
	return a
end
function V3.Lerp(self: Vector3, _goal: Vector3, _alpha: number): Vector3
	return self
end
function V3.Dot(_self: Vector3, _other: Vector3): number
	return 0
end
function V3.Cross(self: Vector3, _other: Vector3): Vector3
	return self
end

local CF = {}
CF.__index = CF
type CFData = {
	Position: Vector3,
	X: number,
	Y: number,
	Z: number,
	LookVector: Vector3,
	RightVector: Vector3,
	UpVector: Vector3,
	Rotation: any,
}
export type CFrame = typeof(setmetatable({} :: CFData, CF))
CF.__mul = (function(a: any, _b: any): any
	return a
end :: any) :: ((CFrame, CFrame) -> CFrame) & ((CFrame, Vector3) -> Vector3)
function CF.__add(a: CFrame, _b: Vector3): CFrame
	return a
end
function CF.__sub(a: CFrame, _b: Vector3): CFrame
	return a
end
function CF.Inverse(self: CFrame): CFrame
	return self
end
function CF.Lerp(self: CFrame, _goal: CFrame, _alpha: number): CFrame
	return self
end
function CF.ToWorldSpace(self: CFrame, _cf: CFrame): CFrame
	return self
end
function CF.ToObjectSpace(self: CFrame, _cf: CFrame): CFrame
	return self
end
function CF.PointToWorldSpace(_self: CFrame, v: Vector3): Vector3
	return v
end
function CF.PointToObjectSpace(_self: CFrame, v: Vector3): Vector3
	return v
end

export type UDim = { Scale: number, Offset: number }
local U2 = {}
U2.__index = U2
type U2Data = { X: UDim, Y: UDim, Width: UDim, Height: UDim }
export type UDim2 = typeof(setmetatable({} :: U2Data, U2))
function U2.__add(a: UDim2, _b: UDim2): UDim2
	return a
end
function U2.__sub(a: UDim2, _b: UDim2): UDim2
	return a
end
function U2.Lerp(self: UDim2, _goal: UDim2, _alpha: number): UDim2
	return self
end
export type Font = { Family: string, Weight: EnumItem }
export type TweenInfo = { Time: number, RepeatCount: number, Reverses: boolean, DelayTime: number }
export type ColorSequenceKeypoint = { Time: number, Value: Color3 }
export type ColorSequence = { Keypoints: { ColorSequenceKeypoint } }
export type NumberSequenceKeypoint = { Time: number, Value: number }
export type NumberRange = { Min: number, Max: number }
export type NumberSequence = { Keypoints: { NumberSequenceKeypoint } }
export type Rect = { Min: Vector2, Max: Vector2, Width: number, Height: number }

-- Instances ----------------------------------------------------------------------------------------------------------
export type Instance = {
	Name: string,
	ClassName: string,
	Parent: Instance?,
	FindFirstChild: (self: Instance, name: string, recursive: boolean?) -> Instance?,
	FindFirstChildOfClass: (self: Instance, className: string) -> Instance?,
	FindFirstChildWhichIsA: (self: Instance, className: string, recursive: boolean?) -> Instance?,
	FindFirstAncestorOfClass: (self: Instance, className: string) -> Instance?,
	FindFirstAncestorWhichIsA: (self: Instance, className: string) -> Instance?,
	WaitForChild: ((self: Instance, name: string) -> Instance) & ((self: Instance, name: string, timeout: number) -> Instance?),
	GetChildren: (self: Instance) -> { Instance },
	GetDescendants: (self: Instance) -> { Instance },
	IsA: (self: Instance, className: string) -> boolean,
	IsDescendantOf: (self: Instance, ancestor: Instance) -> boolean,
	GetFullName: (self: Instance) -> string,
	GetAttribute: (self: Instance, name: string) -> any,
	SetAttribute: (self: Instance, name: string, value: any) -> (),
	GetAttributes: (self: Instance) -> { [string]: any },
	GetAttributeChangedSignal: (self: Instance, name: string) -> RBXScriptSignal,
	GetPropertyChangedSignal: (self: Instance, property: string) -> RBXScriptSignal,
	HasTag: (self: Instance, tag: string) -> boolean,
	AddTag: (self: Instance, tag: string) -> (),
	RemoveTag: (self: Instance, tag: string) -> (),
	GetTags: (self: Instance) -> { string },
	Clone: (self: Instance) -> Instance,
	Destroy: (self: Instance) -> (),
	ClearAllChildren: (self: Instance) -> (),
	ChildAdded: RBXScriptSignal,
	DescendantAdded: RBXScriptSignal,
	Destroying: RBXScriptSignal,
	AttributeChanged: RBXScriptSignal,
	Changed: RBXScriptSignal,
}
export type Folder = Instance
export type Configuration = Instance
export type ModuleScript = Instance
export type BindableEvent = Instance & { Event: RBXScriptSignal, Fire: (self: BindableEvent, ...any) -> () }
export type PVInstance = Instance & {
	GetPivot: (self: PVInstance) -> CFrame,
	PivotTo: (self: PVInstance, target: CFrame) -> (),
}
export type Model = PVInstance & {
	PrimaryPart: BasePart?,
	WorldPivot: CFrame,
	GetBoundingBox: (self: Model) -> (CFrame, Vector3),
}
export type BasePart = PVInstance & {
	Position: Vector3,
	Orientation: Vector3,
	Size: Vector3,
	CFrame: CFrame,
	Anchored: boolean,
	CanCollide: boolean,
	CanTouch: boolean,
	CanQuery: boolean,
	Transparency: number,
	Color: Color3,
	Material: EnumItem,
	Touched: RBXScriptSignal,
	TouchEnded: RBXScriptSignal,
	Massless: boolean,
	AssemblyLinearVelocity: Vector3,
	AssemblyAngularVelocity: Vector3,
	CollisionGroup: string,
	CustomPhysicalProperties: PhysicalProperties?,
	SetNetworkOwner: (self: BasePart, owner: Player?) -> (),
	SetNetworkOwnershipAuto: (self: BasePart) -> (),
}
export type PhysicalProperties = { Density: number, Friction: number, Elasticity: number }
export type Attachment = Instance & { Position: Vector3, WorldPosition: Vector3, CFrame: CFrame, WorldCFrame: CFrame }
export type BallSocketConstraint = Instance & {
	Attachment0: Attachment?,
	Attachment1: Attachment?,
	Enabled: boolean,
	LimitsEnabled: boolean,
	UpperAngle: number,
	TwistLimitsEnabled: boolean,
	TwistLowerAngle: number,
	TwistUpperAngle: number,
	MaxFrictionTorque: number,
}
export type Highlight = Instance & {
	Adornee: Instance?,
	Enabled: boolean,
	FillColor: Color3,
	OutlineColor: Color3,
	FillTransparency: number,
	OutlineTransparency: number,
	DepthMode: EnumItem,
}
export type PhysicsService = Instance & {
	RegisterCollisionGroup: (self: PhysicsService, name: string) -> (),
	CollisionGroupSetCollidable: (self: PhysicsService, a: string, b: string, collidable: boolean) -> (),
}
export type Humanoid = Instance & {
	WalkSpeed: number,
	JumpPower: number,
	JumpHeight: number,
	UseJumpPower: boolean,
	Health: number,
	MaxHealth: number,
	Sit: boolean,
	SeatPart: BasePart?,
	RootPart: BasePart?,
	DisplayName: string,
	Died: RBXScriptSignal,
	StateChanged: RBXScriptSignal,
	Seated: RBXScriptSignal,
	SetStateEnabled: (self: Humanoid, state: EnumItem, enabled: boolean) -> (),
	GetStateEnabled: (self: Humanoid, state: EnumItem) -> boolean,
	ChangeState: (self: Humanoid, state: EnumItem) -> (),
	GetState: (self: Humanoid) -> EnumItem,
}
export type Seat = BasePart & {
	Occupant: Humanoid?,
	Disabled: boolean,
	Sit: (self: Seat, humanoid: Humanoid) -> (),
}
export type ProximityPrompt = Instance & {
	Enabled: boolean,
	ActionText: string,
	ObjectText: string,
	HoldDuration: number,
	MaxActivationDistance: number,
	RequiresLineOfSight: boolean,
	KeyboardKeyCode: EnumItem,
	GamepadKeyCode: EnumItem,
	Triggered: RBXScriptSignal,
	TriggerEnded: RBXScriptSignal,
	PromptShown: RBXScriptSignal,
	PromptHidden: RBXScriptSignal,
}
export type Camera = Instance & {
	ViewportSize: Vector2,
	CameraType: EnumItem,
	CameraSubject: Instance?,
	FieldOfView: number,
	CFrame: CFrame,
	Focus: CFrame,
}
export type Sound = Instance & {
	SoundId: string,
	Volume: number,
	PlaybackSpeed: number,
	IsPlaying: boolean,
	Play: (self: Sound) -> (),
	Stop: (self: Sound) -> (),
}
export type SoundGroup = Instance & { Volume: number }
export type Player = Instance & {
	UserId: number,
	DisplayName: string,
	Character: Model?,
	CharacterAdded: RBXScriptSignal,
	CharacterRemoving: RBXScriptSignal,
	Kick: (self: Player, message: string?) -> (),
	GetJoinData: (self: Player) -> { [string]: any },
}
export type PlayerGui = Instance
export type RemoteEvent = Instance & {
	OnServerEvent: RBXScriptSignal,
	OnClientEvent: RBXScriptSignal,
	FireClient: (self: RemoteEvent, player: Player, ...any) -> (),
	FireAllClients: (self: RemoteEvent, ...any) -> (),
	FireServer: (self: RemoteEvent, ...any) -> (),
}
export type UnreliableRemoteEvent = Instance & {
	OnServerEvent: RBXScriptSignal,
	OnClientEvent: RBXScriptSignal,
	FireClient: (self: UnreliableRemoteEvent, player: Player, ...any) -> (),
	FireAllClients: (self: UnreliableRemoteEvent, ...any) -> (),
	FireServer: (self: UnreliableRemoteEvent, ...any) -> (),
}
export type RemoteFunction = Instance & {
	OnServerInvoke: (player: Player, ...any) -> ...any,
	InvokeServer: (self: RemoteFunction, ...any) -> ...any,
}
export type TeleportOptions = Instance & {
	ReservedServerId: string,
	SetTeleportData: (self: TeleportOptions, data: any) -> (),
}
export type Tween = Instance & {
	Completed: RBXScriptSignal,
	PlaybackState: EnumItem,
	Play: (self: Tween) -> (),
	Pause: (self: Tween) -> (),
	Cancel: (self: Tween) -> (),
}
export type InputObject = Instance & { KeyCode: EnumItem, UserInputType: EnumItem, UserInputState: EnumItem, Position: Vector3 }

-- GUI
export type GuiObject = Instance & {
	Visible: boolean,
	Active: boolean,
	Selectable: boolean,
	AbsolutePosition: Vector2,
	AbsoluteSize: Vector2,
	Position: UDim2,
	Size: UDim2,
	AnchorPoint: Vector2,
	Rotation: number,
	BackgroundColor3: Color3,
	BackgroundTransparency: number,
	LayoutOrder: number,
	ZIndex: number,
	MouseEnter: RBXScriptSignal,
	MouseLeave: RBXScriptSignal,
	SelectionGained: RBXScriptSignal,
	SelectionLost: RBXScriptSignal,
	InputBegan: RBXScriptSignal,
	InputEnded: RBXScriptSignal,
}
export type GuiButton = GuiObject & {
	AutoButtonColor: boolean,
	Activated: RBXScriptSignal,
	MouseButton1Down: RBXScriptSignal,
	MouseButton1Up: RBXScriptSignal,
}
export type TextLabel = GuiObject & { Text: string, TextColor3: Color3, TextTransparency: number }
export type TextButton = GuiButton & { Text: string, TextColor3: Color3, TextTransparency: number }
export type ImageLabel = GuiObject & { Image: string, ImageColor3: Color3, ImageTransparency: number }
export type ImageButton = GuiButton & { Image: string, ImageColor3: Color3, ImageTransparency: number }
export type Frame = GuiObject
export type LayerCollector = Instance & { Enabled: boolean }
export type ScreenGui = LayerCollector & {
	DisplayOrder: number,
	ResetOnSpawn: boolean,
	AbsoluteSize: Vector2,
	AbsolutePosition: Vector2,
	ScreenInsets: EnumItem,
}
export type UIScale = Instance & { Scale: number }
export type UIGradient = Instance & { Enabled: boolean }
export type UIStroke = Instance & { Color: Color3, Thickness: number, Transparency: number }
export type UIListLayout = Instance
export type BlurEffect = Instance & { Size: number, Enabled: boolean }
export type ColorCorrectionEffect = Instance & { Brightness: number, Saturation: number, Contrast: number, Enabled: boolean }

-- Services
export type DataStore = Instance & {
	GetAsync: (self: DataStore, key: string) -> any,
	SetAsync: (self: DataStore, key: string, value: any) -> any,
	UpdateAsync: (self: DataStore, key: string, transform: (old: any) -> any) -> any,
}
export type Players = Instance & {
	LocalPlayer: Player,
	PlayerAdded: RBXScriptSignal,
	PlayerRemoving: RBXScriptSignal,
	GetPlayers: (self: Players) -> { Player },
	GetPlayerByUserId: (self: Players, userId: number) -> Player?,
	GetPlayerFromCharacter: (self: Players, character: Instance?) -> Player?,
}
export type RunService = Instance & {
	IsStudio: (self: RunService) -> boolean,
	IsServer: (self: RunService) -> boolean,
	IsClient: (self: RunService) -> boolean,
	Heartbeat: RBXScriptSignal,
	RenderStepped: RBXScriptSignal,
}
export type MarketplaceService = Instance & {
	ProcessReceipt: (receiptInfo: { [string]: any }) -> EnumItem,
	PromptProductPurchase: (self: MarketplaceService, player: Player, productId: number) -> (),
	PromptGamePassPurchase: (self: MarketplaceService, player: Player, gamePassId: number) -> (),
	UserOwnsGamePassAsync: (self: MarketplaceService, userId: number, gamePassId: number) -> boolean,
	GetPassOwnershipAsync: (self: MarketplaceService, player: Player, gamePassId: number) -> { [string]: any },
	GetProductInfoAsync: (self: MarketplaceService, assetId: number, infoType: EnumItem?) -> { [string]: any },
	PromptGamePassPurchaseFinished: RBXScriptSignal,
	PromptProductPurchaseFinished: RBXScriptSignal,
}
export type DataStoreService = Instance & { GetDataStore: (self: DataStoreService, name: string, scope: string?) -> DataStore }
export type MessagingService = Instance & {
	PublishAsync: (self: MessagingService, topic: string, message: any) -> (),
	SubscribeAsync: (self: MessagingService, topic: string, callback: (message: { Data: any, Sent: number }) -> ()) -> RBXScriptConnection,
}
export type RobloxAnalyticsService = Instance & {
	-- customFields: { [CustomField01|02|03]: string } (Enum.AnalyticsCustomFieldKeys.*.Name keys), API dump 0.745
	LogOnboardingFunnelStepEvent: (self: RobloxAnalyticsService, player: Player, step: number, stepName: string?, customFields: { [string]: string }?) -> (),
	LogFunnelStepEvent: (self: RobloxAnalyticsService, player: Player, funnelName: string, funnelSessionId: string?, step: number, stepName: string?, customFields: { [string]: string }?) -> (),
	LogEconomyEvent: (self: RobloxAnalyticsService, player: Player, flowType: EnumItem, currencyType: string, amount: number, endingBalance: number, transactionType: string, itemSku: string?, customFields: { [string]: string }?) -> (),
	LogCustomEvent: (self: RobloxAnalyticsService, player: Player, eventName: string, value: number?, customFields: { [string]: string }?) -> (),
}
export type TeleportService = Instance & {
	TeleportAsync: (self: TeleportService, placeId: number, players: { Player }, options: TeleportOptions?) -> any,
	TeleportInitFailed: RBXScriptSignal,
}
export type PolicyService = Instance & { GetPolicyInfoForPlayerAsync: (self: PolicyService, player: Player) -> { [string]: any } }
export type HttpService = Instance & { GenerateGUID: (self: HttpService, wrapInCurlyBraces: boolean?) -> string }
export type TweenService = Instance & {
	Create: (self: TweenService, instance: Instance, info: TweenInfo, goals: { [string]: any }) -> Tween,
	GetValue: (self: TweenService, alpha: number, style: EnumItem, direction: EnumItem) -> number,
}
export type UserInputService = Instance & {
	PreferredInput: EnumItem,
	TouchEnabled: boolean,
	KeyboardEnabled: boolean,
	MouseEnabled: boolean,
	GamepadEnabled: boolean,
	InputBegan: RBXScriptSignal,
	InputEnded: RBXScriptSignal,
	InputChanged: RBXScriptSignal,
}
export type GuiService = Instance & {
	SelectedObject: GuiObject?,
	ReducedMotionEnabled: boolean,
	TouchControlsEnabled: boolean,
	TopbarInset: Rect,
}
export type CollectionService = Instance & {
	GetTagged: (self: CollectionService, tag: string) -> { Instance },
	HasTag: (self: CollectionService, instance: Instance, tag: string) -> boolean,
	AddTag: (self: CollectionService, instance: Instance, tag: string) -> (),
	RemoveTag: (self: CollectionService, instance: Instance, tag: string) -> (),
	GetTags: (self: CollectionService, instance: Instance) -> { string },
	GetInstanceAddedSignal: (self: CollectionService, tag: string) -> RBXScriptSignal,
	GetInstanceRemovedSignal: (self: CollectionService, tag: string) -> RBXScriptSignal,
}
export type StarterGui = Instance & {
	ShowDevelopmentGui: boolean,
	SetCoreGuiEnabled: (self: StarterGui, coreGuiType: EnumItem, enabled: boolean) -> (),
}
export type Lighting = Instance & {
	Ambient: Color3,
	OutdoorAmbient: Color3,
	Brightness: number,
	ClockTime: number,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	GlobalShadows: boolean,
}
export type ContextActionService = Instance & {
	BindActionAtPriority: (self: ContextActionService, name: string, fn: (actionName: string, state: EnumItem, input: InputObject) -> EnumItem?, createTouchButton: boolean, priority: number, ...EnumItem) -> (),
	UnbindAction: (self: ContextActionService, name: string) -> (),
}
export type SoundService = Instance & { PlayLocalSound: (self: SoundService, sound: Sound) -> () }
-- Experience configs + experiments (server-only). Verified 2026-11-02 against
-- create.roblox.com/docs/reference/engine/classes/ConfigService.md: GetConfigForPlayerAsync applies experiments,
-- GetConfigAsync does not; both yield and throw if no config was ever loaded; GetValue returns nil for a missing key.
export type ConfigSnapshot = Instance & { GetValue: (self: ConfigSnapshot, key: string) -> any }
export type ConfigService = Instance & {
	GetConfigAsync: (self: ConfigService) -> ConfigSnapshot,
	GetConfigForPlayerAsync: (self: ConfigService, player: Player) -> ConfigSnapshot,
}
export type RaycastResult = { Instance: BasePart, Position: Vector3, Normal: Vector3, Distance: number }
export type RaycastParams = { FilterType: EnumItem, FilterDescendantsInstances: { Instance } }
export type Workspace = Instance & {
	CurrentCamera: Camera?,
	Gravity: number,
	GetServerTimeNow: (self: Workspace) -> number,
	Raycast: (self: Workspace, origin: Vector3, direction: Vector3, params: RaycastParams?) -> RaycastResult?,
}

-- game:GetService("X") is rewritten to _RBX.services.X by kit/tools/check.py (a plain record type checks much
-- faster than a 21-way overload). Add a service here when kit code starts using it.
export type Services = {
	Players: Players,
	RunService: RunService,
	MarketplaceService: MarketplaceService,
	DataStoreService: DataStoreService,
	MessagingService: MessagingService,
	AnalyticsService: RobloxAnalyticsService,
	TeleportService: TeleportService,
	PolicyService: PolicyService,
	HttpService: HttpService,
	TweenService: TweenService,
	UserInputService: UserInputService,
	GuiService: GuiService,
	ContextActionService: ContextActionService,
	SoundService: SoundService,
	CollectionService: CollectionService,
	ConfigService: ConfigService,
	Workspace: Workspace,
	ReplicatedStorage: Instance,
	ServerScriptService: Instance,
	ServerStorage: Instance,
	StarterGui: StarterGui,
	StarterPlayer: Instance,
	Lighting: Lighting,
	PhysicsService: PhysicsService,
}

export type DataModel = Instance & {
	JobId: string,
	PlaceId: number,
	CreatorId: number,
	PrivateServerId: string,
	PrivateServerOwnerId: number,
	Loaded: RBXScriptSignal,
	IsLoaded: (self: DataModel) -> boolean,
	GetService: (self: any, name: string) -> Instance,
	BindToClose: (self: DataModel, fn: () -> ()) -> (),
}

-- Globals ----------------------------------------------------------------------------------------------------------------
type TaskLib = {
	spawn: <A...>(fn: ((A...) -> ...any) | thread, A...) -> thread,
	defer: <A...>(fn: ((A...) -> ...any) | thread, A...) -> thread,
	delay: <A...>(seconds: number?, fn: ((A...) -> ...any) | thread, A...) -> thread,
	wait: (seconds: number?) -> number,
	cancel: (thread: thread) -> (),
}

local game_ = Engine.game :: DataModel
local workspace_ = Engine.service("Workspace") :: Workspace
local task_ = Engine.task :: TaskLib
local warn_ = Engine.warn :: (...any) -> ()
local tick_ = Engine.tick :: () -> number
-- Instance.new returns `any`: the engine types it per class name (60+ overloads), and edit-time builders set
-- class-specific properties on what it returns. Runtime kit code never calls it (Studio-first; audit_game enforces it).
local Instance_ = Engine.Instance :: { new: (className: string, parent: Instance?) -> any }
local Color3_ = Engine.Color3 :: {
		new: (r: number?, g: number?, b: number?) -> Color3,
		fromRGB: (r: number, g: number, b: number) -> Color3,
		fromHex: (hex: string) -> Color3,
	}
local Vector2_ = Engine.Vector2 :: { new: (x: number?, y: number?) -> Vector2, zero: Vector2, one: Vector2 }
local Vector3_ = Engine.Vector3 :: {
		new: (x: number?, y: number?, z: number?) -> Vector3,
		zero: Vector3,
		one: Vector3,
		xAxis: Vector3,
		yAxis: Vector3,
		zAxis: Vector3,
	}
local Rect_ = Engine.Rect :: { new: (x0: number?, y0: number?, x1: number?, y1: number?) -> Rect }
local UDim_ = Engine.UDim :: { new: (scale: number?, offset: number?) -> UDim }
local UDim2_ = Engine.UDim2 :: {
		new: (xScale: number?, xOffset: number?, yScale: number?, yOffset: number?) -> UDim2,
		fromScale: (x: number, y: number) -> UDim2,
		fromOffset: (x: number, y: number) -> UDim2,
	}
local CFrame_ = Engine.CFrame :: {
		new: ((x: number?, y: number?, z: number?) -> CFrame) & ((position: Vector3, lookAt: Vector3?) -> CFrame),
		lookAt: (at: Vector3, target: Vector3, up: Vector3?) -> CFrame,
		Angles: (rx: number, ry: number, rz: number) -> CFrame,
		fromEulerAnglesXYZ: (rx: number, ry: number, rz: number) -> CFrame,
		fromOrientation: (rx: number, ry: number, rz: number) -> CFrame,
		identity: CFrame,
	}
local TweenInfo_ = Engine.TweenInfo :: {
		new: (
			time: number?,
			style: EnumItem?,
			direction: EnumItem?,
			repeatCount: number?,
			reverses: boolean?,
			delayTime: number?
		) -> TweenInfo,
	}
local Font_ = Engine.Font :: { new: (family: string, weight: EnumItem?) -> Font }
local Random_ = Engine.Random :: {
		new: (seed: number?) -> {
			NextNumber: (self: any, min: number?, max: number?) -> number,
			NextInteger: (self: any, min: number, max: number) -> number,
		},
	}
local ColorSequence_ = Engine.ColorSequence :: { new: (keypoints: { ColorSequenceKeypoint } | Color3, last: Color3?) -> ColorSequence }
local ColorSequenceKeypoint_ = Engine.ColorSequenceKeypoint :: { new: (time: number, color: Color3) -> ColorSequenceKeypoint }
local NumberRange_ = Engine.NumberRange :: { new: (min: number, max: number?) -> NumberRange }
local NumberSequence_ = Engine.NumberSequence :: { new: (keypoints: { NumberSequenceKeypoint } | number, last: number?) -> NumberSequence }
local NumberSequenceKeypoint_ = Engine.NumberSequenceKeypoint :: { new: (time: number, value: number) -> NumberSequenceKeypoint }
local DateTime_ = Engine.DateTime :: { now: () -> { UnixTimestamp: number, UnixTimestampMillis: number } }
local os_ = Engine.os :: typeof(os)
local typeof_ = Engine.typeof :: (value: any) -> string
local services_: Services = {
	Players = Engine.service("Players"),
	RunService = Engine.service("RunService"),
	MarketplaceService = Engine.service("MarketplaceService"),
	DataStoreService = Engine.service("DataStoreService"),
	MessagingService = Engine.service("MessagingService"),
	AnalyticsService = Engine.service("AnalyticsService"),
	TeleportService = Engine.service("TeleportService"),
	PolicyService = Engine.service("PolicyService"),
	HttpService = Engine.service("HttpService"),
	TweenService = Engine.service("TweenService"),
	UserInputService = Engine.service("UserInputService"),
	GuiService = Engine.service("GuiService"),
	ContextActionService = Engine.service("ContextActionService"),
	SoundService = Engine.service("SoundService"),
	CollectionService = Engine.service("CollectionService"),
	PhysicsService = Engine.service("PhysicsService"),
	ConfigService = Engine.service("ConfigService"),
	Workspace = Engine.service("Workspace"),
	ReplicatedStorage = Engine.service("ReplicatedStorage"),
	ServerScriptService = Engine.service("ServerScriptService"),
	ServerStorage = Engine.service("ServerStorage"),
	StarterGui = Engine.service("StarterGui"),
	StarterPlayer = Engine.service("StarterPlayer"),
	Lighting = Engine.service("Lighting"),
}
local scriptAt_ = Engine.scriptAt :: (path: string) -> any
local PhysicalProperties_ = {
	new = function(density: number, friction: number, elasticity: number, frictionWeight: number?, elasticityWeight: number?): PhysicalProperties
		return { Density = density, Friction = friction, Elasticity = elasticity }
	end,
}
local Engine_ = Engine
-- The prelude calls this with every bound global so files that don't use one get no LocalUnused lint.
local function use_(...: any) end

return {
	game = game_,
	workspace = workspace_,
	task = task_,
	warn = warn_,
	tick = tick_,
	Instance = Instance_,
	Color3 = Color3_,
	Vector2 = Vector2_,
	Vector3 = Vector3_,
	UDim = UDim_,
	UDim2 = UDim2_,
	Rect = Rect_,
	CFrame = CFrame_,
	TweenInfo = TweenInfo_,
	Font = Font_,
	PhysicalProperties = PhysicalProperties_,
	RaycastParams = { new = function(): RaycastParams return { FilterType = nil :: any, FilterDescendantsInstances = {} } end },
	Random = Random_,
	DateTime = DateTime_,
	ColorSequence = ColorSequence_,
	ColorSequenceKeypoint = ColorSequenceKeypoint_,
	NumberSequence = NumberSequence_,
	NumberRange = NumberRange_,
	NumberSequenceKeypoint = NumberSequenceKeypoint_,
	os = os_,
	typeof = typeof_,
	scriptAt = scriptAt_,
	services = services_,
	Engine = Engine_,
	use = use_,
}
