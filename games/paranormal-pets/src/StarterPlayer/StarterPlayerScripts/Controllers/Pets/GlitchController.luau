--!strict
-- GlitchController: what the GL1TCH event looks like on YOUR screen (Batch 8): a tint that flickers, the portal's glow, and the
-- countdown banner ("GL1TCH! Escape through the portal: 32"). The server decides everything (Workspace attributes GlitchActive,
-- GlitchEndsAt, GlitchResult, and the portal's Open attribute); this only draws.
-- Reduce Flashing (Settings, saved) turns the flicker into a steady tint and the portal pulse into a steady glow. Both curves live in
-- Shared/Pets/GlitchRules, which the spec checks against the all-ages flash limit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Safety = require(ReplicatedStorage.Shared.Config.Safety)
local GlitchRules = require(ReplicatedStorage.Shared.Pets.GlitchRules)
local DataController = require(script.Parent.Parent.DataController)

local GlitchController = {}

local tint: any? = nil
local banner: any? = nil

-- True if this player turned Reduce Flashing on (the default is Config/Safety.ReduceFlashingDefault).
local function reduceFlashing(): boolean
	local settings: any = DataController.Get("Settings")
	if settings and settings.ReduceFlashing ~= nil then
		return settings.ReduceFlashing == true
	end
	return Safety.ReduceFlashingDefault
end

-- Returns Workspace.Map.House.Portal, or nil.
local function portalPart(): any?
	local map = Workspace:FindFirstChild("Map")
	local house: any = if map then map:FindFirstChild("House") else nil
	return if house then house:FindFirstChild("Portal") else nil
end

-- Draws one frame: the tint, the portal and the banner.
local function onFrame()
	local active = Workspace:GetAttribute("GlitchActive") == true
	local t = os.clock()
	local reduce = reduceFlashing()
	if tint then
		tint.Visible = active
		if active then
			tint.BackgroundTransparency = GlitchRules.flickerAlpha(t, reduce)
		end
	end
	local portal = portalPart()
	if portal then
		local open = portal:GetAttribute("Open") == true
		portal.Transparency = if open then GlitchRules.portalAlpha(t, reduce) else 1
	end
	if banner then
		if active then
			local left = GlitchRules.secondsLeft(Workspace:GetAttribute("GlitchEndsAt") or 0, Workspace:GetServerTimeNow())
			banner.Text = `GL1TCH! Carry the Kitten into the portal: {math.ceil(left)}`
			banner.Visible = true
		else
			local result = Workspace:GetAttribute("GlitchResult")
			banner.Text = if result == "Escaped" then "The Kitten escaped! +500 coins" elseif result == "Lost" then "The glitch swallowed the Kitten..." else ""
			banner.Visible = banner.Text ~= ""
		end
	end
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function GlitchController:Init() end

-- Start: finds the screen pieces (RunHUD.GlitchFx and RunHUD.Glitch) and draws every frame. May yield.
function GlitchController:Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("RunHUD", 15)
	tint = if gui then gui:FindFirstChild("GlitchFx") else nil
	banner = if gui then gui:FindFirstChild("Glitch") else nil
	if tint == nil or banner == nil then
		warn("[GlitchController] RunHUD.GlitchFx / Glitch is missing: run builder 45_run_hud")
		return
	end
	RunService.RenderStepped:Connect(onFrame)
end

return GlitchController
