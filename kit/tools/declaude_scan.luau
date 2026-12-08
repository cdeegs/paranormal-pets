--!strict
-- kit/tools/declaude_scan: the "does this look AI-made?" scan for a place open in Studio ([[Declaude Pass]]).
-- Run in Studio EDIT mode with MCP execute_luau (or the command bar) after any world or UI builder, and before every
-- save-to-publish. It reads the place and prints a report: z-fighting, duplicate parts, default grey plastic, the
-- default baseplate/spawn/sky, accidental tilts and hairline seams in the world; default or placeholder text, banned
-- fonts, default borders, emoji, ALL CAPS, unstroked world text and AI-sounding copy in the UI; a silent place.
--
-- MODE = "report" (default) changes nothing. MODE = "fix" also repairs z-fighting between anchored block parts: the
-- part with the smaller face grows by just enough along that face's normal (its other side stays put) to sit FIX_GAP
-- studs proud of the other face, inside one undo step. Re-running is safe: fixed faces are no longer within
-- ZFIGHT_GAP, so nothing changes twice (idempotent). Fixing can create a new coplanar pair with a third part, so run
-- "fix" until the z-fight count is 0, then save the place.
-- Opt a part or a whole folder/model out with the attribute DeclaudeIgnore = true (say why in a comment or the PR).
-- Returns the report text (execute_luau shows it). No task.wait here (Studio Build Rules).
--
-- Verdict: FAIL = at least one error-level finding (fix before saving to publish), WARN = warnings to review, PASS.
-- Limits: faces are checked for Part blocks, cylinder caps (as squares, approximate) and wedge bottoms. MeshParts and
-- unions are only checked for exact duplicates; look at them in a screenshot.

local MODE: string = "report" -- "report" | "fix"
local ZFIGHT_GAP = 0.06 -- same-facing faces closer than this (studs) and overlapping flicker; worse at range and on phones
local FIX_GAP = 0.08 -- what "fix" leaves between them (Build a Bridge's 90_zfight_fix used 0.08 and cleared 176 parts)
local SEAM_MIN, SEAM_MAX = 0.005, 0.02 -- side faces this far apart can leave a hairline light leak (info: decor mounted
-- a hair in front of a board is fine)
local TILT_MIN_DEG, TILT_MAX_DEG = 0.1, 1 -- an axis this close to (but not on) a world axis is an accidental tilt
-- (below 0.1° is float noise from CFrame.lookAt and friends, and invisible)
local MIN_OVERLAP = 0.02 -- faces must overlap by more than this on every axis (edge-to-edge contact is fine)
local MAX_LINES_PER_RULE = 12
local EXTRA_ROOTS = { "ServerStorage/Maps", "ServerStorage/Templates", "ReplicatedStorage/Templates" } -- each child = its own world

local DEFAULT_TEXT = { label = true, button = true, textlabel = true, textbutton = true, textbox = true, text = true }
local PLACEHOLDER_PATTERNS = { "lorem", "ipsum", "placeholder", "todo", "tbd", "fixme", "insert ", "your text", "sample text" }
local BANNED_FONTS = { "gotham", "arial", "sourcesans", "legacy" } -- house UI (UI - Anti-Patterns §2); FredokaOne + BuilderSans
local AI_PHRASES = {
	"embark", "unleash", "delve", "dive into", "elevate", "seamless", "immersive", "tapestry", "realm",
	"awaits", "journey awaits", "adventure awaits", "unlock your", "the ultimate", "testament", "in a world where",
}
local TOOLBOX_SCRIPT_NAMES = { vaccine = true, spread = true, infection = true, virus = true, ["anti-lag"] = true, antilag = true }

local Game: any = game -- the scan reads many properties the kit's typed stubs don't declare

type Finding = { sev: string, rule: string, path: string, detail: string }
local findings: { Finding } = {}
local function add(sev: string, rule: string, inst: any, detail: string)
	local path = if type(inst) == "string" then inst else inst:GetFullName()
	table.insert(findings, { sev = sev, rule = rule, path = path, detail = detail })
end

local function ignored(inst: any): boolean
	local node = inst
	while node ~= nil and node ~= Game do
		if node:GetAttribute("DeclaudeIgnore") == true then
			return true
		end
		node = node.Parent
	end
	return false
end

local function rgb(c: any): string
	return string.format("%d,%d,%d", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

---------------------------------------------------------------- world geometry (plain numbers, no engine math)
type V = { number }
local function v3(v: any): V
	return { v.X, v.Y, v.Z }
end
local function dot(a: V, b: V): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end
local function cross(a: V, b: V): V
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end
local function scale(a: V, s: number): V
	return { a[1] * s, a[2] * s, a[3] * s }
end
local function addv(a: V, b: V): V
	return { a[1] + b[1], a[2] + b[2], a[3] + b[3] }
end
local function unit(a: V): V
	local m = math.sqrt(dot(a, a))
	return if m > 0 then scale(a, 1 / m) else a
end

type Face = {
	part: any,
	idx: number, -- part index (pairs are counted once)
	axis: number, -- 1 = X, 2 = Y, 3 = Z in the part's own frame
	sign: number,
	n: V, -- world normal
	d: number, -- plane offset along n
	corners: { V }, -- world corners
	area: number,
	fixable: boolean,
}
local faces: { Face } = {}
local partCount = 0

local function addFace(part: any, idx: number, axes: { V }, c: V, h: V, axis: number, sign: number, fixable: boolean)
	local n = scale(axes[axis], sign)
	local a2 = if axis == 1 then 2 else 1
	local a3 = if axis == 3 then 2 else 3
	local fc = addv(c, scale(n, h[axis]))
	local e2, e3 = scale(axes[a2], h[a2]), scale(axes[a3], h[a3])
	local corners = {
		addv(addv(fc, e2), e3),
		addv(addv(fc, e2), scale(e3, -1)),
		addv(addv(fc, scale(e2, -1)), scale(e3, -1)),
		addv(addv(fc, scale(e2, -1)), e3),
	}
	table.insert(faces, {
		part = part, idx = idx, axis = axis, sign = sign, n = n, d = dot(n, c) + h[axis], corners = corners,
		area = 4 * h[a2] * h[a3], fixable = fixable,
	})
end

local function collectFaces(part: any, idx: number)
	local cf = part.CFrame
	local c = v3(cf.Position)
	local axes = { v3(cf.RightVector), v3(cf.UpVector), scale(v3(cf.LookVector), -1) }
	local s = v3(part.Size)
	local h = { s[1] / 2, s[2] / 2, s[3] / 2 }
	local shape = if part:IsA("Part") then part.Shape.Name else part.ClassName
	if shape == "Block" then
		for axis = 1, 3 do
			addFace(part, idx, axes, c, h, axis, 1, part.Anchored)
			addFace(part, idx, axes, c, h, axis, -1, part.Anchored)
		end
	elseif shape == "Cylinder" then -- caps only, as squares (approximate)
		addFace(part, idx, axes, c, h, 1, 1, false)
		addFace(part, idx, axes, c, h, 1, -1, false)
	elseif shape == "Wedge" or shape == "WedgePart" then -- the flat bottom only
		addFace(part, idx, axes, c, h, 2, -1, false)
	end
end

-- 2D separating-axis test of two convex quads already projected to the plane (u, v)
local function project(corners: { V }, u: V, v: V): { { number } }
	local out = {}
	for i, p in corners do
		out[i] = { dot(p, u), dot(p, v) }
	end
	return out
end
local function overlapDepth(a: { { number } }, b: { { number } }): number
	local best = math.huge
	for _, poly in { a, b } do
		for i = 1, #poly do
			local p, q = poly[i], poly[i % #poly + 1]
			local ax, ay = -(q[2] - p[2]), q[1] - p[1]
			local m = math.sqrt(ax * ax + ay * ay)
			if m > 1e-9 then
				ax, ay = ax / m, ay / m
				local amin, amax, bmin, bmax = math.huge, -math.huge, math.huge, -math.huge
				for _, w in a do
					local t = w[1] * ax + w[2] * ay
					amin, amax = math.min(amin, t), math.max(amax, t)
				end
				for _, w in b do
					local t = w[1] * ax + w[2] * ay
					bmin, bmax = math.min(bmin, t), math.max(bmax, t)
				end
				best = math.min(best, math.min(amax, bmax) - math.max(amin, bmin))
				if best <= 0 then
					return best
				end
			end
		end
	end
	return best
end

local function normalKey(n: V): string
	return string.format("%d,%d,%d", math.floor(n[1] * 1000 + 0.5), math.floor(n[2] * 1000 + 0.5), math.floor(n[3] * 1000 + 0.5))
end

local CELL = 16
-- Calls visit(f, g, gap) for every pair of faces whose normals are equal (same = true) or opposite (same = false),
-- whose planes are within maxGap, and whose rectangles overlap by more than MIN_OVERLAP.
local function pairsWithin(maxGap: number, same: boolean, visit: (Face, Face, number) -> ())
	local byNormal: { [string]: { Face } } = {}
	for _, f in faces do
		local k = normalKey(f.n)
		local list = byNormal[k]
		if list == nil then
			list = {}
			byNormal[k] = list
		end
		table.insert(list, f)
	end
	local seen: { [string]: boolean } = {}
	for key, list in byNormal do
		local other = list
		local flip = 1
		if not same then
			local f0 = list[1]
			local opp = byNormal[normalKey(scale(f0.n, -1))]
			if opp == nil or key > normalKey(scale(f0.n, -1)) then
				continue -- no opposite group, or that pair of groups is handled from the other side
			end
			other, flip = opp, -1
		end
		local n = list[1].n
		local helper: V = if math.abs(n[2]) < 0.9 then { 0, 1, 0 } else { 1, 0, 0 }
		local u = unit(cross(n, helper))
		local v = cross(n, u)
		-- bucket the "other" faces by plane offset (along n) and by 2D cell; each face is projected once
		local grid: { [string]: { Face } } = {}
		local byPlane: { [number]: { Face } } = {}
		local proj: { [Face]: { { number } } } = {}
		local function cellsOf(f: Face, fn: (string) -> ())
			local q = proj[f]
			if q == nil then
				q = project(f.corners, u, v)
				proj[f] = q
			end
			local x0: number, x1: number, y0: number, y1: number = math.huge, -math.huge, math.huge, -math.huge
			for _, w in q do
				x0 = math.min(x0, w[1])
				x1 = math.max(x1, w[1])
				y0 = math.min(y0, w[2])
				y1 = math.max(y1, w[2])
			end
			local cx0, cx1, cy0, cy1 = math.floor(x0 / CELL), math.floor(x1 / CELL), math.floor(y0 / CELL), math.floor(y1 / CELL)
			if (cx1 - cx0 + 1) * (cy1 - cy0 + 1) > 256 then
				fn("big")
				return
			end
			for cx = cx0, cx1 do
				for cy = cy0, cy1 do
					fn(`{cx},{cy}`)
				end
			end
		end
		for _, g in other do
			local plane = math.floor(g.d * flip / maxGap) -- g's plane measured along n
			local all = byPlane[plane]
			if all == nil then
				all = {}
				byPlane[plane] = all
			end
			table.insert(all, g)
			cellsOf(g, function(cell)
				local k = `{plane}|{cell}`
				local bucket = grid[k]
				if bucket == nil then
					bucket = {}
					grid[k] = bucket
				end
				table.insert(bucket, g)
			end)
		end
		for _, f in list do
			local base = math.floor(f.d / maxGap)
			local function test(bucket: { Face }?)
				if bucket == nil then
					return
				end
				for _, g in bucket do
					if g.idx ~= f.idx then
						local fc, gc = f.axis * f.sign, g.axis * g.sign
						local pairKey = if f.idx < g.idx then `{f.idx}:{g.idx}:{fc}:{gc}` else `{g.idx}:{f.idx}:{gc}:{fc}`
						if not seen[pairKey] then
							-- same: |difference of plane offsets|; facing: distance from f's plane to g's
							local gap = if same then math.abs(f.d - g.d) else -(f.d + g.d)
							if gap < maxGap - 1e-4 and (same or gap >= 0) and overlapDepth(proj[f], proj[g]) > MIN_OVERLAP then
								seen[pairKey] = true
								visit(f, g, gap)
							end
						end
					end
				end
			end
			cellsOf(f, function(cell)
				for plane = base - 1, base + 1 do
					if cell == "big" then
						test(byPlane[plane]) -- a huge face (floor, wall) is tested against every face in its plane
					else
						test(grid[`{plane}|{cell}`])
						test(grid[`{plane}|big`])
					end
				end
			end)
		end
	end
end

local function round3(x: number): number
	return math.floor(x * 1000 + 0.5) / 1000
end

local function scanWorld(root: any, label: string)
	faces = {}
	local parts: { any } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.ClassName ~= "Terrain" and not ignored(d) then
			local model = d:FindFirstAncestorOfClass("Model")
			if model and model:FindFirstChildOfClass("Humanoid") then
				continue -- characters and NPC rigs
			end
			table.insert(parts, d)
		end
	end
	partCount += #parts

	-- duplicates: same class, size, CFrame (and mesh)
	local dupe: { [string]: any } = {}
	local grey, named = 0, 0
	for i, p in parts do
		local cf = p.CFrame
		local key = table.concat({
			p.ClassName, tostring(round3(p.Size.X)), tostring(round3(p.Size.Y)), tostring(round3(p.Size.Z)),
			tostring(round3(cf.Position.X)), tostring(round3(cf.Position.Y)), tostring(round3(cf.Position.Z)),
			tostring(round3(cf.LookVector.X)), tostring(round3(cf.LookVector.Y)), tostring(round3(cf.LookVector.Z)),
			tostring(round3(cf.UpVector.X)), tostring(round3(cf.UpVector.Y)), tostring(round3(cf.UpVector.Z)),
			if p:IsA("MeshPart") then tostring(p.MeshId) else "",
		}, "|")
		if dupe[key] then
			add("warn", "duplicate-part", p, `exact copy of {dupe[key]:GetFullName()}: a builder ran twice, or mark intentional stacking DeclaudeIgnore`)
		else
			dupe[key] = p
		end
		if rgb(p.Color) == "163,162,165" and p.Material.Name == "Plastic" then
			grey += 1
			if grey <= MAX_LINES_PER_RULE then
				add("warn", "default-grey", p, "default Medium stone grey Plastic: give it a palette color and material")
			end
		end
		if p.Name == "Part" or p.Name == "MeshPart" or p.Name == "Union" then
			named += 1
		end
		-- accidental tilt: a block (wall, floor, trim) a hair off a world axis; meshes like grass and rocks tilt on purpose
		local tiltAxes: { V } = if p:IsA("Part") and p.Shape.Name == "Block" then { v3(cf.RightVector), v3(cf.UpVector), v3(cf.LookVector) } else {}
		for _, axis in tiltAxes do
			local m = math.max(math.abs(axis[1]), math.abs(axis[2]), math.abs(axis[3]))
			local deg = math.deg(math.acos(math.min(1, m)))
			if deg > TILT_MIN_DEG and deg < TILT_MAX_DEG then
				add("warn", "accidental-tilt", p, string.format("%.3f° off a world axis: snap the rotation", deg))
				break
			end
		end
		collectFaces(p, i)
	end
	if grey > MAX_LINES_PER_RULE then
		add("warn", "default-grey", label, `{grey} parts in default grey Plastic in total`)
	end
	if named > 0 then
		add("info", "default-names", label, `{named} parts still named Part/MeshPart/Union (rename what code or a reviewer reads)`)
	end

	-- z-fighting: same-facing faces within ZFIGHT_GAP that overlap
	local fixed: { [any]: boolean } = {}
	local fixCount = 0
	pairsWithin(ZFIGHT_GAP, true, function(f, g, gap)
		-- same color and material hides most of the flicker (it still shimmers in shade), so that is a warning
		local alike = rgb(f.part.Color) == rgb(g.part.Color) and f.part.Material == g.part.Material
		add(if alike then "warn" else "error", "zfight", f.part,
			string.format("coplanar with %s (gap %.3f studs%s)", g.part:GetFullName(), gap, if alike then ", same look" else ""))
		if MODE ~= "fix" then
			return
		end
		local patch, base = f, g
		if g.area < f.area or (g.area == f.area and g.idx > f.idx) then
			patch, base = g, f
		end
		if not patch.fixable or fixed[patch.part] then
			return
		end
		local delta = FIX_GAP - (patch.d - base.d)
		if delta <= 0 then
			return
		end
		local p = patch.part
		local size = { p.Size.X, p.Size.Y, p.Size.Z }
		size[patch.axis] += delta
		local shift = scale(patch.n, delta / 2)
		p.Size = Vector3.new(size[1], size[2], size[3])
		p.CFrame = p.CFrame + Vector3.new(shift[1], shift[2], shift[3])
		fixed[p] = true
		fixCount += 1
	end)
	if fixCount > 0 then
		add("info", "zfight-fixed", label, `{fixCount} parts grown {FIX_GAP} studs proud of the face they fought (run again until 0)`)
	end

	-- hairline seams: facing faces a sliver apart
	local seams = 0
	pairsWithin(SEAM_MAX, false, function(f, g, gap)
		if gap > SEAM_MIN and math.abs(f.n[2]) < 0.7 then -- side faces only: a sliver under a floating rug is invisible
			seams += 1
			if seams <= MAX_LINES_PER_RULE then
				add("info", "hairline-seam", f.part, string.format("%.3f stud gap to %s: close it or overlap", gap, g.part:GetFullName()))
			end
		end
	end)
end

---------------------------------------------------------------- world defaults
local function scanWorldDefaults()
	local Lighting: any = Game:GetService("Lighting")
	if Lighting:FindFirstChildOfClass("Sky") == nil then
		add("warn", "default-sky", Lighting, "no Sky: the stock skybox reads as an untouched place")
	end
	if Lighting:FindFirstChildOfClass("Atmosphere") == nil then
		add("info", "no-atmosphere", Lighting, "no Atmosphere: add haze/color so the world has depth")
	end
	for _, d in workspace:GetDescendants() do
		local x: any = d
		if x.Name == "Baseplate" and x:IsA("BasePart") and x.Size.X >= 2000 and not ignored(x) then
			add("error", "default-baseplate", x, "the template Baseplate is still in the world")
		elseif x:IsA("SpawnLocation") and x:FindFirstChildOfClass("Decal") and not ignored(x) then
			add("error", "default-spawn", x, "stock SpawnLocation with its decal: author a themed spawn")
		elseif x.ClassName == "Camera" and x.Name == "ThumbnailCamera" then
			add("info", "toolbox-leftover", x, "ThumbnailCamera inside a model: toolbox leftover")
		elseif x:IsA("Script") and TOOLBOX_SCRIPT_NAMES[string.lower(x.Name)] then
			add("warn", "toolbox-leftover", x, "script name typical of infected free models: inspect and delete")
		end
	end
end

---------------------------------------------------------------- UI and copy
local function hasEmoji(s: string): boolean
	for _, cp in utf8.codes(s) do
		if (cp >= 0x1F000 and cp <= 0x1FAFF) or (cp >= 0x2600 and cp <= 0x27BF) or cp == 0xFE0F then
			return true
		end
	end
	return false
end

local function allCaps(s: string): boolean
	local words = 0
	for w in string.gmatch(s, "%a+") do
		if string.upper(w) ~= w then
			return false
		end
		words += 1
	end
	return words >= 3
end

local function inTemplate(inst: any): boolean
	local node = inst.Parent
	while node ~= nil and node ~= Game do
		if node.Name == "Templates" or node.Name == "UITemplates" then
			return true
		end
		node = node.Parent
	end
	return false
end

local function scanText(inst: any, text: string, onSurface: boolean)
	local low = string.lower(text)
	local trimmed = string.gsub(low, "^%s*(.-)%s*$", "%1")
	if DEFAULT_TEXT[trimmed] then
		add(if inTemplate(inst) then "info" else "error", "default-text", inst, `text is the Studio default "{text}"`)
	end
	for _, pat in PLACEHOLDER_PATTERNS do
		if string.find(low, pat, 1, true) then
			add("error", "placeholder-text", inst, `placeholder text: "{string.sub(text, 1, 40)}"`)
			break
		end
	end
	if trimmed == "nil" or trimmed == "nan" or trimmed == "inf" or string.find(text, "{", 1, true) then
		add(if inTemplate(inst) then "info" else "warn", "unfilled-text", inst, `looks like an unfilled value: "{string.sub(text, 1, 40)}"`)
	end
	if hasEmoji(text) then
		add("warn", "emoji-ui", inst, "emoji in UI text (D13): use an authored icon")
	end
	if allCaps(text) and not onSurface then
		add("warn", "all-caps-ui", inst, "3+ words in ALL CAPS (D12): Title Case")
	end
	if string.find(text, "\u{2014}", 1, true) then
		add("info", "ai-copy", inst, "em dash in player text reads machine-written: use a comma or a period")
	end
	for _, phrase in AI_PHRASES do
		if string.find(low, phrase, 1, true) then
			add("info", "ai-copy", inst, `"{phrase}" is stock AI wording: say what the player does`)
			break
		end
	end
end

local function scanUi(root: any)
	for _, d in root:GetDescendants() do
		local x: any = d
		if ignored(x) then
			continue
		end
		if x:IsA("TextLabel") or x:IsA("TextButton") or x:IsA("TextBox") then
			-- signage painted on parts (SurfaceGui) may use real-world caps and fonts; screen UI and floating labels may not
			local onSurface = x:FindFirstAncestorOfClass("SurfaceGui") ~= nil
			scanText(x, x.Text, onSurface)
			local family = string.lower(tostring(x.FontFace.Family))
			for _, f in BANNED_FONTS do
				if not onSurface and string.find(family, f, 1, true) then
					add("warn", "banned-font", x, `font {x.FontFace.Family}: FredokaOne (BuilderSans Heavy for money)`)
					break
				end
			end
			local floating = x:FindFirstAncestorOfClass("BillboardGui")
			if floating and x.TextTransparency < 1 and x.TextStrokeTransparency >= 1 and x:FindFirstChildOfClass("UIStroke") == nil then
				add("warn", "unstroked-world-text", x, "floating BillboardGui text with no stroke")
			end
		end
		if x:IsA("GuiObject") and x.BackgroundTransparency < 1 then
			if x.BorderSizePixel > 0 and rgb(x.BorderColor3) == "27,42,53" then
				add("warn", "default-border", x, "the stock 1 px dark-blue border: use a UIStroke from the tokens")
			end
			if rgb(x.BackgroundColor3) == "163,162,165" then
				add("warn", "default-frame", x, "stock grey background: use the house panel recipe")
			end
		end
		if (x:IsA("ImageLabel") or x:IsA("ImageButton")) and tostring(x.Image) == "" and x.BackgroundTransparency >= 1 and not inTemplate(x) then
			add("info", "empty-image", x, "ImageLabel with no image: a placeholder left behind")
		end
	end
end

---------------------------------------------------------------- run
local undo: string? = nil
local CHS: any = Game:GetService("ChangeHistoryService")
if MODE == "fix" then
	local ok, id = pcall(function()
		return CHS:TryBeginRecording("DeclaudeFix", "Declaude z-fight fix")
	end)
	undo = if ok then id else nil
end

scanWorld(workspace, "Workspace")
for _, path in EXTRA_ROOTS do
	local node: any = Game
	for seg in string.gmatch(path, "[^/]+") do
		node = if node == Game then Game:GetService(seg) else node:FindFirstChild(seg)
		if node == nil then
			break
		end
	end
	if node ~= nil then
		for _, child in node:GetChildren() do
			scanWorld(child, child:GetFullName())
		end
	end
end
scanWorldDefaults()
for _, root in { Game:GetService("StarterGui"), Game:GetService("ReplicatedStorage"), workspace } do
	scanUi(root)
end
local sounds = 0
for _, svc in { "SoundService", "ReplicatedStorage", "Workspace", "StarterGui", "StarterPlayer", "ServerStorage" } do
	for _, d in Game:GetService(svc):GetDescendants() do
		if d:IsA("Sound") then
			sounds += 1
		end
	end
end
if sounds == 0 then
	add("warn", "silent", "SoundService", "no Sound anywhere: every action needs a sound (UI - Sound Design and SFX Library)")
end

if undo then
	CHS:FinishRecording(undo, (Enum :: any).FinishRecordingOperation.Commit)
end

local SEV_RANK: { [string]: number } = { error = 3, warn = 2, info = 1 }
table.sort(findings, function(a: Finding, b: Finding): boolean
	if a.sev ~= b.sev then
		return SEV_RANK[a.sev] > SEV_RANK[b.sev]
	end
	if a.rule ~= b.rule then
		return a.rule < b.rule
	end
	return a.path < b.path
end)
local counts: { [string]: number } = { error = 0, warn = 0, info = 0 }
local perRule: { [string]: number } = {}
local lines: { string } = {}
for _, f in findings do
	counts[f.sev] += 1
	perRule[f.rule] = (perRule[f.rule] or 0) + 1
	if perRule[f.rule] <= MAX_LINES_PER_RULE then
		table.insert(lines, `[{f.sev}] {f.rule}: {f.path}: {f.detail}`)
	elseif perRule[f.rule] == MAX_LINES_PER_RULE + 1 then
		table.insert(lines, `[{f.sev}] {f.rule}: ...more (see the total below)`)
	end
end
local ruleTotals: { string } = {}
for rule, n in perRule do
	table.insert(ruleTotals, `{rule}={n}`)
end
table.sort(ruleTotals)
local verdict = if counts.error > 0 then "FAIL" elseif counts.warn > 0 then "WARN" else "PASS"
local head = `[declaude_scan] {verdict} mode={MODE} parts={partCount} errors={counts.error} warns={counts.warn} infos={counts.info}`
local report = head .. "\n" .. table.concat(lines, "\n") .. "\ntotals: " .. table.concat(ruleTotals, " ")
print(report)
return report
