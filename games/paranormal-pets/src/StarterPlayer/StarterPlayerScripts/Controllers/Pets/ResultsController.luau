--!strict
-- ResultsController: the results screen with the even coin split (Batch 6).
-- The server sends ResultsShown({ total, share, banked, reason }) when the run ends. We show it for the Results state and hide it
-- when the next run starts. Saving the coins to your profile is Batch 7; for now the share is shown, not stored.
-- Screen built by builders/45_run_hud (RunHUD.Results). Client code only shows things; the server decided every number.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Creatures = require(ReplicatedStorage.Shared.Config.Creatures)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Extras = require(ReplicatedStorage.Shared.Config.Extras)

local ResultsController = {}

type Results = { total: number, share: number, banked: { string }, reason: string, stars: number?, quota: number?, night: number?, event: string?, pushed: boolean?, friends: number?, paid: { [string]: number }? }

local frame: any? = nil

-- Returns the display name for a creature or relic id.
local function nameOf(id: string): string
	local creature = Creatures.ById[id]
	if creature then
		return creature.DisplayName
	end
	local relic = Relics.ById[id]
	return if relic then relic.DisplayName else id
end

-- Turns a list of ids into "Sheet Pup x2, Bone Treat x1".
local function summary(banked: { string }): string
	if #banked == 0 then
		return "Nothing banked this time."
	end
	local counts: { [string]: number } = {}
	local order: { string } = {}
	for _, id in banked do
		if counts[id] == nil then
			counts[id] = 0
			table.insert(order, id)
		end
		counts[id] += 1
	end
	local parts: { string } = {}
	for _, id in order do
		table.insert(parts, `{nameOf(id)} x{counts[id]}`)
	end
	return table.concat(parts, ", ")
end

-- Fills the screen and shows it.
local function show(results: Results)
	local f = frame
	if f == nil then
		return
	end
	f.Title.Text = if results.reason == "AllCaught" then "Everyone was caught!" elseif results.total > 0 then "Dawn! You made it!" else "Dawn came..."
	local stars = results.stars or 0
	local starText = if stars > 0 then `  {string.rep("*", stars)} {stars} star{if stars == 1 then "" else "s"}!` else ` (need {results.quota or 0})`
	f.Pool.Text = `Night {results.night or 1}: pool {results.total}{starText}`
	local tags = ""
	local ev = Extras.EventById[results.event or ""]
	if ev then
		tags ..= `  {ev.Name}!`
	end
	if results.pushed then
		tags ..= "  Pushed your luck!"
	end
	if (results.friends or 0) > 0 then
		tags ..= `  Squad bonus +{math.min(results.friends or 0, Extras.Friends.MaxExtraDogs) * Extras.Friends.PerExtraDog * 100}%`
	end
	f.Share.Text = `Your share: {(results.paid and results.paid[tostring(Players.LocalPlayer.UserId)]) or results.share} coins (saved){tags}`
	f.Banked.Text = summary(results.banked)
	f.Visible = true
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function ResultsController:Init() end

-- Start: finds the screen and listens. May yield.
function ResultsController:Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("RunHUD", 15)
	frame = if gui then gui:FindFirstChild("Results") else nil
	if frame == nil then
		warn("[ResultsController] RunHUD.Results is missing: run builder 45_run_hud")
		return
	end
	Net.Client.on("ResultsShown", function(results: Results)
		show(results)
	end)
	-- The screen stays up for the Results state and goes away when a new run is on its way. "Next run in" counts down.
	Workspace:GetAttributeChangedSignal("RunState"):Connect(function()
		if frame and Workspace:GetAttribute("RunState") ~= "Results" then
			frame.Visible = false
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local f = frame
			if f and f.Visible then
				local left = math.max(0, math.ceil((Workspace:GetAttribute("RunEndsAt") or 0) - Workspace:GetServerTimeNow()))
				f.Next.Text = `Next run in {left}`
			end
		end
	end)
end

return ResultsController
