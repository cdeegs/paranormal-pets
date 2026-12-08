--!strict
-- 50_kit_authored: EDIT-TIME BUILDER for Paranormal Pets. Run once in Studio EDIT mode (command bar, or Studio MCP
-- execute_luau) after the kit UI builders, then save. It authors the pieces the kit's controllers wait for that no
-- kit builder makes: StarterGui.Fx (FlyToCounter), Lighting.PanelBlur / PanelDim (Screens), and one Sound per
-- Config/Sounds entry under ReplicatedStorage/Assets/Sounds (SoundController). Without them the client boot waits
-- ~15 s on FlyToCounter and logs 3 problems, and the dog controls don't start until it finishes.
-- Sounds are made with an empty SoundId (silent): paste real ids in Studio later.
-- Idempotent: only creates what is missing; never deletes, moves or overwrites. No scripts, no waits.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

-- The kit's sound list. In a plain fake Studio (the outside-Studio checks) the kit code isn't installed, so this skips.
local loaded, SoundsConfig: any = pcall(function(): any
	return require(ReplicatedStorage.Shared.Config.Sounds)
end)
if not loaded then
	return "50_kit_authored: skipped (kit code is not installed in this Studio)"
end

local created = 0

local function ensure(parent: Instance, className: string, name: string, init: ((any) -> ())?): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local made: any = Instance.new(className) -- EDIT-TIME ONLY: saved into the place
	made.Name = name
	if init then
		init(made)
	end
	made.Parent = parent
	created += 1
	return made
end

ensure(StarterGui, "ScreenGui", "Fx", function(g)
	g.DisplayOrder = 25
	g.ScreenInsets = Enum.ScreenInsets.None
	g.ResetOnSpawn = false
	g.Enabled = true
end)

ensure(Lighting, "BlurEffect", "PanelBlur", function(b)
	b.Size = 0
end)
ensure(Lighting, "ColorCorrectionEffect", "PanelDim", function(c)
	c.Brightness = 0
	c.Saturation = 0
end)

local root: Instance = ReplicatedStorage
for _, part in string.split(SoundsConfig.Folder, "/") do
	root = ensure(root, "Folder", part)
end
for _, def in SoundsConfig.Defs do
	local parts = string.split(def.Path, "/")
	local parent = root
	for i = 1, #parts - 1 do
		parent = ensure(parent, "Folder", parts[i])
	end
	ensure(parent, "Sound", parts[#parts])
end

print(`[50_kit_authored] {created} instance(s) created. Save the place.`)
return `50_kit_authored: {created} instances`
