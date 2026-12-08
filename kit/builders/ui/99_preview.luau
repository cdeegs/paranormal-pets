--!strict
-- kit/builders/ui/99_preview.luau: EDIT-mode screenshot helper for the authored UI. Set MODE, run with ONE
-- execute_luau call, screen_capture, then run again with MODE = "restore" BEFORE saving the place.
--   "show"      enable SHOW (plus the HUD when WITH_HUD) and disable every other kit ScreenGui
--   "phone"     set every AutoScale UIScale in StarterGui to the house formula for VIEWPORT on touch
--               (clamp(min(w/1280, h/720), 0.62, 1.25) x 0.85 on short screens for HUD clusters, never below the
--               44 px tap floor), so an edit-mode screenshot at that Device Emulator size matches play mode
--   "templates" build StarterGui.__TemplatePreview: every ReplicatedStorage.UITemplates child laid out on one screen
--   "restore"   Enabled back to each ScreenGui's KitEnabled attribute, every AutoScale back to 1, preview guis removed
local MODE = "show"
local SHOW = "Shop"
local WITH_HUD = false
local VIEWPORT = { 667, 375 }

local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local changed = 0

local function kitGuis(): { any }
	local out = {}
	for _, gui in StarterGui:GetChildren() do
		if gui:IsA("ScreenGui") and gui:GetAttribute("KitEnabled") ~= nil then
			table.insert(out, gui)
		end
	end
	return out
end

if MODE == "show" then
	StarterGui.ShowDevelopmentGui = true
	assert(StarterGui:FindFirstChild(SHOW) ~= nil, `[99_preview] StarterGui.{SHOW} does not exist (run its builder)`)
	for _, gui in kitGuis() do
		gui.Enabled = gui.Name == SHOW or (WITH_HUD and gui.Name == "HUD")
		changed += 1
	end
elseif MODE == "phone" then
	local w, h = VIEWPORT[1], VIEWPORT[2]
	local base = math.clamp(math.min(w / 1280, h / 720), 0.62, 1.25)
	for _, d in StarterGui:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "AutoScale" then
			local cluster = d.Parent :: any
			local gui = cluster and cluster:FindFirstAncestorOfClass("ScreenGui")
			local hud = cluster:GetAttribute("Hud")
			if hud == nil then
				hud = gui ~= nil and gui.Name == "HUD"
			end
			local s = base * ((cluster:GetAttribute("ScaleMult") :: number?) or 1)
			if hud and h < 500 then
				s *= 0.85
			end
			local touch = cluster:GetAttribute("TouchSize") :: number?
			if touch and touch > 0 then
				s = math.max(s, 44 / touch)
			end
			(d :: any).Scale = s
			changed += 1
		end
	end
elseif MODE == "templates" then
	StarterGui.ShowDevelopmentGui = true
	local old = StarterGui:FindFirstChild("__TemplatePreview")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "__TemplatePreview"
	gui:SetAttribute("KitPreview", true)
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 95
	local bg = Instance.new("ScrollingFrame")
	bg.Name = "Gallery"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromHex("4FD14A")
	bg.CanvasSize = UDim2.new()
	bg.AutomaticCanvasSize = Enum.AutomaticSize.Y
	bg.Parent = gui
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(820, 580)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.Parent = bg
	local templates = ReplicatedStorage:FindFirstChild("UITemplates")
	assert(templates ~= nil, "[99_preview] ReplicatedStorage.UITemplates is missing (run 20_templates)")
	for _, t in templates:GetChildren() do
		if t:IsA("GuiObject") then
			local cell = Instance.new("Frame")
			cell.Name = t.Name
			cell.BackgroundTransparency = 1
			cell.Parent = bg
			local copy = t:Clone() :: any
			copy.AnchorPoint = Vector2.new(0, 0)
			copy.Position = UDim2.fromOffset(0, 0)
			copy.Parent = cell
			changed += 1
		end
	end
	gui.Parent = StarterGui
elseif MODE == "restore" then
	for _, gui in kitGuis() do
		gui.Enabled = gui:GetAttribute("KitEnabled") == true
		changed += 1
	end
	for _, d in StarterGui:GetDescendants() do
		if d:IsA("UIScale") and d.Name == "AutoScale" then
			(d :: any).Scale = 1
		end
	end
	for _, gui in StarterGui:GetChildren() do
		if gui:GetAttribute("KitPreview") == true then
			gui:Destroy()
		end
	end
else
	error(`[99_preview] unknown MODE {MODE}`)
end

return `[99_preview] {MODE}: {changed} changed. Run MODE = "restore" before saving the place.`
