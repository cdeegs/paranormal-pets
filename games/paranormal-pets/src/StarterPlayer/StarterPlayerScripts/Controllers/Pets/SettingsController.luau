--!strict
-- SettingsController: the Settings panel (Batch 8). Open it with the Settings button (top-left, under Book). One switch for now:
-- Reduce Flashing. The click only asks the server (RequestSetReduceFlashing); the saved value comes back through DataController.
-- Screen built by builders/56_settings_ui (SettingsGui).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataController = require(script.Parent.Parent.DataController)
local Net = require(ReplicatedStorage.Shared.Net.Net)

local SettingsController = {}

local panel: any? = nil

-- True if the saved setting is on.
local function isOn(): boolean
	local settings: any = DataController.Get("Settings")
	return settings ~= nil and settings.ReduceFlashing == true
end

-- Updates the switch's text from the saved setting.
local function refresh()
	local p = panel
	if p then
		p.Reduce.Text = if isOn() then "Reduce Flashing: On" else "Reduce Flashing: Off"
	end
end

-- Init: runs once when the client starts, before any Start. Must not yield.
function SettingsController:Init() end

-- Start: finds the screen and wires the buttons. May yield.
function SettingsController:Start()
	local gui: any = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("SettingsGui", 15)
	panel = if gui then gui:FindFirstChild("Panel") else nil
	local p: any = panel
	if gui == nil or p == nil then
		warn("[SettingsController] SettingsGui is missing: run builder 56_settings_ui")
		return
	end
	gui.SettingsButton.Activated:Connect(function()
		p.Visible = not p.Visible
		refresh()
	end)
	p.Close.Activated:Connect(function()
		p.Visible = false
	end)
	p.Reduce.Activated:Connect(function()
		Net.Client.fire("RequestSetReduceFlashing", not isOn())
	end)
	DataController.OnChanged("Settings", refresh)
	DataController.OnLoaded(refresh)
	refresh()
end

return SettingsController
