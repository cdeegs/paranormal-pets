--!strict
-- HudLayoutController: on phones and other small screens, keeps the HUD from piling up (v135 review F2/F3).
--   * Left rail: the Week chip, Book, Doghouse, Push Luck, Role, Invite and Settings buttons stack down the left edge
--     (below the top bar when the bar reaches that far), shrink to fit, and wrap into a second column before they reach
--     the thumbstick. Hidden buttons take no room.
--   * Right rail: the carry chip and the combo chip sit under the coin chip, clear of Sprint and Grab.
--   * Windows (the Pet Book, the Doghouse, Gifts, Friends, Settings) are fitted to the screen on every device, and while
--     one is open on a small screen the side buttons step off screen so nothing sits on top of it.
--   * The top bar is made bigger on touch screens (the kit's automatic scale left its words 13 px tall on an iPhone).
-- The one message line under the bar places itself (Shared/UI/HudLine).
-- Big screens are left exactly as they are. Numbers in Config/HudLayout. Client only: it moves and scales other
-- controllers' screens.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Layout = require(ReplicatedStorage.Shared.Config.HudLayout)
local UIController = require(script.Parent.Parent.UIController)

local HudLayoutController = {}

local player = Players.LocalPlayer

-- The named screen object, or nil when it is missing or (unless `hiddenToo`) not showing.
local function find(pg: Instance, gui: string, name: string, hiddenToo: boolean?): any
	local g = pg:FindFirstChild(gui)
	if g == nil or not g:IsA("LayerCollector") or not (g :: any).Enabled then
		return nil
	end
	local o = g:FindFirstChild(name)
	return if o and o:IsA("GuiObject") and (hiddenToo or o.Visible) then o else nil
end

-- The object's UIScale (one per object: a second one would be ignored), made on first use.
local function railScale(o: any): any
	local s: any = o:FindFirstChildOfClass("UIScale")
	if s == nil then
		s = Instance.new("UIScale")
		s.Name = "RailScale"
		s.Parent = o
	end
	return s
end

-- Scales `o` so it is `h` pixels tall on screen. Returns its on-screen size afterwards.
-- While a button pulses (OnboardingController sets Pulsing) its scale is left alone.
local function fitHeight(o: any, h: number): Vector2
	local s = railScale(o)
	local natural: Vector2 = o.AbsoluteSize / math.max(s.Scale, 0.01)
	if natural.Y < 1 or o:GetAttribute("Pulsing") == true then
		return o.AbsoluteSize
	end
	s.Scale = math.clamp(h / natural.Y, 0.3, 1.5)
	return natural * s.Scale
end

-- Puts `o`'s top-left (or top-right when `right`) corner at the on-screen point (x, y).
local function place(o: any, x: number, y: number, right: boolean)
	local parent: any = o.Parent
	local origin: Vector2 = parent.AbsolutePosition
	local ps: any = parent:FindFirstChildOfClass("UIScale")
	local k = if ps then math.max(ps.Scale, 0.01) else 1
	if right then
		local w: number = parent.AbsoluteSize.X
		o.AnchorPoint = Vector2.new(1, 0)
		o.Position = UDim2.new(1, -(origin.X + w - x) / k, 0, (y - origin.Y) / k)
	else
		o.AnchorPoint = Vector2.new(0, 0)
		o.Position = UDim2.fromOffset((x - origin.X) / k, (y - origin.Y) / k)
	end
end

-- Fits an open window to the screen: never bigger than the screen, and on a small screen as big as it was made.
local function fitWindow(o: any, screen: Vector2)
	local gui: any = o.Parent
	local s = railScale(o)
	local natural: Vector2 = o.AbsoluteSize / math.max(s.Scale, 0.01) -- its size with only the screen's own scale
	if natural.X < 1 or natural.Y < 1 then
		return
	end
	local gs: any = gui:FindFirstChildOfClass("UIScale")
	local guiK = if gs then math.max(gs.Scale, 0.01) else 1
	local m = 2 * Layout.WindowMargin
	local want = math.min((screen.X - m) / natural.X, (screen.Y - m) / natural.Y, math.max(1, 1 / guiK))
	if math.abs(s.Scale - want) > 0.005 then
		s.Scale = want
	end
	if gui:IsA("ScreenGui") and gui.DisplayOrder < Layout.WindowOrder then
		gui.DisplayOrder = Layout.WindowOrder
	end
end

local function step()
	local pg = player:FindFirstChild("PlayerGui")
	if pg == nil then
		return
	end
	local probe: any = pg:FindFirstChild("RunHUD") or pg:FindFirstChild("Doghouse")
	if probe == nil then
		return
	end
	local screen: Vector2 = probe.AbsoluteSize -- the HUD's own space (the top inset taken off)
	local windowOpen = false
	for _, item in Layout.Windows do
		local o = find(pg, item[1], item[2])
		if o then
			windowOpen = true
			fitWindow(o, screen)
		end
	end
	-- The left rail is packed on every screen (playtest 2026-12-12: on PC the buttons were spread out); the rest only on small ones.
	local compact = UserInputService.TouchEnabled or screen.Y < Layout.CompactHeight
	local away = if windowOpen and compact then 4000 else 0 -- on a small screen the side buttons step off screen while a window is open
	local h = math.clamp(math.floor(screen.Y * Layout.RowShare), Layout.MinRow, Layout.MaxRow)
	local gap = Layout.Gap
	-- the top bar: anything that would sit under it starts below it instead
	local bar = find(pg, "RunHUD", "Bar")
	local barBottom = 0
	if bar then
		-- the bar's own line hangs below it ("Rescue pets to the boat!"): count its children too
		local lowest = bar.AbsolutePosition.Y + bar.AbsoluteSize.Y
		for _, d in bar:GetChildren() do
			if d:IsA("GuiObject") and d.Visible then
				lowest = math.max(lowest, d.AbsolutePosition.Y + d.AbsoluteSize.Y)
			end
		end
		barBottom = lowest + gap
	end
	local barLeft = if bar then bar.AbsolutePosition.X else math.huge
	local barRight = if bar then bar.AbsolutePosition.X + bar.AbsoluteSize.X else -math.huge

	-- Left rail. App tiles (RailTile) go two to a row; anything else (the Moon Week chip) takes its own row.
	local x = Layout.Edge
	local colW = 0
	local limit = screen.Y * (if UserInputService.TouchEnabled then Layout.ThumbstickTop else 0.92)
	local y = -1
	local tileH = math.clamp(math.floor(screen.Y * Layout.TileShare), Layout.MinTile, Layout.MaxTile)
	local inRow = 0
	local rowH = 0
	for _, item in Layout.LeftRail do
		local o = find(pg, item[1], item[2])
		if o and o:GetAttribute("RailTile") == true then
			local size = fitHeight(o, tileH)
			local colTop = if barLeft < x + 2 * size.X + gap + 4 then math.max(Layout.Edge, barBottom) else Layout.Edge
			if y < 0 then
				y = colTop
			end
			if inRow >= Layout.TileColumns then
				inRow = 0
				y += size.Y + gap
			end
			place(o, x + inRow * (size.X + gap) - away, y, false)
			rowH = size.Y
			inRow += 1
			colW = math.max(colW, inRow * (size.X + gap) - gap)
			continue
		elseif o and inRow > 0 then
			-- a wide item after a row of tiles starts under that row
			y += rowH + gap
			inRow = 0
		end
		if o then
			local size = fitHeight(o, h)
			local colTop = if barLeft < x + size.X + 4 then math.max(Layout.Edge, barBottom) else Layout.Edge
			if y < 0 then
				y = colTop
			elseif y > colTop and y + size.Y > limit then
				x += colW + gap
				colW = 0
				y = if barLeft < x + size.X + 4 then math.max(Layout.Edge, barBottom) else Layout.Edge
			end
			place(o, x - away, y, false)
			y += size.Y + gap
			colW = math.max(colW, size.X)
		end
	end
	if not compact then
		return
	end

	-- Right rail: under the coin chip
	local right = screen.X - Layout.Edge
	local coin = find(pg, "Doghouse", "CoinChip")
	local ry = if coin then coin.AbsolutePosition.Y + coin.AbsoluteSize.Y + gap else Layout.Edge
	if barRight > right - 200 then
		ry = math.max(ry, barBottom)
	end
	for _, item in Layout.RightRail do
		local o = find(pg, item[1], item[2])
		if o then
			local size = fitHeight(o, h)
			place(o, right + away, ry, true)
			ry += size.Y + gap
		end
	end
end

-- Init: nothing to set up. Must not yield.
function HudLayoutController:Init() end

-- Start: lays the HUD out a few times a second (buttons come and go as nights unlock them).
function HudLayoutController:Start()
	-- touch screens: a bigger top bar (the kit reads ScaleMult from the UIScale's parent)
	if UserInputService.TouchEnabled then
		local pg = player:WaitForChild("PlayerGui")
		local run = pg:FindFirstChild("RunHUD")
		if run then
			run:SetAttribute("ScaleMult", Layout.TouchBarMult)
			UIController.refresh()
		end
	end
	local acc = 0
	RunService.RenderStepped:Connect(function(dt: number)
		acc += dt
		if acc >= Layout.Interval then
			acc = 0
			step()
		end
	end)
end

return HudLayoutController
