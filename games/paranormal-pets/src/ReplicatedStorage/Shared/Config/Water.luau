--!strict
-- Config/Water: the pixel sea (v158, Charlie: "can we change the water to our pixel design?").
-- Two see-through pixel Textures sit on the Sea part's top face (Workspace.Map.Yard.Sea). Pets/WaterController slides them
-- slowly in different directions so the ripples drift. Cheap on phones: two textures, one Heartbeat offset write each.

export type WaterLayer = {
	Name: string, -- the Texture's name under the Sea part
	Speed: Vector2, -- studs per second along U and V
}

export type WaterConfig = {
	Enabled: boolean,
	SeaPath: { string }, -- path under Workspace to the sea part
	Layers: { WaterLayer },
	FrameStep: number, -- seconds between offset updates (lower = smoother, higher = cheaper)
}

local Water: WaterConfig = {
	Enabled = true,
	SeaPath = { "Map", "Yard", "Sea" },
	Layers = {
		{ Name = "PixelWaterA", Speed = Vector2.new(0.6, 0.25) },
		{ Name = "PixelWaterB", Speed = Vector2.new(-0.35, 0.45) },
	},
	FrameStep = 1 / 15,
}

return Water
