--!nocheck
-- Pre-publish check, client half (Studio Play, Client datamodel). Set MAP on the first line: MAP = "Lighthouse" / "Carnival" / "Greenhouse".
-- A real dog walks a night: portal -> night starts -> nearest pet freed -> grabbed -> carried to the bank -> SquadPool goes up.
local MAP = MAP or "Lighthouse"
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local player = Players.LocalPlayer
local out, fails = {}, 0
local function check(ok, what)
	table.insert(out, (if ok then "PASS " else "FAIL ") .. MAP .. ": " .. what)
	if not ok then fails += 1 end
	return ok
end
local function waitFor(fn, seconds)
	local t = os.clock()
	while os.clock() - t < seconds do
		local v = fn()
		if v then return v end
		task.wait(0.25)
	end
	return nil
end
local function root()
	local c = player.Character
	return c and c.PrimaryPart
end
local function carried()
	local items = workspace:FindFirstChild("Live") and workspace.Live:FindFirstChild("Items")
	for _, it in (items and items:GetChildren() or {}) do
		if it:GetAttribute("CarriedBy") == player.UserId then return it end
	end
	return nil
end
-- every teleport stands up first (a seated dog drags the boat along) and needs StudioNoGuard (server_check.luau sets it).
-- A carried pet hangs from the mouth on a rope (BallSocket), not a weld: it is moved too, or the rope yanks the dog back.
local function tp(cf)
	local h = player.Character:FindFirstChildOfClass("Humanoid")
	h.Sit = false
	task.wait(0.2)
	local item = carried()
	local delta = cf.Position - player.Character:GetPivot().Position
	player.Character:PivotTo(cf)
	if item then item:PivotTo(item:GetPivot() + delta) end
	task.wait(0.3)
end
-- back in the lobby first
waitFor(function() return workspace:GetAttribute("RunState") == "Lobby" and root() and player:GetAttribute("InMap") ~= true end, 40)
local trigger
if MAP == "Lighthouse" then
	trigger = workspace.Map.Lobby:FindFirstChild("PortalTrigger")
else
	local folder = ({ Carnival = "Map2", Greenhouse = "Map3" })[MAP]
	local lp = workspace[folder]:FindFirstChild("LobbyPortal")
	trigger = lp and lp:FindFirstChild("PortalTrigger")
end
if not check(trigger ~= nil, "portal found") then return table.concat(out, "\n") end
tp(CFrame.new(trigger.Position + Vector3.new(0, 2, 0)))
check(waitFor(function() return player:GetAttribute("InMap") == true end, 10) ~= nil, "portal takes the dog in")
check(waitFor(function() return workspace:GetAttribute("RunState") == "Running" end, 60) ~= nil, "night starts")
check(workspace:GetAttribute("RunMap") == MAP, "right map (" .. tostring(workspace:GetAttribute("RunMap")) .. ")")
task.wait(2)
-- the monster is out
local live = workspace:FindFirstChild("Live")
local monster = live and (live:FindFirstChild("Lamplighter") or live:FindFirstChild("Gardener") or live:FindFirstChild("Ringmaster"))
check(monster ~= nil or workspace:FindFirstChild("Lamplighter", true) ~= nil, "monster spawned")
-- nearest closed cage
local cages = live and live:FindFirstChild("Cages")
local best, bestD
for _, c in (cages and cages:GetChildren() or {}) do
	if c:GetAttribute("Open") ~= true then
		local p = c:GetPivot().Position
		local d = (p - root().Position).Magnitude
		if not best or d < bestD then best, bestD = c, d end
	end
end
if not check(best ~= nil, "a locked pet cage exists (" .. (cages and #cages:GetChildren() or 0) .. " cages)") then return table.concat(out, "\n") end
local lockPart = best:FindFirstChild("Lock", true)
local target = if lockPart and lockPart:IsA("BasePart") then lockPart.Position else best:GetPivot().Position
local dir = target - best:GetPivot().Position
dir = Vector3.new(dir.X, 0, dir.Z)
if dir.Magnitude < 0.1 then dir = best:GetPivot().LookVector end
local stand = target + dir.Unit * 2.5 + Vector3.new(0, 1, 0)
tp(CFrame.lookAt(stand, Vector3.new(target.X, stand.Y, target.Z)))
task.wait(0.5)
local remote = RS.Remotes.RequestCageHold
remote:FireServer(true)
local opened = waitFor(function() return best:GetAttribute("Open") == true end, 20)
remote:FireServer(false)
check(opened ~= nil, "cage opens by holding (progress " .. tostring(best:GetAttribute("Progress")) .. ")")
-- grab the pet that came out
task.wait(1)
local items = live:FindFirstChild("Items")
local pet, petD
for _, it in (items and items:GetChildren() or {}) do
	if it:IsA("Model") and it:GetAttribute("Caged") ~= true then
		local d = (it:GetPivot().Position - root().Position).Magnitude
		if not pet or d < petD then pet, petD = it, d end
	end
end
if not check(pet ~= nil and petD < 20, "freed pet is close by") then return table.concat(out, "\n") end
tp(CFrame.lookAt(pet:GetPivot().Position + Vector3.new(2.5, 1.5, 0), pet:GetPivot().Position))
task.wait(0.4)
RS.Remotes.RequestGrab:FireServer(pet)
local held = waitFor(function() return pet:GetAttribute("CarriedBy") == player.UserId end, 4)
check(held ~= nil, "grabbed the pet")
-- carry it home
local before = workspace:GetAttribute("SquadPool") or 0
local bank
if MAP == "Lighthouse" then
	bank = workspace.Map.Yard.Van.BankZone
else
	local folder = ({ Carnival = "Map2", Greenhouse = "Map3" })[MAP]
	local model = ({ Carnival = "MoonlightCarnival", Greenhouse = "Greenhouse" })[MAP]
	bank = workspace[folder][model].BankZone
end
tp(CFrame.new(bank.Position + Vector3.new(0, 3, 0)))
check(waitFor(function() return (workspace:GetAttribute("SquadPool") or 0) > before end, 8) ~= nil, "pet banked (pool " .. before .. " -> " .. tostring(workspace:GetAttribute("SquadPool")) .. ")")
return (if fails == 0 then "ALL PASS\n" else fails .. " FAILED\n") .. table.concat(out, "\n")
