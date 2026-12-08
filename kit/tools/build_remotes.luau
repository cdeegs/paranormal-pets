--!strict
-- kit/tools/build_remotes: EDIT-TIME builder for ReplicatedStorage.Remotes (Game Bible 10, Studio Build Rules).
-- Run in Studio EDIT mode (MCP execute_luau or the command bar), then SAVE the place. Idempotent: re-running creates
-- only what is missing, replaces a remote whose class changed, never duplicates. Nothing creates remotes at runtime;
-- Net.Server.boot() errors at play time if one is missing.
-- Source of names: ReplicatedStorage.Shared.Net.Remotes (core + genre fragments). Studio caches required modules for
-- the session, so this requires a fresh CLONE of the Shared folder (Remotes uses relative requires for that reason)
-- and only falls back to the cached module if the clone can't be required.
-- Returns a one-line summary (execute_luau shows it). No task.wait here (it made MCP re-run builders in race-ducks).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local PRUNE = false -- true = delete remotes that are not in the registry (default: just list them)
local CLASS_FOR: { [string]: string } = { Event = "RemoteEvent", Unreliable = "UnreliableRemoteEvent", Function = "RemoteFunction" }

type Def = { dir: string, kind: string }

local function loadRegistry(): ({ [string]: Def }, string)
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local net = if shared then shared:FindFirstChild("Net") else nil
	local source = if net then net:FindFirstChild("Remotes") else nil
	if shared == nil or source == nil then
		error("[build_remotes] ReplicatedStorage.Shared.Net.Remotes is missing: install the kit's src first (Starter Kit.md)")
	end
	local copy = shared:Clone()
	copy.Name = "__RemotesBuild"
	copy.Parent = ServerStorage
	local copiedNet = copy:FindFirstChild("Net")
	local copiedRemotes = if copiedNet then copiedNet:FindFirstChild("Remotes") else nil
	local ok, result = pcall(require, copiedRemotes)
	copy:Destroy()
	if ok and type(result) == "table" then
		return result :: { [string]: Def }, "fresh copy"
	end
	local cached = require(ReplicatedStorage.Shared.Net.Remotes) :: { [string]: any }
	return cached :: { [string]: Def }, "cached module"
end

local registry, how = loadRegistry()

local created, replaced, kept = 0, 0, 0
local folder = ReplicatedStorage:FindFirstChild("Remotes")
if folder ~= nil and not folder:IsA("Folder") then
	folder:Destroy()
	folder = nil
end
if folder == nil then
	local made = Instance.new("Folder")
	made.Name = "Remotes"
	made.Parent = ReplicatedStorage
	folder = made
	created += 1
end
local remotes = folder :: Instance

local names: { string } = {}
for name in registry do
	table.insert(names, name)
end
table.sort(names)

for _, name in names do
	local def = registry[name]
	local want = CLASS_FOR[def.kind]
	if want == nil then
		error(`[build_remotes] Remotes.{name} has unknown kind {def.kind}`)
	end
	local existing = remotes:FindFirstChild(name)
	if existing ~= nil and existing.ClassName == want then
		kept += 1
	else
		if existing ~= nil then
			existing:Destroy()
			replaced += 1
		else
			created += 1
		end
		local remote = Instance.new(want)
		remote.Name = name
		remote.Parent = remotes
	end
end

local extras: { string } = {}
for _, child in remotes:GetChildren() do
	if registry[child.Name] == nil then
		table.insert(extras, child.Name)
		if PRUNE then
			child:Destroy()
		end
	end
end
table.sort(extras)

local summary = string.format(
	"[build_remotes] %d remotes from the registry (%s): %d created, %d replaced, %d kept%s. Now SAVE the place.",
	#names,
	how,
	created,
	replaced,
	kept,
	if #extras > 0 then string.format("; not in registry (%s): %s", if PRUNE then "deleted" else "kept", table.concat(extras, ", ")) else ""
)
print(summary)
return summary
