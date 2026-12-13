--!strict
-- Shared/UI/VoxelUI: draws the voxel UI kit (Config/UISkin) onto screens.
--   * Helpers for new code: VoxelUI.panel / card / chip / button / bar / icon / portrait / titlePlate / tile.
--   * VoxelUI.auto(root): skins every frame, button and big label under root, now and when added later, so older screens
--     (builders, kit screens, code-built rows) get the same look without being rewritten. Opt out with the attribute
--     Vox = "none"; force a look with Vox = "panel" | "card" | "chip" | "button" | "bar"; pick a button colour with
--     VoxColor = "teal" | "gold" | ...; put an icon on a button with VoxIcon = "<icon name>".
-- While an image id in Config/UISkin is 0 the piece is skipped and the old flat look stays.
-- Client and edit-time code may use this. It never yields.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UISkin = require(ReplicatedStorage.Shared.Config.UISkin)

local VoxelUI = {}

local PIXEL = Font.new(UISkin.PixelFont, Enum.FontWeight.Regular)
local BODY = Font.new(UISkin.BodyFont, Enum.FontWeight.Bold)
local OWN = { VoxSkin = true, VoxTile = true, VoxText = true, VoxIcon = true, VoxPortrait = true, VoxFill = true }
-- ScreenGuis that Roblox puts in PlayerGui itself. Skinning them painted a big panel over the phone thumbstick.
local ROBLOX_GUIS = { TouchGui = true, Freecam = true, BubbleChat = true, Chat = true }

VoxelUI.PixelFont = PIXEL
VoxelUI.BodyFont = BODY

local function uri(key: string): string?
	local id = (UISkin.Ids :: any)[key]
	if type(id) == "number" and id ~= 0 then
		return `rbxassetid://{id}`
	end
	return nil
end

-- True when the kit images are uploaded (the panel id is set).
function VoxelUI.ready(): boolean
	return uri("panel") ~= nil
end

local function stripBorder(inst: any)
	for _, c in inst:GetChildren() do
		if c:IsA("UICorner") then
			c:Destroy()
		elseif c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
			c:Destroy()
		end
	end
end

-- A 9-slice ImageLabel that fills `parent` behind its other children. Returns nil while the image is not uploaded.
function VoxelUI.image(key: string, parent: any, scale: number?): any
	local image = uri(key)
	local slice = UISkin.Slices[key]
	if image == nil or slice == nil then
		return nil
	end
	local old = parent:FindFirstChild("VoxSkin")
	local img: any = if old and old:IsA("ImageLabel") then old else Instance.new("ImageLabel")
	img.Name = "VoxSkin"
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.Image = image
	img.Size = UDim2.fromScale(1, 1)
	img.Position = UDim2.new()
	img.AnchorPoint = Vector2.new()
	img.ZIndex = -2
	img.Active = false
	if slice.Center then
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = slice.Center
		img.SliceScale = scale or 0.5
	else
		img.ScaleType = Enum.ScaleType.Stretch
	end
	img.Parent = parent
	return img
end

-- The tiled night texture inside a panel (inset so the stone frame stays visible).
function VoxelUI.tile(parent: any, inset: number?): any
	local image = uri("tile_night")
	if image == nil then
		return nil
	end
	local pad = inset or 24
	local old = parent:FindFirstChild("VoxTile")
	local t: any = if old then old else Instance.new("ImageLabel")
	t.Name = "VoxTile"
	t.BackgroundTransparency = 1
	t.Image = image
	t.ScaleType = Enum.ScaleType.Tile
	t.TileSize = UDim2.fromOffset(UISkin.TileSize, UISkin.TileSize)
	t.Position = UDim2.fromOffset(pad, pad)
	t.Size = UDim2.new(1, -2 * pad, 1, -2 * pad)
	t.ZIndex = -1
	t.Active = false
	t.Parent = parent
	return t
end

-- Skins sit behind their siblings with ZIndex -2/-1. That only works when the gui sorts by sibling: guis made with
-- Instance.new default to Global, where the panel's texture would cover every button and card inside it.
local function siblingOrder(inst: any)
	local g: any = inst:FindFirstAncestorWhichIsA("LayerCollector")
	if g and g.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then
		g.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	end
end
VoxelUI.siblingOrder = siblingOrder

local function surface(inst: any, key: string, scale: number)
	siblingOrder(inst)
	if inst:IsA("GuiObject") and uri(key) then
		stripBorder(inst)
		inst.BackgroundTransparency = 1
		VoxelUI.image(key, inst, scale)
		inst:SetAttribute("VoxDone", key)
	end
end

-- Big window: stone frame with gems + night texture.
function VoxelUI.panel(inst: any)
	if uri("panel") == nil then
		return
	end
	surface(inst, "panel", UISkin.SliceScale.panel)
	VoxelUI.tile(inst, 26)
	-- windows draw over the HUD and the world hint lines
	local g: any = inst:FindFirstAncestorWhichIsA("ScreenGui")
	if g and g.DisplayOrder < 15 then
		g.DisplayOrder = 15
	end
end

-- Row or box inside a window.
function VoxelUI.card(inst: any)
	surface(inst, "card", UISkin.SliceScale.card)
end

-- Small dark plate (HUD counters, the top bar, signs).
function VoxelUI.chip(inst: any)
	surface(inst, "chip", UISkin.SliceScale.chip)
end

local function hsv(c: Color3): (number, number, number)
	local r, g, b = c.R, c.G, c.B
	local mx, mn = math.max(r, g, b), math.min(r, g, b)
	local d = mx - mn
	local h = 0
	if d > 0 then
		if mx == r then
			h = ((g - b) / d) % 6
		elseif mx == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end
		h /= 6
	end
	return h, if mx > 0 then d / mx else 0, mx
end

-- The nearest kit colour to a flat colour.
function VoxelUI.colorName(c: Color3): string
	local best, bestD = "purple", math.huge
	local h, s, v = hsv(c)
	if s < 0.22 or v < 0.45 then
		return "slate" -- greys and dark colours: idle tabs, "Maxed", "Need more"
	end
	for name, k in UISkin.ButtonColors do
		if name ~= "slate" then
			local kh, ks, kv = hsv(k)
			local dh = math.min(math.abs(h - kh), 1 - math.abs(h - kh))
			local d = dh * 4 + math.abs(s - ks) * 0.6 + math.abs(v - kv) * 0.6
			if d < bestD then
				best, bestD = name, d
			end
		end
	end
	return best
end

-- An icon from the icon sheet.
function VoxelUI.icon(name: string, parent: any, size: number, position: UDim2?, anchor: Vector2?): any
	local image = uri("icons")
	local cell = UISkin.Icons[name]
	if not image or not cell then
		return nil
	end
	local i: any = Instance.new("ImageLabel")
	i.Name = "VoxIcon"
	i.BackgroundTransparency = 1
	i.Image = image
	i.ImageRectOffset = cell
	i.ImageRectSize = Vector2.new(UISkin.IconCell, UISkin.IconCell)
	i.Size = UDim2.fromOffset(size, size)
	i.Position = position or UDim2.new()
	i.AnchorPoint = anchor or Vector2.new()
	i.ZIndex = 3
	i.Active = false
	i.Parent = parent
	return i
end

-- A creature / relic / dog portrait (keys in UISkin.Portraits, or a game id from UISkin.PortraitOf).
function VoxelUI.portrait(key: string, parent: any, size: number, position: UDim2?, anchor: Vector2?): any
	local image = uri("pets")
	local cell: Vector2? = UISkin.Portraits[UISkin.PortraitOf[key] or key]
	local cellSize = UISkin.PortraitCell
	if not cell then -- the pets-pass pets live on a second sheet
		image, cell, cellSize = uri("pets2"), UISkin.Portraits2[key], UISkin.Portrait2Cell
	end
	if not cell then -- and the greenhouse pets on a third
		image, cell, cellSize = uri("pets3"), UISkin.Portraits3[key], UISkin.Portrait2Cell
	end
	if not image or not cell then
		return nil
	end
	local i: any = Instance.new("ImageLabel")
	i.Name = "VoxPortrait"
	i.BackgroundTransparency = 1
	i.Image = image
	i.ImageRectOffset = cell
	i.ImageRectSize = Vector2.new(cellSize, cellSize)
	i.Size = UDim2.fromOffset(size, size)
	i.Position = position or UDim2.new()
	i.AnchorPoint = anchor or Vector2.new()
	i.ZIndex = 2
	i.Active = false
	i.Parent = parent
	return i
end

-- Moves a text object's text onto a VoxText label that sits above the skin (children draw over their parent's text),
-- and keeps it in step: code that sets btn.Text keeps working.
local function mirrorText(host: any, padX: number, lip: number, wantPixel: boolean, iconSpace: number)
	if host:FindFirstChild("VoxText") then
		return
	end
	-- The pixel font is wide: use it only when each letter gets about 12 px, else the round Fredoka stays readable.
	local w = (if host.Size.X.Scale == 0 then host.Size.X.Offset else host.AbsoluteSize.X) - 2 * padX - iconSpace
	local pixel = wantPixel and #host.Text > 0 and w / #host.Text >= 12
	local t: any = Instance.new("TextLabel")
	t.Name = "VoxText"
	t.BackgroundTransparency = 1
	t.Position = UDim2.new(0, padX + iconSpace, 0, 2)
	t.Size = UDim2.new(1, -2 * padX - iconSpace, 1, -lip - 4)
	t.ZIndex = 3
	t.Active = false
	t.TextScaled = true
	t.TextWrapped = true
	t.RichText = host.RichText
	t.TextXAlignment = host.TextXAlignment
	t.TextYAlignment = Enum.TextYAlignment.Center
	t.FontFace = if pixel then PIXEL else BODY
	local limit: any = Instance.new("UITextSizeConstraint")
	limit.Parent = t
	local stroke: any = Instance.new("UIStroke")
	stroke.Color = UISkin.Ink
	stroke.Thickness = 2
	stroke.Parent = t
	local function sync()
		t.Text = host.Text
		t.TextColor3 = host.TextColor3
		limit.MaxTextSize = math.max(14, math.floor(math.max(host.TextSize, 20) * (if pixel then 0.8 else 1)))
		limit.MinTextSize = 10
	end
	sync()
	host.TextTransparency = 1
	for _, c in host:GetChildren() do
		if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Contextual then
			c.Enabled = false
		end
	end
	host.TextStrokeTransparency = 1
	host:GetPropertyChangedSignal("Text"):Connect(sync)
	host:GetPropertyChangedSignal("TextColor3"):Connect(sync)
	host:GetPropertyChangedSignal("TextSize"):Connect(sync)
	t.Parent = host
end

-- The lobby's side buttons as square app tiles: the tinted voxel tile, a big picture and one short word under it.
-- Words set later by code (btn.Text or its Label child) follow. Returns false when the tile image is not uploaded.
local function railTile(btn: any): boolean
	local image = uri("tile")
	local cfg = UISkin.RailButton.Tile
	if image == nil then
		return false
	end
	stripBorder(btn)
	btn.Size = UDim2.fromOffset(cfg.Size, cfg.Size)
	btn.BackgroundTransparency = 1
	btn:SetAttribute("RailTile", true)
	if btn:IsA("TextButton") then
		btn.AutoButtonColor = false
		btn.TextTransparency = 1
		btn.TextStrokeTransparency = 1
	end
	for _, c in btn:GetChildren() do
		if c:IsA("UIStroke") or c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	local skin: any = Instance.new("ImageLabel")
	skin.Name = "VoxSkin"
	skin.BackgroundTransparency = 1
	skin.Image = image
	skin.ScaleType = Enum.ScaleType.Fit
	skin.Size = UDim2.fromScale(1, 1)
	skin.ZIndex = -2
	skin.Active = false
	skin.Parent = btn
	local fixed = cfg.Colors[btn.Name]
	local function tint()
		skin.ImageColor3 = fixed or btn.BackgroundColor3
	end
	tint()
	if fixed == nil then
		btn:GetPropertyChangedSignal("BackgroundColor3"):Connect(tint)
	end
	-- the picture
	local ic = btn:GetAttribute("VoxIcon") or UISkin.ButtonIcons[btn.Name]
	local pic: any = nil
	if ic then
		pic = VoxelUI.icon(ic, btn, math.floor(cfg.Size * cfg.IconShare), UDim2.new(0.5, 0, 0.42, 0), Vector2.new(0.5, 0.5))
	end
	-- the word: from the button's own text, or its Label child (hidden, kept for code that writes to it)
	local label: any = btn:FindFirstChild("Label")
	local source: any = if btn:IsA("TextButton") and btn.Text ~= "" then btn elseif label and label:IsA("TextLabel") then label else nil
	if label and label:IsA("TextLabel") then
		label.TextTransparency = 1
		label.TextStrokeTransparency = 1
		label:SetAttribute("VoxDone", "label")
	end
	local word: any = Instance.new("TextLabel")
	word.Name = "VoxText"
	word.BackgroundTransparency = 1
	word.AnchorPoint = Vector2.new(0.5, 1)
	word.Position = UDim2.new(0.5, 0, 1, -math.floor(cfg.Size * 0.14))
	word.Size = UDim2.new(1, -8, 0, cfg.TextSize + 4)
	word.FontFace = BODY
	word.TextScaled = true
	word.TextColor3 = Color3.new(1, 1, 1)
	word.ZIndex = 4
	word.Active = false
	local cap: any = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = cfg.TextSize
	cap.MinTextSize = 9
	cap.Parent = word
	local stroke: any = Instance.new("UIStroke")
	stroke.Color = UISkin.Ink
	stroke.Thickness = 2
	stroke.Parent = word
	local function sync()
		word.Text = if source then source.Text else ""
	end
	sync()
	if source then
		source:GetPropertyChangedSignal("Text"):Connect(sync)
	end
	word.Parent = btn
	btn:SetAttribute("VoxDone", "tile")
	-- feel: the picture wiggles on hover and the tile darkens while pressed
	btn.MouseEnter:Connect(function()
		if pic then
			pic.Rotation = -8
			game:GetService("TweenService"):Create(pic, TweenInfo.new(0.35, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		end
	end)
	btn.MouseButton1Down:Connect(function()
		local c = fixed or btn.BackgroundColor3
		skin.ImageColor3 = Color3.new(c.R * 0.75, c.G * 0.75, c.B * 0.75)
	end)
	btn.MouseButton1Up:Connect(tint)
	btn.MouseLeave:Connect(tint)
	return true
end

-- Voxel button. colour: a kit colour name, or nil to follow the button's BackgroundColor3 (also when code changes it).
function VoxelUI.button(btn: any, color: string?, iconName: string?)
	if uri("btn_teal") == nil or btn:GetAttribute("VoxDone") then
		return
	end
	siblingOrder(btn)
	stripBorder(btn)
	-- the lobby's side buttons: one size and one colour (Config/UISkin.RailButton)
	local rail = UISkin.RailButton.Names[btn.Name]
	local parent = btn.Parent
	if rail ~= nil and parent ~= nil and parent:IsA("LayerCollector") and railTile(btn) then
		return
	end
	if rail ~= nil and parent ~= nil and parent:IsA("LayerCollector") then
		btn.Size = UDim2.fromOffset(UISkin.RailButton.Size.X, UISkin.RailButton.Size.Y)
		if btn:IsA("TextButton") then
			btn.TextSize = UISkin.RailButton.TextSize
		end
		if rail and color == nil then
			color = UISkin.RailButton.Color
		end
	end
	local function apply()
		local name = color or btn:GetAttribute("VoxColor") or VoxelUI.colorName(btn.BackgroundColor3)
		VoxelUI.image("btn_" .. name, btn, UISkin.SliceScale.button)
	end
	apply()
	btn.BackgroundTransparency = 1
	if btn:IsA("TextButton") then
		btn.AutoButtonColor = false
	end
	if color == nil and btn:GetAttribute("VoxColor") == nil then
		btn:GetPropertyChangedSignal("BackgroundColor3"):Connect(apply)
	end
	btn:SetAttribute("VoxDone", "button")
	local ic = iconName or btn:GetAttribute("VoxIcon") or UISkin.ButtonIcons[btn.Name]
	local ownText = btn:IsA("TextButton") and btn.Text ~= ""
	-- some buttons keep their words on a child TextLabel named Label (the DogHUD Sprint/Grab/Toss buttons)
	local label: any = btn:FindFirstChild("Label")
	local labelText = not ownText and label ~= nil and label:IsA("TextLabel") and label.Text ~= ""
	local hasText = ownText or labelText
	local h = if btn.Size.Y.Scale == 0 then btn.Size.Y.Offset else math.max(btn.AbsoluteSize.Y, 40)
	local iconSize = math.floor(h * (if hasText then 0.58 else 0.66))
	if ic then
		if hasText then
			VoxelUI.icon(ic, btn, iconSize, UDim2.new(0, 8, 0.5, -3), Vector2.new(0, 0.5))
		else
			VoxelUI.icon(ic, btn, iconSize, UDim2.new(0.5, 0, 0.5, -3), Vector2.new(0.5, 0.5))
		end
		if labelText then
			-- the icon sat in the middle of the words ("Sp-icon-nt", v135 review): the words move right of the icon
			label.Position = UDim2.new(0, iconSize + 12, 0, 0)
			label.Size = UDim2.new(1, -(iconSize + 16), 1, -6)
			label.ZIndex = 4
			label.FontFace = BODY -- button words are never the pixel font (the label restyle would give big ones that)
			label:SetAttribute("VoxDone", "label")
			if not label.TextScaled then
				local cap: any = Instance.new("UITextSizeConstraint")
				cap.MaxTextSize = math.max(label.TextSize, 14)
				cap.MinTextSize = 10
				cap.Parent = label
				label.TextScaled = true
			end
		end
	end
	if btn:IsA("TextButton") then
		mirrorText(btn, 8, 8, false, if ic and ownText then iconSize + 4 else 0)
	end
	-- press feedback (the skin darkens while held)
	local skin = btn:FindFirstChild("VoxSkin")
	btn.MouseEnter:Connect(function()
		if skin then
			skin.ImageColor3 = Color3.fromRGB(255, 255, 255)
			skin.ImageTransparency = 0
		end
	end)
	btn.MouseButton1Down:Connect(function()
		local s = btn:FindFirstChild("VoxSkin")
		if s then
			s.ImageColor3 = Color3.fromRGB(190, 190, 205)
		end
	end)
	local function up()
		local s = btn:FindFirstChild("VoxSkin")
		if s then
			s.ImageColor3 = Color3.new(1, 1, 1)
		end
	end
	btn.MouseButton1Up:Connect(up)
	btn.MouseLeave:Connect(up)
end

-- A bar: `track` gets the stone groove, its child Fill gets the lit fill (tinted with its colour).
function VoxelUI.bar(track: any)
	if uri("bar_track") == nil then
		return
	end
	surface(track, "bar_track", UISkin.SliceScale.bar)
	local fill = track:FindFirstChild("Fill")
	if fill and fill:IsA("Frame") then
		stripBorder(fill)
		local tint = fill.BackgroundColor3
		fill.BackgroundTransparency = 1
		local img = VoxelUI.image("bar_fill", fill, UISkin.SliceScale.bar)
		if img then
			img.ImageColor3 = tint
			fill:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
				img.ImageColor3 = fill.BackgroundColor3
			end)
		end
		fill:SetAttribute("VoxDone", "fill")
	end
end

-- The gold-rimmed title plate that sits on a panel's top edge, with an optional icon. Returns the plate.
function VoxelUI.titlePlate(parent: any, text: string, iconName: string?, width: number?): any
	local w = width or 340
	local plate: any = Instance.new("Frame")
	plate.Name = "TitlePlate"
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.Position = UDim2.new(0.5, 0, 0, 2)
	plate.Size = UDim2.fromOffset(w, 56)
	plate.BackgroundColor3 = Color3.fromRGB(90, 46, 153)
	plate.ZIndex = 5
	plate:SetAttribute("Vox", "none")
	plate.Parent = parent
	if uri("title") then
		plate.BackgroundTransparency = 1
		local img = VoxelUI.image("title", plate, UISkin.SliceScale.title)
		if img then
			img.ZIndex = 5
		end
	end
	local pad = 12
	if iconName then
		local i = VoxelUI.icon(iconName, plate, 46, UDim2.new(0, 6, 0.5, -2), Vector2.new(0, 0.5))
		if i then
			i.ZIndex = 6
			pad = 56
		end
	end
	local l: any = Instance.new("TextLabel")
	l.Name = "Text"
	l.BackgroundTransparency = 1
	l.Position = UDim2.new(0, pad, 0, 4)
	l.Size = UDim2.new(1, -pad - 12, 1, -12)
	l.FontFace = PIXEL
	l.TextScaled = true
	l.Text = text
	l.TextColor3 = UISkin.TitleText
	l.ZIndex = 6
	local c: any = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 22
	c.Parent = l
	local s: any = Instance.new("UIStroke")
	s.Color = UISkin.Ink
	s.Thickness = 2
	s.Parent = l
	l.Parent = plate
	return plate
end

-- Text style: big labels and titles get the pixel font.
local function restyleLabel(l: any)
	if l:GetAttribute("VoxDone") or OWN[l.Name] then
		return
	end
	l:SetAttribute("VoxDone", "label")
	if l.Name == "Title" or l.TextSize >= 30 then
		l.FontFace = PIXEL
		l.TextSize = math.floor(l.TextSize * 0.75)
		if l.Name == "Title" then
			l.TextColor3 = UISkin.TitleText
		end
	end
	if l.TextStrokeTransparency < 1 then
		l.TextStrokeColor3 = UISkin.Ink
	end
	if l.BackgroundTransparency < 0.6 and uri("chip") then
		-- a label with a background (a counter, a chip): plate behind, text mirrored on top
		stripBorder(l)
		l.BackgroundTransparency = 1
		VoxelUI.image("chip", l, UISkin.SliceScale.chip)
		mirrorText(l, 10, 0, false, 0)
	end
end

local function isTopLevel(o: any): boolean
	local p = o.Parent
	return p ~= nil and p:IsA("LayerCollector")
end

local function offsetSize(o: any): Vector2
	local s = o.Size
	local abs = o.AbsoluteSize
	return Vector2.new(if s.X.Scale == 0 then s.X.Offset else abs.X, if s.Y.Scale == 0 then s.Y.Offset else abs.Y)
end

-- Skins one object by its attributes, name and shape.
function VoxelUI.skinOne(inst: any)
	local o: any = inst
	local isGui: boolean = o:IsA("GuiObject")
	if not isGui or OWN[o.Name] or o:GetAttribute("VoxDone") then
		return
	end
	local forced = o:GetAttribute("Vox")
	if forced == "none" then
		return
	end
	-- skip anything under an opted-out frame
	local a: any = o.Parent
	while a ~= nil do
		if a:GetAttribute("Vox") == "none" then
			return
		end
		if a:IsA("LayerCollector") then
			if ROBLOX_GUIS[a.Name] then
				return -- Roblox's own screens (the phone thumbstick and jump button): never paint them (v135 review F1)
			end
			break
		end
		a = a.Parent
	end
	local isTextButton: boolean = o:IsA("TextButton")
	local isImageButton: boolean = o:IsA("ImageButton")
	local isLabel: boolean = o:IsA("TextLabel")
	local isFrame: boolean = o:IsA("Frame")
	local isScroll: boolean = o:IsA("ScrollingFrame")
	if forced == "panel" then
		VoxelUI.panel(o)
	elseif forced == "card" then
		VoxelUI.card(o)
	elseif forced == "chip" then
		VoxelUI.chip(o)
		if isLabel then
			mirrorText(o, 10, 0, false, 0) -- the plate is a child, so it covers the label's own text: mirror the text on top (the night tips were blank chips)
		end
	elseif forced == "bar" then
		VoxelUI.bar(o)
	elseif forced == "button" or isTextButton or (isImageButton and o.Image == "") then
		VoxelUI.button(o)
	elseif isLabel then
		restyleLabel(o)
	elseif isFrame then
		if o.Name == "Fill" then
			return -- the bar does it
		end
		if o:FindFirstChild("Fill") then
			VoxelUI.bar(o)
			return
		end
		if o.BackgroundTransparency >= 0.85 then
			return
		end
		if o.Size.X.Scale >= 0.99 and o.Size.Y.Scale >= 0.99 then
			return -- full-screen tints and covers
		end
		local size = offsetSize(o)
		if isTopLevel(o) then
			if size.X >= UISkin.WindowMinSize.X and size.Y >= UISkin.WindowMinSize.Y then
				VoxelUI.panel(o)
			else
				VoxelUI.chip(o)
			end
		else
			VoxelUI.card(o)
		end
	elseif isScroll then
		o.ScrollBarImageColor3 = Color3.fromRGB(60, 255, 208)
		o:SetAttribute("VoxDone", "scroll")
	end
end

-- Skins everything under root now and whatever is added later (deferred, so creators finish setting properties).
function VoxelUI.auto(root: any)
	if not VoxelUI.ready() then
		return
	end
	for _, d: any in root:GetDescendants() do
		local isGui: boolean = d:IsA("GuiObject")
		if isGui then
			VoxelUI.skinOne(d)
		end
	end
	root.DescendantAdded:Connect(function(d: any)
		local isGui: boolean = d:IsA("GuiObject")
		if isGui and not OWN[d.Name] then
			task.defer(function()
				if d.Parent then
					VoxelUI.skinOne(d)
				end
			end)
		end
	end)
end

return VoxelUI
