--!nocheck
-- Pre-publish check, server half (Studio Play, Server datamodel). See README.md.
local RS = game:GetService("ReplicatedStorage")
local LogService = game:GetService("LogService")
local PFS = game:GetService("PathfindingService")
local out, fails = {}, 0
-- the night bot teleports the dog: tell MoveGuardService (Studio only) not to snap it back
for _, p in game:GetService("Players"):GetPlayers() do p:SetAttribute("StudioNoGuard", true) end
local function check(ok, what)
	table.insert(out, (if ok then "PASS " else "FAIL ") .. what)
	if not ok then fails += 1 end
end
-- 1. boot
local booted = false
for _, m in LogService:GetLogHistory() do
	if string.find(m.message, "[Boot] server booted", 1, true) then booted = true end
end
check(booted, "server booted")
-- 2. remotes
local spec = require(RS.Shared.Net.Remotes)
local missing = {}
for name in spec do
	if type(name) == "string" and RS.Remotes:FindFirstChild(name) == nil then table.insert(missing, name) end
end
check(#missing == 0, "remotes exist " .. table.concat(missing, ","))
-- 3. maps
local MapPlaces = require(RS.Shared.Pets.MapPlaces)
local function legs(points, label)
	local bad = {}
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Live"), workspace:FindFirstChild("Spawns") }
	for i = 1, #points do
		local a, b = points[i], points[i % #points + 1]
		local path = PFS:CreatePath({ AgentRadius = 1.6, AgentHeight = 5, AgentCanJump = true, Costs = { Water = math.huge, NoGo = math.huge } })
		local ok = pcall(function() path:ComputeAsync(a, b) end)
		if not ok or path.Status ~= Enum.PathStatus.Success then
			table.insert(bad, string.format("%d->%d", i, i % #points + 1))
		end
	end
	check(#bad == 0, label .. " monster route legs walkable " .. table.concat(bad, " "))
end
local function sorted(folder)
	local list = {}
	for _, c in (folder and folder:GetChildren() or {}) do if c:IsA("BasePart") then table.insert(list, c) end end
	table.sort(list, function(a, b) return a.Name < b.Name end)
	local pts = {}
	for _, p in list do table.insert(pts, p.Position) end
	return pts
end
-- Lighthouse
local map = workspace:FindFirstChild("Map")
check(map and map:FindFirstChild("Lobby") and map.Lobby:FindFirstChild("PortalTrigger") ~= nil, "Lighthouse portal")
check(map and map.Yard:FindFirstChild("Van") and map.Yard.Van:FindFirstChild("BankZone") ~= nil, "Lighthouse bank (boat)")
local sp = workspace:FindFirstChild("Spawns")
check(sp and sp:FindFirstChild("Creature") and #sp.Creature:GetChildren() >= 8, "Lighthouse pet spots")
local lp = sorted(sp and sp:FindFirstChild("Lamplighter"))
check(#lp >= 4, "Lighthouse monster route has points")
if #lp >= 2 then legs(lp, "Lighthouse") end
for id in MapPlaces.Land do
	local m = MapPlaces.landModel(id)
	check(m ~= nil, id .. " map present")
	if m then
		check(m:FindFirstChild("BankZone") ~= nil and m:FindFirstChild("SpawnPoint") ~= nil, id .. " bank + spawn point")
		local s = m:FindFirstChild("Spawns")
		check(s and s:FindFirstChild("Creature") and #s.Creature:GetChildren() >= 8, id .. " pet spots")
		local pts = sorted(s and s:FindFirstChild("Patrol"))
		check(#pts >= 2, id .. " monster route has points")
		if #pts >= 2 then legs(pts, id) end
		local portal = m.Parent:FindFirstChild("LobbyPortal")
		check(portal and portal:FindFirstChild("PortalTrigger") ~= nil, id .. " lobby portal")
	end
end
-- 4. errors so far
local errs = 0
for _, m in LogService:GetLogHistory() do
	if m.messageType == Enum.MessageType.MessageError and not string.find(m.message, "StudioAccessToApisNotAllowed", 1, true) then errs += 1 table.insert(out, "  error: " .. string.sub(m.message, 1, 200)) end
end
check(errs == 0, "no errors in the console (" .. errs .. ")")
return (if fails == 0 then "ALL PASS\n" else fails .. " FAILED\n") .. table.concat(out, "\n")
