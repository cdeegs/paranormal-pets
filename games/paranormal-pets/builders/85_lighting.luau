--!strict
-- 85_lighting: EDIT-TIME BUILDER for Paranormal Pets. Run in Studio EDIT mode (any time), then save.
-- Makes the world dark and spooky: night sky, dim blue ambient light, thin fog, a dark atmosphere and a little bloom and contrast.
-- Lamps, windows and the lantern are the light sources (builder 80_house). Change the numbers here and run it again.
-- Idempotent: it reuses the effects it made (PetsAtmosphere, PetsBloom, PetsGrade) and sets the same properties each time.
local Lighting: any = game:GetService("Lighting")

local made = 0

-- Returns Lighting's child of this class and name, making it the first time.
local function effect(className: string, name: string): any
	local found: any = Lighting:FindFirstChild(name)
	if found then
		return found
	end
	local e: any = Instance.new(className)
	e.Name = name
	e.Parent = Lighting
	made += 1
	return e
end

Lighting.ClockTime = 0
Lighting.Brightness = 0.55 -- moody but clearly readable: floors, stairs, loot and the Lamplighter can be seen
-- v135 review change 6: a little brighter, so a phone outdoors in daylight can still read the sea, the docks and the rooms.
Lighting.Ambient = Color3.fromRGB(86, 94, 134)
Lighting.OutdoorAmbient = Color3.fromRGB(116, 126, 170)
Lighting.ExposureCompensation = 0.3
Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0)
Lighting.EnvironmentDiffuseScale = 0.15
Lighting.EnvironmentSpecularScale = 0.1
Lighting.GlobalShadows = true
Lighting.FogColor = Color3.fromRGB(18, 22, 40)
Lighting.FogStart = 70
Lighting.FogEnd = 700

-- Remove any other Atmosphere, Sky effects or Bloom left over from the template, so only ours applies.
for _, child in Lighting:GetChildren() do
	local c: any = child
	if (c:IsA("Atmosphere") or c:IsA("BloomEffect")) and string.sub(c.Name, 1, 4) ~= "Pets" then
		c:Destroy()
	end
end

local atmo = effect("Atmosphere", "PetsAtmosphere")
atmo.Density = 0.22
atmo.Offset = 0.1
atmo.Color = Color3.fromRGB(40, 52, 90)
atmo.Decay = Color3.fromRGB(20, 24, 44)
atmo.Glare = 0
atmo.Haze = 1.2

local bloom = effect("BloomEffect", "PetsBloom")
bloom.Intensity = 0.6
bloom.Size = 28
bloom.Threshold = 1.4

local grade = effect("ColorCorrectionEffect", "PetsGrade")
grade.Brightness = 0.05
grade.Contrast = 0.14
grade.Saturation = 0.05
grade.TintColor = Color3.fromRGB(225, 232, 255)

print(`[85_lighting] night lighting set ({made} new effect(s)). Save the place.`)
return `85_lighting: {made} instances`
