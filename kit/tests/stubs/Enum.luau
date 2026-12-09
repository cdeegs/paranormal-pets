--!strict
-- tests/stubs/Enum: the Roblox Enum items the kit uses, as typed values (standalone analysis + specs only; Studio has
-- the real Enum). Add an item here when kit code starts using a new one. The check tool binds `local Enum = require(...)`
-- so `Enum.EasingStyle` works both as a type and as a value.
export type EnumItem = { Name: string, Value: number, EnumType: string }

export type ProductPurchaseDecision = EnumItem
export type EasingStyle = EnumItem
export type EasingDirection = EnumItem
export type FontWeight = EnumItem
export type KeyCode = EnumItem
export type UserInputState = EnumItem
export type UserInputType = EnumItem
export type ContextActionResult = EnumItem
export type ContextActionPriority = EnumItem
export type PreferredInput = EnumItem
export type InfoType = EnumItem
export type AnalyticsEconomyFlowType = EnumItem
export type SortDirection = EnumItem
export type ScreenInsets = EnumItem
export type TextXAlignment = EnumItem
export type TextYAlignment = EnumItem
export type ScaleType = EnumItem
export type HorizontalAlignment = EnumItem
export type VerticalAlignment = EnumItem
export type FillDirection = EnumItem
export type SortOrder = EnumItem
export type LineJoinMode = EnumItem
export type ZIndexBehavior = EnumItem
export type TextTruncate = EnumItem
export type SafeAreaCompatibility = EnumItem
export type ApplyStrokeMode = EnumItem
export type AutomaticSize = EnumItem
export type ScrollingDirection = EnumItem
export type Material = EnumItem
export type SurfaceType = EnumItem
export type NormalId = EnumItem
export type SurfaceGuiSizingMode = EnumItem
export type ModelStreamingMode = EnumItem
export type PartType = EnumItem
export type HighlightDepthMode = EnumItem
export type RaycastFilterType = EnumItem
export type CameraType = EnumItem
export type HumanoidStateType = EnumItem
export type HumanoidRigType = EnumItem
export type PlaybackState = EnumItem
export type CoreGuiType = EnumItem
export type BorderMode = EnumItem
export type ResamplerMode = EnumItem
export type ElasticBehavior = EnumItem
export type ScrollBarInset = EnumItem
export type StartCorner = EnumItem
export type AspectType = EnumItem
export type DominantAxis = EnumItem

local function items(enumType: string, names: { string }): { [string]: EnumItem }
	local out: { [string]: EnumItem } = {}
	for i, name in names do
		out[name] = { Name = name, Value = i - 1, EnumType = enumType }
	end
	return out
end

local P = items("ProductPurchaseDecision", { "NotProcessedYet", "PurchaseGranted" })
local ES = items("EasingStyle", { "Linear", "Sine", "Back", "Quad", "Quart", "Quint", "Bounce", "Elastic", "Exponential", "Circular", "Cubic" })
local ED = items("EasingDirection", { "In", "Out", "InOut" })
local FW = items("FontWeight", { "Thin", "ExtraLight", "Light", "Regular", "Medium", "SemiBold", "Bold", "ExtraBold", "Heavy" })
local KC = items("KeyCode", { "Unknown", "ButtonA", "ButtonB", "ButtonX", "ButtonY", "ButtonL1", "ButtonR1", "Escape", "Return", "E", "F", "Q", "R", "W", "A", "S", "D", "G", "Up", "Down", "Left", "Right", "Space", "Tab", "LeftShift", "ButtonStart", "ButtonSelect", "ButtonL2", "ButtonR2", "DPadUp", "DPadDown", "DPadLeft", "DPadRight", "Thumbstick1" })
local UIS = items("UserInputState", { "Begin", "Change", "End", "Cancel", "None" })
local UIT = items("UserInputType", { "MouseButton1", "MouseButton2", "MouseMovement", "Touch", "Keyboard", "Gamepad1", "None" })
local CAR = items("ContextActionResult", { "Pass", "Sink" })
local CAP = items("ContextActionPriority", { "Low", "Medium", "Default", "High" })
local PI = items("PreferredInput", { "KeyboardAndMouse", "Gamepad", "Touch" })
local IT = items("InfoType", { "Asset", "Product", "GamePass", "Subscription", "Bundle" })
local AEF = items("AnalyticsEconomyFlowType", { "Sink", "Source" })
local SD = items("SortDirection", { "Ascending", "Descending" })
local SI = items("ScreenInsets", { "None", "DeviceSafeInsets", "CoreUISafeInsets", "TopbarSafeInsets" })
local E_TextXAlignment = items("TextXAlignment", { "Left", "Center", "Right" })
local E_TextYAlignment = items("TextYAlignment", { "Top", "Center", "Bottom" })
local E_ScaleType = items("ScaleType", { "Stretch", "Slice", "Tile", "Fit", "Crop" })
local E_HorizontalAlignment = items("HorizontalAlignment", { "Center", "Left", "Right" })
local E_VerticalAlignment = items("VerticalAlignment", { "Center", "Top", "Bottom" })
local E_FillDirection = items("FillDirection", { "Horizontal", "Vertical" })
local E_SortOrder = items("SortOrder", { "Name", "Custom", "LayoutOrder" })
local E_LineJoinMode = items("LineJoinMode", { "Round", "Bevel", "Miter" })
local E_ZIndexBehavior = items("ZIndexBehavior", { "Global", "Sibling" })
local E_TextTruncate = items("TextTruncate", { "None", "AtEnd", "SplitWord" })
local E_SafeAreaCompatibility = items("SafeAreaCompatibility", { "None", "FullscreenExtension" })
local E_ApplyStrokeMode = items("ApplyStrokeMode", { "Contextual", "Border" })
local E_AutomaticSize = items("AutomaticSize", { "None", "X", "Y", "XY" })
local E_ScrollingDirection = items("ScrollingDirection", { "X", "Y", "XY" })
CAP.Low.Value, CAP.Medium.Value, CAP.Default.Value, CAP.High.Value = 1000, 2000, 2000, 3000
-- Enums added for TableKit, the edit-time builders and generated UI builders (one map each: any item name works).
local E_Material = items("Material", { "Plastic", "SmoothPlastic", "Neon", "Wood", "WoodPlanks", "Marble", "Slate", "Concrete", "Granite", "Brick", "Pebble", "Cobblestone", "Metal", "DiamondPlate", "Foil", "Fabric", "Sand", "Grass", "Ice", "Glass", "ForceField" })
local E_SurfaceType = items("SurfaceType", { "Smooth", "Glue", "Weld", "Studs", "Inlet", "Universal", "Hinge", "Motor", "SteppingMotor", "SmoothNoOutlines" })
local E_NormalId = items("NormalId", { "Right", "Top", "Back", "Left", "Bottom", "Front" })
local E_SurfaceGuiSizingMode = items("SurfaceGuiSizingMode", { "FixedSize", "PixelsPerStud" })
local E_ModelStreamingMode = items("ModelStreamingMode", { "Default", "Atomic", "Persistent", "PersistentPerPlayer", "Nonatomic" })
local E_HighlightDepthMode = items("HighlightDepthMode", { "AlwaysOnTop", "Occluded" })
local E_RaycastFilterType = items("RaycastFilterType", { "Exclude", "Include" })
local E_PartType = items("PartType", { "Ball", "Block", "Cylinder", "Wedge", "CornerWedge" })
local E_CameraType = items("CameraType", { "Fixed", "Attach", "Watch", "Track", "Follow", "Custom", "Scriptable", "Orbital" })
local E_HumanoidRigType = items("HumanoidRigType", { "R6", "R15" })
local E_HumanoidStateType = items("HumanoidStateType", { "FallingDown", "Running", "RunningNoPhysics", "Climbing", "StrafingNoPhysics", "Ragdoll", "GettingUp", "Jumping", "Landed", "Flying", "Freefall", "Seated", "PlatformStanding", "Dead", "Swimming", "Physics", "None" })
local E_PlaybackState = items("PlaybackState", { "Begin", "Delayed", "Playing", "Paused", "Completed", "Cancelled" })
local E_CoreGuiType = items("CoreGuiType", { "PlayerList", "Health", "Backpack", "Chat", "All", "EmotesMenu", "SelfView", "Captures" })
local E_BorderMode = items("BorderMode", { "Outline", "Middle", "Inset" })
local E_ResamplerMode = items("ResamplerMode", { "Default", "Pixelated" })
local E_ElasticBehavior = items("ElasticBehavior", { "WhenScrollable", "Always", "Never" })
local E_ScrollBarInset = items("ScrollBarInset", { "None", "ScrollBar", "Always" })
local E_StartCorner = items("StartCorner", { "TopLeft", "TopRight", "BottomLeft", "BottomRight" })
local E_AspectType = items("AspectType", { "FitWithinMaxSize", "ScaleWithParentSize" })
local E_DominantAxis = items("DominantAxis", { "Width", "Height" })

local Enum = {
	ProductPurchaseDecision = { NotProcessedYet = P.NotProcessedYet, PurchaseGranted = P.PurchaseGranted },
	EasingStyle = {
		Linear = ES.Linear, Sine = ES.Sine, Back = ES.Back, Quad = ES.Quad, Quart = ES.Quart, Quint = ES.Quint,
		Bounce = ES.Bounce, Elastic = ES.Elastic, Exponential = ES.Exponential, Circular = ES.Circular, Cubic = ES.Cubic,
	},
	EasingDirection = { In = ED.In, Out = ED.Out, InOut = ED.InOut },
	FontWeight = {
		Thin = FW.Thin, ExtraLight = FW.ExtraLight, Light = FW.Light, Regular = FW.Regular, Medium = FW.Medium,
		SemiBold = FW.SemiBold, Bold = FW.Bold, ExtraBold = FW.ExtraBold, Heavy = FW.Heavy,
	},
	KeyCode = KC,
	UserInputState = { Begin = UIS.Begin, Change = UIS.Change, End = UIS.End, Cancel = UIS.Cancel, None = UIS.None },
	UserInputType = {
		MouseButton1 = UIT.MouseButton1, MouseButton2 = UIT.MouseButton2, MouseMovement = UIT.MouseMovement,
		Touch = UIT.Touch, Keyboard = UIT.Keyboard, Gamepad1 = UIT.Gamepad1, None = UIT.None,
	},
	ContextActionResult = { Pass = CAR.Pass, Sink = CAR.Sink },
	ContextActionPriority = { Low = CAP.Low, Medium = CAP.Medium, Default = CAP.Default, High = CAP.High },
	PreferredInput = { KeyboardAndMouse = PI.KeyboardAndMouse, Gamepad = PI.Gamepad, Touch = PI.Touch },
	InfoType = { Asset = IT.Asset, Product = IT.Product, GamePass = IT.GamePass, Subscription = IT.Subscription, Bundle = IT.Bundle },
	AnalyticsEconomyFlowType = { Sink = AEF.Sink, Source = AEF.Source },
	SortDirection = { Ascending = SD.Ascending, Descending = SD.Descending },
	TextXAlignment = { Left = E_TextXAlignment.Left, Center = E_TextXAlignment.Center, Right = E_TextXAlignment.Right },
	TextYAlignment = { Top = E_TextYAlignment.Top, Center = E_TextYAlignment.Center, Bottom = E_TextYAlignment.Bottom },
	ScaleType = { Stretch = E_ScaleType.Stretch, Slice = E_ScaleType.Slice, Tile = E_ScaleType.Tile, Fit = E_ScaleType.Fit, Crop = E_ScaleType.Crop },
	HorizontalAlignment = { Center = E_HorizontalAlignment.Center, Left = E_HorizontalAlignment.Left, Right = E_HorizontalAlignment.Right },
	VerticalAlignment = { Center = E_VerticalAlignment.Center, Top = E_VerticalAlignment.Top, Bottom = E_VerticalAlignment.Bottom },
	FillDirection = { Horizontal = E_FillDirection.Horizontal, Vertical = E_FillDirection.Vertical },
	SortOrder = { Name = E_SortOrder.Name, Custom = E_SortOrder.Custom, LayoutOrder = E_SortOrder.LayoutOrder },
	LineJoinMode = { Round = E_LineJoinMode.Round, Bevel = E_LineJoinMode.Bevel, Miter = E_LineJoinMode.Miter },
	ZIndexBehavior = { Global = E_ZIndexBehavior.Global, Sibling = E_ZIndexBehavior.Sibling },
	TextTruncate = { None = E_TextTruncate.None, AtEnd = E_TextTruncate.AtEnd, SplitWord = E_TextTruncate.SplitWord },
	SafeAreaCompatibility = { None = E_SafeAreaCompatibility.None, FullscreenExtension = E_SafeAreaCompatibility.FullscreenExtension },
	ApplyStrokeMode = { Contextual = E_ApplyStrokeMode.Contextual, Border = E_ApplyStrokeMode.Border },
	AutomaticSize = { None = E_AutomaticSize.None, X = E_AutomaticSize.X, Y = E_AutomaticSize.Y, XY = E_AutomaticSize.XY },
	ScrollingDirection = { X = E_ScrollingDirection.X, Y = E_ScrollingDirection.Y, XY = E_ScrollingDirection.XY },
	Material = E_Material,
	SurfaceType = E_SurfaceType,
	NormalId = E_NormalId,
	SurfaceGuiSizingMode = E_SurfaceGuiSizingMode,
	ModelStreamingMode = E_ModelStreamingMode,
	PartType = E_PartType,
	HighlightDepthMode = E_HighlightDepthMode,
	RaycastFilterType = E_RaycastFilterType,
	CameraType = E_CameraType,
	HumanoidStateType = E_HumanoidStateType,
	HumanoidRigType = E_HumanoidRigType,
	PlaybackState = E_PlaybackState,
	CoreGuiType = E_CoreGuiType,
	BorderMode = E_BorderMode,
	ResamplerMode = E_ResamplerMode,
	ElasticBehavior = E_ElasticBehavior,
	ScrollBarInset = E_ScrollBarInset,
	StartCorner = E_StartCorner,
	AspectType = E_AspectType,
	DominantAxis = E_DominantAxis,
	ScreenInsets = { None = SI.None, DeviceSafeInsets = SI.DeviceSafeInsets, CoreUISafeInsets = SI.CoreUISafeInsets, TopbarSafeInsets = SI.TopbarSafeInsets },
}

return Enum
