--!strict
-- CountUp: every gain is shown moving (Game Bible 28). CountUp.run(label, from, to, format?) animates a TextLabel
-- over 0.4-1.0 s (longer for bigger changes, tokens motion.countUp) with Quad Out; a newer run on the same label takes
-- over. Reduced Motion: instant.
-- Binding by attribute (kit extension of the name contract): a TextLabel with Bind="<DataKey>" (e.g. Bind="Money")
-- shows that replicated key and counts up/down on every change. Optional attribute Format = "short" | "commas" |
-- "timer" (default short: "1.23M").
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local MotionMath = require(ReplicatedStorage.Shared.UI.MotionMath)
local Motion = require(ReplicatedStorage.Shared.UI.Motion)
local DataController = require(script.Parent.DataController)

local CountUp = {}

local FORMATS: { [string]: (number) -> string } = {
	short = Format.short,
	commas = Format.commas,
	timer = Format.timer,
}

local tokens: { [TextLabel]: number } = setmetatable({}, { __mode = "k" }) :: any
local shown: { [TextLabel]: number } = setmetatable({}, { __mode = "k" }) :: any

function CountUp.run(label: TextLabel, from: number, to: number, format: ((number) -> string)?)
	local fmt = format or Format.short
	local token = (tokens[label] or 0) + 1
	tokens[label] = token
	shown[label] = to
	local seconds = if Motion.reduced() then 0 else MotionMath.countUpSeconds(to - from, Theme.Motion.CountUp.MinTime, Theme.Motion.CountUp.MaxTime)
	if seconds <= 0 then
		label.Text = fmt(to)
		return
	end
	local started = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if tokens[label] ~= token or label.Parent == nil then
			conn:Disconnect() -- a newer count-up took over, or the label is gone
			return
		end
		local alpha = math.clamp((os.clock() - started) / seconds, 0, 1)
		label.Text = fmt(MotionMath.lerp(from, to, MotionMath.quadOut(alpha)))
		if alpha >= 1 then
			conn:Disconnect()
		end
	end)
end

local bound: { [TextLabel]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function bind(inst: Instance)
	if not inst:IsA("TextLabel") then
		return
	end
	local label = inst :: TextLabel
	local key: unknown = label:GetAttribute("Bind")
	if type(key) ~= "string" or bound[label] then
		return
	end
	bound[label] = true
	local formatName: unknown = label:GetAttribute("Format")
	local fmt: (number) -> string = if type(formatName) == "string" and FORMATS[formatName] then FORMATS[formatName] else Format.short
	DataController.OnChanged(key, function(value: any)
		if type(value) ~= "number" then
			return
		end
		local before = shown[label]
		if before == nil then
			shown[label] = value
			label.Text = fmt(value) -- first value: no count from 0 on join
		else
			CountUp.run(label, before, value, fmt)
		end
	end)
end

function CountUp.Init(_self: any) end

function CountUp.Start(_self: any)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, inst in playerGui:GetDescendants() do
		bind(inst)
	end
	playerGui.DescendantAdded:Connect(bind)
end

return CountUp
