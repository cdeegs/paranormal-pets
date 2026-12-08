--!strict
-- Shared/Migrations: versioned save upgrades, run on load AFTER Reconcile (Tech - Data Persistence §4).
-- STEPS[k] upgrades a profile from version k to k + 1. Each step runs once per profile, ever, in order.
-- Steps must be idempotent and rollback-safe: leave old fields readable so an older server can still load the save.
-- A save from a NEWER build (Version > CURRENT_VERSION) is left alone: never downgrade the stored version.
-- Pure. Spec: tests/Migrations.spec. Pattern from race-ducks Shared/ProfileMigrations.
export type SaveData = { [string]: any } -- any: old saves have older shapes than Types.PlayerData
export type Step = (data: SaveData) -> ()

local Migrations = {}

Migrations.CURRENT_VERSION = 1

-- Example for v2 (add when you need it, and bump CURRENT_VERSION + Config/Data.Template.Version):
-- [1] = function(data) data.Settings.Music = data.MusicVolume or data.Settings.Music end,
Migrations.STEPS = {} :: { [number]: Step }

-- Runs `steps` from data.Version up to `current`. Returns (fromVersion, toVersion).
function Migrations.run(data: SaveData, steps: { [number]: Step }, current: number): (number, number)
	local from = if type(data.Version) == "number" then data.Version else 1
	local version = from
	if version > current then
		return from, version -- written by a newer build: leave it as it is
	end
	while version < current do
		local step = steps[version]
		if step == nil then
			error(`[Migrations] no step from version {version} to {version + 1}`)
		end
		step(data)
		version += 1
		data.Version = version
	end
	data.Version = version
	return from, version
end

function Migrations.migrate(data: SaveData): (number, number)
	return Migrations.run(data, Migrations.STEPS, Migrations.CURRENT_VERSION)
end

return Migrations
