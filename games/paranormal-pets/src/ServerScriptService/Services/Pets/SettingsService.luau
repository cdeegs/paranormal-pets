--!strict
-- SettingsService: the settings a player can change (Batch 8). For now, Reduce Flashing: it turns off every flicker, pulse and flash
-- (the GL1TCH screen flicker and the portal pulse) for that player. The client only asks; the server saves it in the profile
-- (PlayerData.Settings.ReduceFlashing, replicated to the owner as DataController key "Settings").
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local DataService = require(script.Parent.Parent.DataService)
local Story = require(ReplicatedStorage.Shared.Config.Story)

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
	-- The PC camera mode (playtest 2026-12-12): the mouse turns the camera, Ctrl frees the cursor.
	Net.Server.on("RequestSetMouseTurn", (Remotes :: any).RequestSetMouseTurn, function(player: Player, on: boolean)
		local data: any = DataService.Get(player)
		if data == nil then
			return
		end
		data.Settings.MouseTurn = on
		DataService.Replicate(player, "Settings")
	end)
	-- The ending (Config/Story.Ending) played once: remember it, so it only plays again from the memories page.
	Net.Server.on("RequestEndingSeen", (Remotes :: any).RequestEndingSeen, function(player: Player)
		local data: any = DataService.Get(player)
		if data == nil or type(data.Pets) ~= "table" or (data.Pets.Runs or 0) < #Story.Beats then
			return
		end
		data.Pets.EndingSeen = true
		DataService.Replicate(player, "Pets")
	end)
	-- The Music and Sounds sliders (playtest 2026-12-12): a level from 0 to 1.
	Net.Server.on("RequestSetVolume", (Remotes :: any).RequestSetVolume, function(player: Player, key: string, level: number)
		local data: any = DataService.Get(player)
		if data == nil then
			return
		end
		data.Settings[key] = math.clamp(math.floor(level * 100 + 0.5) / 100, 0, 1)
		DataService.Replicate(player, "Settings")
	end)
end

-- Start: nothing to start.
function SettingsService:Start() end

return SettingsService
