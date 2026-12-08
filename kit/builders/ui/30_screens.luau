--!strict
-- kit/builders/ui/30_screens.luau: house panel screens, part 1 (Shop, Inventory). Part 2 is 31_screens.luau (split
-- to stay under ~1,200 instances per execute_luau call). Run in Studio EDIT mode, ONE execute_luau call, save.
-- Idempotent: rebuilds StarterGui.Shop and StarterGui.Inventory (D14: no suffix), each
-- Enabled = false, DisplayOrder 10, CoreUISafeInsets: Holder (AutoScale) > Panel (Pop) > Header + Body.Content.
-- Lists start empty except rows marked Preview = true (cloned from ReplicatedStorage.UITemplates when 20_templates
-- has run; the runtime deletes Preview rows before filling). Run order: 10_hud -> 20_templates -> 30_screens.
--
-- Shop          generic (ShopController + Shared/UI/ShopRules fill it at runtime): header Title, Restock (hidden;
--               a genre tab sets it), Odds (Info, hidden; shown only for a tab with random items), Close · Tabs
--               (attribute Tab + a Sun `Selected` bar): Stock (hidden until a genre kit registers it, e.g. SimKit's
--               restock), Featured, Passes, Currency (label = Config/Economy.Currency at runtime) · List (ShopCard
--               rows). Preview rows are neutral and deleted at runtime.
-- Inventory     header: Title, Counter ("14 / 120"), Close · Tabs (Items, Index) + Search · Grid (InventorySlot) ·
--               Toolbar (Equip Best, Rarity sort) · IndexBar (milestone, Index tab only)

-- >>> UI_LIB BEGIN (canonical copy in kit/builders/ui/00_ui_lib.luau; sync with kit/builders/tools/sync_ui_lib.py)
local FREDOKA = "rbxasset://fonts/families/FredokaOne.json"
local BUILDER_SANS = "rbxasset://fonts/families/BuilderSans.json"

local T = {
	Money = "5BE32D", Sky = "2F9BFF", Berry = "E8384F", Tangerine = "FF9A1F", Grape = "B347F0", Sun = "FFC928",
	Night = "1C1D33", NightSoft = "2A2C4A", Ink = "0C0C0C", White = "FFFFFF", Blocked = "6C6F8C", Guide = "2BFF2B",
	PanelBody = "08120A", MoneyBright = "AAFF28",
	Rarity = {
		Common = "B8B8B8", Uncommon = "5BE32D", Rare = "2F9BFF", Epic = "B347F0", Legendary = "FFC928",
		Mythic = "FF4F9A", Secret = "14141F", Divine = "FFF1A8", Eternal = "9AF0FF",
	} :: { [string]: string },
	Buttons = {
		Buy = { fill = "96F546", grad = "0 FFFFFF, 0.8 A6C9AF, 1 5D9C6D", stroke = "0C0C0C", thick = 3, transp = 0, corner = 8, studs = 0.6 },
		Robux = { fill = "F546E6", grad = "0 FFFFFF, 0.8 C9C3CE, 1 9C92A6", stroke = "0C0C0C", thick = 3, transp = 0, corner = 8, studs = 0.6 },
		Info = { fill = "3CBEFF", grad = "0 FFFFFF, 0.8 8AB5E1, 1 2B79C8", stroke = "2A2C4A", thick = 2.5, transp = 0.15, corner = 6, studs = 0.8 },
		Close = { fill = "FF5F50", grad = "0 FFFFFF, 0.8 D09096, 1 AA3640", stroke = "2A2C4A", thick = 2.5, transp = 0.15, corner = 6, studs = 0.6 },
		HudMenu = { fill = "5AF066", grad = "0 FFFFFF, 0.45 FFFFFF, 0.55 5AF066, 1 109B00", stroke = "2A2C4A", thick = 2.5, transp = 0.15, corner = 12, studs = 0.6 },
		Sky = { fill = "3CBEFF", grad = "0 FFFFFF, 0.8 8AB5E1, 1 2B79C8", stroke = "0C0C0C", thick = 3, transp = 0, corner = 8, studs = 0.6 },
		Berry = { fill = "FF5F50", grad = "0 FFFFFF, 0.8 D09096, 1 AA3640", stroke = "0C0C0C", thick = 3, transp = 0, corner = 8, studs = 0.6 },
		Sun = { fill = "FFD84A", grad = "0 FFFFFF, 0.8 E6D3A6, 1 B8862E", stroke = "0C0C0C", thick = 3, transp = 0, corner = 8, studs = 0.6 },
		Grape = { fill = "C46BFF", grad = "0 FFFFFF, 0.8 C9B6DC, 1 7E4FA8", stroke = "0C0C0C", thick = 3, transp = 0, corner = 8, studs = 0.6 },
	} :: { [string]: any },
	Studs = "rbxassetid://107654035908855", StudsTile = 96,
	Stripes = "rbxassetid://118546248999619", StripesTile = 240,
	Panel = { header = 84, fill = "96FF32", stroke = 4, studs = 0.6, title = 52, body = "08120A", stripes = 0.93, rim = 2.5, corner = 12 },
	StrokeRatio = 0.09,
	Tap = 80, -- D4 house default touch target at the 1280x720 reference (renders >= 44 px at the 0.62 clamp)
	TapMin = 72, -- D4 floor
	TextMin = 22, -- reference px; x0.62 = 14 px on a 667x375 phone (Bible 23)
	Roles = { Title = 52, Header = 36, Button = 32, Money = 60, Body = 26, Caption = 22 } :: { [string]: number },
	DisplayOrder = { HUD = 0, Panels = 10, Popups = 20, Toasts = 30, Tutorial = 40 },
	Zones = {
		CurrencyStack = { 0.012, 0.02, 0, 0 }, LeftRail = { 0.012, 0.53, 0, 1 }, RightRail = { 0.988, 0.45, 1, 0.5 },
		TopCenterChips = { 0.5, 0.02, 0.5, 0 }, ToastStack = { 0.5, 0.19, 0.5, 0 }, GoalBar = { 0.5, 0.86, 0.5, 1 },
	} :: { [string]: { number } },
}

local UI = { count = 0, builder = "?" }

function UI.color(key: string): Color3
	return Color3.fromHex(T[key] or T.Rarity[key] or key)
end

function UI.shade(color: Color3, k: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), k)
end

function UI.new(class: string, parent: Instance?, props: { [string]: any }?): any
	local inst: any = Instance.new(class)
	local p: { [string]: any } = props or {}
	if p.Name then
		inst.Name = p.Name
	end
	for k, v in p do
		if k ~= "Name" and k ~= "Parent" then
			inst[k] = v
		end
	end
	inst.Parent = parent
	UI.count += 1
	return inst
end

function UI.clone(template: Instance, parent: Instance, name: string?): any
	local copy: any = template:Clone()
	if name then
		copy.Name = name
	end
	copy.Parent = parent
	UI.count += 1 + #copy:GetDescendants()
	return copy
end

function UI.folder(parent: Instance, name: string): any
	local existing: any = parent:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	if existing ~= nil then
		(existing :: any):Destroy() -- wrong class: replace it
	end
	return UI.new("Folder", parent, { Name = name })
end

function UI.replace(parent: Instance, name: string)
	local existing: any = parent:FindFirstChild(name)
	if existing == nil then
		return
	end
	if existing:GetAttribute("KitBuilder") == nil then
		local backups = UI.folder(game:GetService("ServerStorage"), "UIBackup")
		local backupName = `{name}_Before_KitBuilder_{os.date("%Y-%m-%d")}`
		if backups:FindFirstChild(backupName) == nil then
			local copy = existing:Clone()
			copy.Name = backupName
			copy.Parent = backups
		end
	end
	(existing :: any):Destroy()
end

function UI.mark(inst: Instance)
	inst:SetAttribute("KitBuilder", UI.builder)
end

function UI.corner(parent: Instance, px: number | string): any
	local radius = if px == "pill" then UDim.new(0.5, 0) else UDim.new(0, px :: number)
	return UI.new("UICorner", parent, { Name = "Corner", CornerRadius = radius })
end

function UI.stroke(parent: Instance, thickness: number, colorKey: string?, transparency: number?): any
	return UI.new("UIStroke", parent, {
		Name = "Outline",
		Color = UI.color(colorKey or "Ink"),
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

function UI.gradient(parent: Instance, spec: string, name: string?): any
	local seq: { any } = {}
	for _, part in string.split(spec, ",") do
		local t, hexColor = string.match(part, "([%d%.]+)%s+(%x+)")
		assert(t ~= nil and hexColor ~= nil, `[ui_lib] bad gradient spec "{spec}"`)
		table.insert(seq, (ColorSequenceKeypoint.new(tonumber(t) :: number, Color3.fromHex(hexColor))))
	end
	return UI.new("UIGradient", parent, { Name = name or "Shade", Rotation = 90, Color = ColorSequence.new(seq) })
end

function UI.texture(parent: Instance, kind: string, transparency: number, cornerPx: number | string?): any
	local isStuds = kind == "Studs"
	local tile = if isStuds then T.StudsTile else T.StripesTile
	local img = UI.new("ImageLabel", parent, {
		Name = kind,
		Image = if isStuds then T.Studs else T.Stripes,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(tile, tile),
		ImageTransparency = transparency,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	})
	if cornerPx then
		UI.corner(img, cornerPx)
	end
	return img
end

function UI.pad(parent: Instance, px: number): any
	local u = UDim.new(0, px)
	return UI.new("UIPadding", parent, { Name = "Padding", PaddingLeft = u, PaddingRight = u, PaddingTop = u, PaddingBottom = u })
end

function UI.list(parent: Instance, horizontal: boolean, gap: number?, align: string?): any
	return UI.new("UIListLayout", parent, {
		Name = "Layout",
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = if align == "Left" then Enum.HorizontalAlignment.Left
			elseif align == "Right" then Enum.HorizontalAlignment.Right
			else Enum.HorizontalAlignment.Center,
		VerticalAlignment = if horizontal then Enum.VerticalAlignment.Center else Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, gap or 8),
	})
end

function UI.label(parent: Instance, name: string, text: string, role: string?, props: { [string]: any }?): any
	local r = role or "Body"
	local size = (props and props.TextSize) or T.Roles[r] or T.Roles.Body
	assert(size >= T.TextMin, `[ui_lib] {name}: text {size} px < {T.TextMin} px reference minimum`)
	local isMoney = r == "Money"
	local base: { [string]: any } = {
		Name = name,
		Text = text,
		FontFace = Font.new(if isMoney then BUILDER_SANS else FREDOKA, if isMoney then Enum.FontWeight.Heavy elseif r == "Body" or r == "Caption" then Enum.FontWeight.SemiBold else Enum.FontWeight.Bold),
		TextSize = size,
		TextColor3 = UI.color("White"),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		TextWrapped = true,
		ZIndex = 2,
	}
	for k, v in (props or {}) :: { [string]: any } do
		base[k] = v
	end
	local label = UI.new("TextLabel", parent, base)
	UI.new("UIStroke", label, {
		Name = "TextStroke",
		Color = UI.color("Ink"),
		Thickness = math.floor(size * T.StrokeRatio * 10 + 0.5) / 10,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
	return label
end

function UI.button(parent: Instance, name: string, variant: string, text: string, w: number, h: number, props: { [string]: any }?): any
	local recipe = T.Buttons[variant]
	assert(recipe ~= nil, `[ui_lib] unknown button variant {variant}`)
	assert(math.min(w, h) >= T.TapMin, `[ui_lib] {name}: {w}x{h} is under the {T.TapMin} px touch target (D4)`)
	local base: { [string]: any } = {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.fromHex(recipe.fill),
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(w, h),
		Selectable = true,
	}
	for k, v in (props or {}) :: { [string]: any } do
		base[k] = v
	end
	local b = UI.new("TextButton", parent, base)
	b:SetAttribute("Variant", variant)
	UI.corner(b, recipe.corner)
	UI.stroke(b, recipe.thick, recipe.stroke, recipe.transp)
	UI.gradient(b, recipe.grad)
	UI.texture(b, "Studs", recipe.studs, recipe.corner)
	UI.new("UIScale", b, { Name = "Press" })
	if text ~= "" then
		local size = if variant == "Close" then 40 else math.max(T.TextMin, math.min(T.Roles.Button, math.floor(h * 0.42)))
		UI.label(b, "Label", text, "Button", { TextSize = size, Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0) })
	end
	return b
end

function UI.cluster(parent: Instance, name: string, zone: { number }, w: number, h: number, touchSize: number?): any
	local f = UI.new("Frame", parent, {
		Name = name,
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(zone[1], zone[2]),
		AnchorPoint = Vector2.new(zone[3], zone[4]),
		Size = UDim2.fromOffset(w, h),
	})
	UI.new("UIScale", f, { Name = "AutoScale" })
	if touchSize then
		f:SetAttribute("TouchSize", touchSize)
	end
	return f
end

function UI.screen(name: string, displayOrder: number, enabled: boolean, backdrop: boolean?): any
	local StarterGui = game:GetService("StarterGui")
	UI.replace(StarterGui, name)
	local gui = UI.new("ScreenGui", nil, {
		Name = name,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = if backdrop then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.CoreUISafeInsets,
		SafeAreaCompatibility = Enum.SafeAreaCompatibility.None,
		ClipToDeviceSafeArea = true,
		DisplayOrder = displayOrder,
		Enabled = enabled,
	})
	UI.mark(gui)
	gui:SetAttribute("KitEnabled", enabled) -- 99_preview restores this
	gui.Parent = StarterGui
	return gui
end

local function blob(parent: Instance, name: string, x: number, y: number, w: number, h: number, colorKey: string, round: number?, rot: number?, outline: number?): any
	local f = UI.new("Frame", parent, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		BackgroundColor3 = UI.color(colorKey),
		BorderSizePixel = 0,
		Rotation = rot or 0,
	})
	if round then
		UI.new("UICorner", f, { Name = "Corner", CornerRadius = UDim.new(round, 0) })
	end
	if outline and outline > 0 then
		UI.stroke(f, outline)
	end
	return f
end

function UI.glyph(parent: Instance, kind: string, px: number, props: { [string]: any }?): any
	local base: { [string]: any } = { Name = "Glyph", BackgroundTransparency = 1, Size = UDim2.fromOffset(px, px), ZIndex = 2 }
	for k, v in (props or {}) :: { [string]: any } do
		base[k] = v
	end
	local g = UI.new("Frame", parent, base)
	g:SetAttribute("Glyph", kind)
	local o = if px >= 48 then 3 else 2
	if kind == "Coin" then
		blob(g, "Rim", 0.5, 0.5, 0.92, 0.92, "Sun", 0.5, 0, o)
		blob(g, "Face", 0.5, 0.5, 0.56, 0.56, "E0A21C", 0.5)
		blob(g, "Shine", 0.34, 0.3, 0.16, 0.16, "FFF3C4", 0.5)
	elseif kind == "Gift" then
		blob(g, "Box", 0.5, 0.64, 0.76, 0.54, "Berry", 0.12, 0, o)
		blob(g, "Lid", 0.5, 0.4, 0.88, 0.2, "FF6B7E", 0.1, 0, o)
		blob(g, "Ribbon", 0.5, 0.6, 0.16, 0.66, "Sun")
		blob(g, "BowL", 0.38, 0.2, 0.2, 0.2, "Sun", 0.3, 45, 2)
		blob(g, "BowR", 0.62, 0.2, 0.2, 0.2, "Sun", 0.3, 45, 2)
	elseif kind == "Basket" then
		blob(g, "Handle", 0.5, 0.42, 0.56, 0.6, "Ink", 0.5).BackgroundTransparency = 1
		UI.stroke(g:FindFirstChild("Handle") :: Instance, o + 1)
		blob(g, "Body", 0.5, 0.66, 0.86, 0.46, "White", 0.18, 0, o)
		blob(g, "Slat1", 0.36, 0.66, 0.06, 0.3, "Ink")
		blob(g, "Slat2", 0.64, 0.66, 0.06, 0.3, "Ink")
	elseif kind == "Bag" then
		blob(g, "Body", 0.5, 0.58, 0.66, 0.74, "Tangerine", 0.3, 0, o)
		blob(g, "Flap", 0.5, 0.36, 0.66, 0.24, "D97A10", 0.25, 0, o)
		blob(g, "Pocket", 0.5, 0.74, 0.4, 0.22, "FFC06B", 0.25, 0, 2)
	elseif kind == "Book" then
		blob(g, "Cover", 0.5, 0.5, 0.7, 0.86, "Sky", 0.12, 0, o)
		blob(g, "Pages", 0.56, 0.5, 0.5, 0.72, "White", 0.08)
		blob(g, "Spine", 0.2, 0.5, 0.08, 0.86, "1C5FB0")
	elseif kind == "Tag" then
		blob(g, "Tag", 0.5, 0.5, 0.62, 0.62, "Sun", 0.2, 45, o)
		blob(g, "Hole", 0.38, 0.38, 0.14, 0.14, "Night", 0.5)
	elseif kind == "Gear" then
		blob(g, "ToothA", 0.5, 0.5, 0.92, 0.24, "White", 0.2, 0, o)
		blob(g, "ToothB", 0.5, 0.5, 0.92, 0.24, "White", 0.2, 60, o)
		blob(g, "ToothC", 0.5, 0.5, 0.92, 0.24, "White", 0.2, 120, o)
		blob(g, "Ring", 0.5, 0.5, 0.66, 0.66, "White", 0.5, 0, o)
		blob(g, "Hole", 0.5, 0.5, 0.28, 0.28, "Night", 0.5)
	elseif kind == "Eye" then
		blob(g, "White", 0.5, 0.5, 0.9, 0.52, "White", 0.5, 0, o)
		blob(g, "Iris", 0.5, 0.5, 0.36, 0.36, "Sky", 0.5)
		blob(g, "Pupil", 0.5, 0.5, 0.16, 0.16, "Ink", 0.5)
	elseif kind == "Plus" then
		blob(g, "Bar1", 0.5, 0.5, 0.7, 0.2, "White", 0.3, 0, o)
		blob(g, "Bar2", 0.5, 0.5, 0.2, 0.7, "White", 0.3, 0, o)
		blob(g, "Join", 0.5, 0.5, 0.2, 0.2, "White")
	elseif kind == "Crown" then
		blob(g, "Band", 0.5, 0.7, 0.8, 0.3, "Sun", 0.1, 0, o)
		blob(g, "PeakL", 0.24, 0.42, 0.26, 0.26, "Sun", 0.1, 45, o)
		blob(g, "PeakM", 0.5, 0.36, 0.3, 0.3, "Sun", 0.1, 45, o)
		blob(g, "PeakR", 0.76, 0.42, 0.26, 0.26, "Sun", 0.1, 45, o)
		blob(g, "Cover", 0.5, 0.66, 0.74, 0.24, "Sun")
		blob(g, "Gem", 0.5, 0.68, 0.14, 0.14, "Berry", 0.5, 0, 2)
	elseif kind == "Check" then
		blob(g, "Short", 0.34, 0.6, 0.16, 0.42, "Money", 0.3, -45, o)
		blob(g, "Long", 0.6, 0.46, 0.16, 0.74, "Money", 0.3, 40, o)
	elseif kind == "Lock" then
		blob(g, "Shackle", 0.5, 0.36, 0.5, 0.5, "Ink", 0.5).BackgroundTransparency = 1
		UI.stroke(g:FindFirstChild("Shackle") :: Instance, o + 1, "Blocked")
		blob(g, "Body", 0.5, 0.64, 0.7, 0.5, "Sun", 0.15, 0, o)
		blob(g, "Key", 0.5, 0.62, 0.12, 0.2, "Night", 0.5)
	end
	return g
end

function UI.icon(parent: Instance, key: string, glyph: string, px: number, props: { [string]: any }?): any
	local base: { [string]: any } = { Name = "IconSlot", BackgroundTransparency = 1, Size = UDim2.fromOffset(px, px), ZIndex = 2 }
	for k, v in (props or {}) :: { [string]: any } do
		base[k] = v
	end
	local slot = UI.new("Frame", parent, base)
	UI.glyph(slot, glyph, px)
	local img = UI.new("ImageLabel", slot, { Name = "Icon", BackgroundTransparency = 1, Image = "", Size = UDim2.fromScale(1, 1), ZIndex = 3, ScaleType = Enum.ScaleType.Fit })
	img:SetAttribute("IconKey", key)
	return slot
end

function UI.panel(parent: Instance, title: string, w: number, h: number, headerHex: string?, opts: { [string]: any }?): (any, any, any)
	local o: { [string]: any } = opts or {}
	local hp = T.Panel
	local fill = headerHex or hp.fill
	local panel = UI.new("Frame", parent, {
		Name = "Panel",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(w, h),
	})
	UI.new("UIScale", panel, { Name = "Pop" })
	local body = UI.new("Frame", panel, {
		Name = "Body",
		BackgroundColor3 = Color3.fromHex(hp.body),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, hp.header - 8),
		Size = UDim2.new(1, 0, 1, -(hp.header - 8)),
		ZIndex = 1,
	})
	UI.corner(body, hp.corner)
	UI.stroke(body, hp.rim, fill)
	UI.texture(body, "Stripes", hp.stripes, hp.corner)
	local content = UI.new("Frame", body, { Name = "Content", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	UI.new("UIPadding", content, { Name = "Padding", PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16), PaddingTop = UDim.new(0, 20), PaddingBottom = UDim.new(0, 16) })
	local header = UI.new("Frame", panel, {
		Name = "Header",
		BackgroundColor3 = Color3.fromHex(fill),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, hp.header),
		ZIndex = 3,
	})
	UI.corner(header, hp.corner)
	UI.stroke(header, hp.stroke)
	UI.gradient(header, "0 FFFFFF, 0.75 D1D1D1, 1 999999") -- tint = lift 0.18, shade = 0.40
	UI.texture(header, "Studs", hp.studs, hp.corner)
	local titleWidth = o.titleWidth or 360
	UI.label(header, "Title", title, "Title", {
		TextXAlignment = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(24, 0),
		Size = UDim2.new(0, titleWidth, 1, 0),
		TextWrapped = false,
	})
	local actions = UI.new("Frame", header, {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.new(1, -(titleWidth + 36), 0, 72),
		ZIndex = 3,
	})
	UI.list(actions, true, 8, "Right")
	if o.close ~= false then
		local close = UI.button(actions, "Close", "Close", "X", 72, 72, { LayoutOrder = 100 })
		close:SetAttribute("Gamepad", "B")
	end
	return panel, header, body
end

function UI.panelScreen(name: string, title: string, w: number, h: number, headerHex: string?, opts: { [string]: any }?): (any, any, any, any)
	local gui = UI.screen(name, T.DisplayOrder.Panels, false)
	local holder = UI.cluster(gui, "Holder", { 0.5, 0.5, 0.5, 0.5 }, w, h, T.TapMin)
	holder:SetAttribute("Hud", false)
	local panel, header, body = UI.panel(holder, title, w, h, headerHex, opts)
	return gui, panel, header, body
end

function UI.chip(parent: Instance, name: string, text: string, dotKey: string?, w: number?): any
	local chip = UI.new("Frame", parent, {
		Name = name,
		BackgroundColor3 = UI.color("Night"),
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(w or 200, 48),
	})
	UI.corner(chip, "pill")
	UI.stroke(chip, 2.5)
	local x = 18
	if dotKey then
		local dot = blob(chip, "Dot", 0, 0.5, 0, 0, dotKey, 0.5, 0, 2)
		dot.Size = UDim2.fromOffset(22, 22)
		dot.Position = UDim2.new(0, 26, 0.5, 0)
		x = 44
	end
	UI.label(chip, "Label", text, "Caption", {
		TextSize = 24,
		Position = UDim2.fromOffset(x, 0),
		Size = UDim2.new(1, -(x + 14), 1, 0),
		TextXAlignment = if dotKey then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
	})
	return chip
end

function UI.progress(parent: Instance, name: string, w: number, h: number, fillKey: string, text: string, progress: number): any
	local track = UI.new("Frame", parent, { Name = name, BackgroundColor3 = UI.color("Night"), BorderSizePixel = 0, Size = UDim2.fromOffset(w, h) })
	UI.corner(track, "pill")
	UI.stroke(track, 3)
	local fill = UI.new("Frame", track, { Name = "Fill", BackgroundColor3 = UI.color(fillKey), BorderSizePixel = 0, Size = UDim2.fromScale(progress, 1) })
	UI.corner(fill, "pill")
	UI.gradient(fill, "0 FFFFFF, 0.7 D9D9D9, 1 A6A6A6")
	UI.texture(fill, "Studs", 0.6, "pill")
	UI.label(track, "Label", text, "Caption", { TextSize = math.max(T.TextMin, math.floor(h * 0.6)), ZIndex = 3 })
	return track
end

function UI.card(parent: Instance, name: string, rarity: string, w: number, h: number, itemName: string): any
	local secret = rarity == "Secret"
	local hexFill = T.Rarity[rarity] or T.Rarity.Common
	local card = UI.new("Frame", parent, { Name = name, BackgroundColor3 = Color3.fromHex(hexFill), BorderSizePixel = 0, Size = UDim2.fromOffset(w, h) })
	card:SetAttribute("Rarity", rarity)
	UI.corner(card, 12)
	UI.stroke(card, 3, if secret then "White" else "Ink")
	if not secret then
		UI.gradient(card, "0 FFFFFF, 1 AAAABE")
	end
	UI.texture(card, "Studs", if secret then 0.85 else 0.6, 12)
	local inner = UI.new("Frame", card, { Name = "InnerEdge", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.new(1, -12, 1, -12), ZIndex = 2 })
	UI.corner(inner, 8)
	UI.stroke(inner, 3.5, if secret then "White" else hexFill, 0.35)
	local ringSize = math.min(h - 70, w - 24)
	local ring = blob(card, "IconRing", 0.5, 0, 0, 0, "White", 0.5)
	ring.Size = UDim2.fromOffset(ringSize, ringSize)
	ring.Position = UDim2.new(0.5, 0, 0, 12 + ringSize / 2)
	ring.BackgroundTransparency = if secret then 0.85 else 0.35
	ring.ZIndex = 2
	local icon = UI.new("ImageLabel", ring, { Name = "Icon", BackgroundTransparency = 1, Image = "", Size = UDim2.fromScale(0.8, 0.8), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 3, ScaleType = Enum.ScaleType.Fit })
	icon:SetAttribute("IconKey", "")
	UI.label(card, "ItemName", itemName, "Caption", { TextSize = 24, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -34), Size = UDim2.new(1, -16, 0, 28), ZIndex = 3 })
	UI.rarityTag(card, rarity, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), ZIndex = 3 })
	return card
end

function UI.rarityTag(parent: Instance, rarity: string, props: { [string]: any }?): any
	local secret = rarity == "Secret"
	local base: { [string]: any } = { Name = "RarityTag", BackgroundColor3 = Color3.fromHex(T.Rarity[rarity] or T.Rarity.Common), BorderSizePixel = 0, Size = UDim2.fromOffset(132, 30) }
	for k, v in (props or {}) :: { [string]: any } do
		base[k] = v
	end
	local tag = UI.new("Frame", parent, base)
	tag:SetAttribute("Rarity", rarity)
	UI.corner(tag, "pill")
	UI.stroke(tag, 2.5, if secret then "White" else "Ink")
	UI.label(tag, "Label", rarity, "Caption", { TextSize = 22, ZIndex = (base.ZIndex or 2) + 1 })
	return tag
end

function UI.slot(parent: Instance, name: string, px: number, rarity: string?): any
	local s = UI.new("TextButton", parent, { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = UI.color("NightSoft"), BorderSizePixel = 0, Size = UDim2.fromOffset(px, px), Selectable = true })
	UI.corner(s, 12)
	UI.stroke(s, 3)
	UI.texture(s, "Studs", 0.85, 12)
	UI.new("UIScale", s, { Name = "Press" })
	local rim = UI.new("Frame", s, { Name = "Rim", BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = 2 })
	UI.corner(rim, 9)
	UI.stroke(rim, 3, rarity or "Common")
	local icon = UI.new("ImageLabel", s, { Name = "Icon", BackgroundTransparency = 1, Image = "", Position = UDim2.fromScale(0.12, 0.08), Size = UDim2.fromScale(0.76, 0.76), ZIndex = 3, ScaleType = Enum.ScaleType.Fit })
	icon:SetAttribute("IconKey", "")
	UI.label(s, "Count", "x1", "Caption", { TextSize = 24, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -4), Size = UDim2.fromOffset(60, 28), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4 })
	if rarity then
		s:SetAttribute("Rarity", rarity)
	end
	return s
end

function UI.toast(parent: Instance, name: string, text: string, accentKey: string): any
	local t = UI.new("Frame", parent, { Name = name, BackgroundColor3 = UI.color("Night"), BackgroundTransparency = 0.08, BorderSizePixel = 0, Size = UDim2.fromOffset(520, 60) })
	UI.corner(t, "pill")
	UI.stroke(t, 2.5)
	local accent = UI.new("Frame", t, { Name = "Accent", BackgroundColor3 = UI.color(accentKey), BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(40, 40), ZIndex = 2 })
	UI.corner(accent, "pill")
	UI.stroke(accent, 2.5)
	UI.label(t, "Label", text, "Body", { TextSize = 26, Position = UDim2.fromOffset(62, 0), Size = UDim2.new(1, -78, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
	return t
end

function UI.currency(parent: Instance, name: string, dataKey: string, amount: string, income: string, order: number): any
	local row = UI.new("Frame", parent, { Name = name, BackgroundTransparency = 1, Size = UDim2.fromOffset(420, 80), LayoutOrder = order })
	row:SetAttribute("CounterTarget", dataKey)
	UI.icon(row, dataKey, "Coin", 64, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0) })
	local amountLabel = UI.label(row, "Amount", amount, "Money", { TextSize = 56, Position = UDim2.fromOffset(74, -6), Size = UDim2.fromOffset(250, 62), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false })
	amountLabel:SetAttribute("Bind", dataKey)
	UI.label(row, "Income", income, "Caption", { TextSize = 24, TextColor3 = UI.color("MoneyBright"), Position = UDim2.fromOffset(78, 50), Size = UDim2.fromOffset(200, 28), TextXAlignment = Enum.TextXAlignment.Left })
	local plus = UI.button(row, "Plus", "Buy", "", 72, 72, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0) })
	UI.glyph(plus, "Plus", 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	plus:SetAttribute("Opens", "Shop")
	plus:SetAttribute("ShopTab", "Currency")
	return row
end

function UI.hudButton(parent: Instance, name: string, label: string, glyph: string, opens: string?, order: number, recipe: string?): any
	local b = UI.button(parent, name, recipe or "HudMenu", "", 96, 96, { LayoutOrder = order })
	UI.icon(b, name, glyph, 56, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6) })
	UI.label(b, "Label", label, "Caption", { TextSize = 22, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(1, 4, 0, 30), ZIndex = 4 })
	if opens then
		b:SetAttribute("Opens", opens)
	end
	local badge = UI.new("Frame", b, { Name = "Badge", Visible = false, BackgroundColor3 = UI.color("Berry"), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(30, 30), ZIndex = 5 })
	UI.corner(badge, "pill")
	UI.stroke(badge, 2.5)
	UI.label(badge, "Label", "!", "Caption", { TextSize = 24, ZIndex = 6 })
	return b
end
-- <<< UI_LIB END

UI.builder = "kit/builders/ui/30_screens.luau"
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local templates = ReplicatedStorage:FindFirstChild("UITemplates")
local previews = 0

-- Clone a template as a Preview row (skipped, with a note, when 20_templates has not run yet).
local function preview(name: string, parent: Instance, index: number): any
	local template = templates and templates:FindFirstChild(name)
	if template == nil then
		return nil
	end
	local row = UI.clone(template, parent, `Preview{index}`)
	row:SetAttribute("Preview", true)
	row:SetAttribute("KitBuilder", nil)
	row.LayoutOrder = index
	previews += 1
	return row
end

local function headerText(header: Instance, name: string, text: string, x: number, w: number): any
	return UI.label(header, name, text, "Body", { TextSize = 30, Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, w, 1, 0), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 4 })
end

-- A tab: Sky button + a Sun `Selected` bar under it (state without recoloring the recipe).
local function tab(parent: Instance, name: string, text: string, order: number, selected: boolean, w: number?): any
	local b = UI.button(parent, name, "Sky", text, w or 150, 72, { LayoutOrder = order })
	b:SetAttribute("Tab", name)
	local bar = UI.new("Frame", b, { Name = "Selected", BackgroundColor3 = UI.color("Sun"), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.new(0.8, 0, 0, 8), Visible = selected, ZIndex = 4 })
	UI.corner(bar, "pill")
	UI.stroke(bar, 2)
	return b
end

local function scroller(parent: Instance, name: string, y: number, bottomGap: number): any
	return UI.new("ScrollingFrame", parent, {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 1, -(y + bottomGap)),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = UI.color("White"),
		ZIndex = 2,
	})
end

---------------------------------------------------------------- Shop
do
	local gui, panel, header, body = UI.panelScreen("Shop", "Shop", 832, 540, nil, { titleWidth = 140 })
	gui:SetAttribute("DefaultButton", "Featured")
	local restock = headerText(header, "Restock", "", 180, 290)
	restock.Visible = false
	restock:SetAttribute("Note", "hidden unless a tab sets it (ShopController.setHeader), e.g. SimKit's restock countdown")
	local odds = UI.button(header:FindFirstChild("Actions"), "Odds", "Info", "Odds", 110, 72, { LayoutOrder = 1 })
	odds.Visible = false
	odds:SetAttribute("Note", "shown only by ShopController.setOdds: a tab with random items shows odds first (Bible 46, 48b)")
	local content = body:FindFirstChild("Content")
	local tabs = UI.new("Frame", content, { Name = "Tabs", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 72) })
	UI.list(tabs, true, 8, "Left")
	local stock = tab(tabs, "Stock", "Stock", 0, false)
	stock.Visible = false
	stock:SetAttribute("Note", "a genre kit's tab: ShopController.registerTab(\"Stock\", fill, label) shows and fills it")
	tab(tabs, "Featured", "Featured", 1, true)
	tab(tabs, "Passes", "Passes", 2, false)
	local currency = tab(tabs, "Currency", "Cash", 3, false)
	currency:SetAttribute("Note", "label = Config/Economy.Currency at runtime")
	local list = scroller(content, "List", 88, 0)
	UI.list(list, false, 10)
	UI.pad(list, 4)
	-- Neutral preview rows (the Featured tab's look): name, amount tag or none, a Robux button. Deleted at runtime.
	local rows = {
		{ name = "Starter Pack", price = "+3,000", robux = "\u{E002} 99", fill = "Sun" },
		{ name = "VIP", price = "", robux = "\u{E002} 299", fill = "Grape" },
		{ name = "1,000 Cash", price = "+1,000", robux = "\u{E002} 49", fill = "Money" },
	}
	for i, row in rows do
		local card = preview("ShopCard", list, i)
		if card then
			card.BackgroundColor3 = UI.color(row.fill)
			card.ItemName.Text = row.name
			card.RarityTag.Visible = false
			card.PriceTag.Visible = row.price ~= ""
			card.PriceTag.Price.Text = row.price
			card.Stock.Visible = false
			card.Buttons.Buy.Visible = false
			card.Buttons.Gift.Visible = false
			card.Buttons.Robux.Label.Text = row.robux
			card.Size = UDim2.fromOffset(768, 176)
		end
	end
	panel:SetAttribute("Note", "Generic shop: ShopController fills tabs from Config/Products; a genre kit registers the Stock tab")
end

---------------------------------------------------------------- Inventory / Index
do
	local gui, _, header, body = UI.panelScreen("Inventory", "Inventory", 832, 540, "FFC928", { titleWidth = 250 })
	gui:SetAttribute("DefaultButton", "Items")
	headerText(header, "Counter", "14 / 120", 290, 160)
	local content = body:FindFirstChild("Content")
	local top = UI.new("Frame", content, { Name = "Tabs", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 72) })
	UI.list(top, true, 8, "Left")
	tab(top, "Items", "Items", 1, true, 140)
	tab(top, "Index", "Index", 2, false, 140)
	local search = UI.new("TextBox", content, {
		Name = "Search", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(300, 72),
		BackgroundColor3 = UI.color("Night"), BorderSizePixel = 0, Text = "", PlaceholderText = "Search", ClearTextOnFocus = false,
		PlaceholderColor3 = Color3.fromHex("8C8FB0"), TextColor3 = UI.color("White"), TextSize = 28,
		FontFace = Font.new(FREDOKA, Enum.FontWeight.SemiBold), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3,
	})
	UI.corner(search, "pill")
	UI.stroke(search, 3)
	UI.new("UIPadding", search, { Name = "Padding", PaddingLeft = UDim.new(0, 22) })
	UI.new("UIStroke", search, { Name = "TextStroke", Color = UI.color("Ink"), Thickness = 2.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual })
	local grid = scroller(content, "Grid", 84, 92)
	UI.new("UIGridLayout", grid, { Name = "Layout", CellSize = UDim2.fromOffset(104, 104), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder })
	UI.pad(grid, 4)
	local sample = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret", "Divine", "Rare", "Common", "Epic", "Uncommon" }
	for i, rarity in sample do
		local slot = preview("InventorySlot", grid, i)
		if slot then
			slot:SetAttribute("Rarity", rarity)
			local rim = slot:FindFirstChild("Rim")
			rim.Outline.Color = UI.color(rarity)
			slot.Count.Text = `x{(i * 3) % 7 + 1}`
			if rarity == "Secret" then
				slot.BackgroundColor3 = UI.color("Secret")
				rim.Outline.Color = UI.color("White")
			end
			slot.Equipped.Visible = i <= 3
			slot.Lock.Visible = i == 4
		end
	end
	local toolbar = UI.new("Frame", content, { Name = "Toolbar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 80) })
	UI.list(toolbar, true, 10, "Left")
	UI.button(toolbar, "EquipBest", "Buy", "Equip Best", 220, 76, { LayoutOrder = 1 })
	UI.button(toolbar, "SortRarity", "Grape", "Rarity", 170, 76, { LayoutOrder = 2 })
	local indexBar = UI.progress(toolbar, "IndexBar", 340, 44, "Grape", "Collect 75%: +0.5x", 0.46)
	indexBar.LayoutOrder = 3
	indexBar.Visible = false
	indexBar:SetAttribute("Note", "Index tab only: milestone grants a permanent multiplier (Progression Screens §4)")
end

local note = if previews == 0 then " (no preview rows: run 20_templates first, then re-run this)" else ""
return `[30_screens] Shop, Inventory built: {UI.count} instances, {previews} preview rows{note}. Save the place.`
