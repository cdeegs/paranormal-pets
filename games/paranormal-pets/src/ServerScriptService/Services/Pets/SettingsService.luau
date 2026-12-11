--!strict
-- SettingsService: the settings a player can change (Batch 8). For now, Reduce Flashing: it turns off every flicker, pulse and flash
-- (the GL1TCH screen flicker and the portal pulse) for that player. The client only asks; the server saves it in the profile
-- (PlayerData.Settings.ReduceFlashing, replicated to the owner as DataController key "Settings").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DataService = require(script.Parent.Parent.DataService)

local SettingsService = {}

-- Init: the setting request. Must not yield.
function SettingsService:Init()
	Net.Server.on("RequestSetReduceFlashing", Remotes.RequestSetReduceFlashing, function(player: Player, on: boolean)
		local data: any = DataService.Get(player)
		if data == nil then
			return
		end
		data.Settings.ReduceFlashing = on
		DataService.Replicate(player, "Settings")
	end)
	-- Music and Sounds switches: 0 = off, the kit's default mix level = on (AudioController scales by these).
	local function volumeSwitch(remote: string, key: string, onLevel: number)
		Net.Server.on(remote, (Remotes :: any)[remote], function(player: Player, on: boolean)
			local data: any = DataService.Get(player)
			if data == nil then
				return
			end
			data.Settings[key] = if on then onLevel else 0
			DataService.Replicate(player, "Settings")
		end)
	end
	volumeSwitch("RequestSetMusic", "Music", 0.5)
	volumeSwitch("RequestSetSfx", "Sfx", 0.8)
end

-- Start: nothing to start.
function SettingsService:Start() end

return SettingsService
