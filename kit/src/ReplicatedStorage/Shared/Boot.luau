--!strict
-- Shared/Boot: the Init -> Start loader both Main scripts use (race-ducks Main pattern, Game Bible 49).
--   1. require every module in ORDER, each in pcall (one broken module warns instead of stopping the boot)
--   2. warn about ORDER entries with no module, and modules that are NOT in ORDER (they would silently never run)
--   3. call every module's Init(self), then every Start(self), each in pcall
-- ORDER entries may be folder paths ("TableKit/TableKitService"). Folders are namespaces: only ModuleScripts that are
-- DIRECT children of the container count as boot candidates for the "not in ORDER" warning, so a kit's helpers,
-- modes and specs (Services/TableKit/Modes/*, .../Tests/*) are never mistaken for services.
-- `plan` and `phases` are pure (spec: tests/Boot.spec).
export type Entry = { name: string, module: any } -- any: each module is its own table type; they share Init/Start
export type Report = { loaded: number, failed: { string }, missing: { string }, unlisted: { string } }
export type Log = (message: string) -> ()

local Boot = {}

-- Pure: compare ORDER with the modules that exist. Returns (missing, unlisted, duplicates).
function Boot.plan(order: { string }, available: { string }): ({ string }, { string }, { string })
	local listed: { [string]: boolean } = {}
	local duplicates: { string } = {}
	for _, name in order do
		if listed[name] then
			table.insert(duplicates, name)
		end
		listed[name] = true
	end
	local present: { [string]: boolean } = {}
	for _, name in available do
		present[name] = true
	end
	local missing: { string } = {}
	for _, name in order do
		if not present[name] and not table.find(missing, name) then
			table.insert(missing, name)
		end
	end
	local unlisted: { string } = {}
	for _, name in available do
		if not listed[name] then
			table.insert(unlisted, name)
		end
	end
	table.sort(unlisted)
	return missing, unlisted, duplicates
end

-- Pure: run each phase over every entry in order, pcall-guarded. Returns "Name.Phase: error" strings.
function Boot.phases(entries: { Entry }, phases: { string }, log: Log): { string }
	local failures: { string } = {}
	for _, phase in phases do
		for _, entry in entries do
			local fn = if type(entry.module) == "table" then entry.module[phase] else nil
			if type(fn) == "function" then
				local ok, err = pcall(fn, entry.module)
				if not ok then
					local line = `{entry.name}.{phase}: {err}`
					table.insert(failures, line)
					log(line)
				end
			end
		end
	end
	return failures
end

-- Boot candidates: the ModuleScripts that are direct children of `container` (Folders are namespaces).
function Boot.listModules(container: Instance): { string }
	local out: { string } = {}
	for _, child in container:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(out, child.Name)
		end
	end
	table.sort(out)
	return out
end

-- Finds "A/B" under container. With waitSeconds, waits for each step (client: modules may still be replicating).
function Boot.find(container: Instance, path: string, waitSeconds: number?): Instance?
	local node: Instance = container
	for _, name in string.split(path, "/") do
		local child: Instance?
		if waitSeconds then
			child = node:WaitForChild(name, waitSeconds)
		else
			child = node:FindFirstChild(name)
		end
		if child == nil then
			return nil
		end
		node = child
	end
	return node
end

-- The whole boot for one side. label = "server" / "client".
function Boot.run(container: Instance, order: { string }, label: string, waitSeconds: number?): Report
	local started = os.clock()
	local function log(message: string)
		warn(`[Boot] {label} {message}`)
	end
	local entries: { Entry } = {}
	local failed: { string } = {}
	for _, name in order do
		local inst = Boot.find(container, name, waitSeconds)
		if inst ~= nil and inst:IsA("ModuleScript") then
			local ok, result = pcall(require, inst)
			if ok then
				table.insert(entries, { name = name, module = result })
			else
				table.insert(failed, `{name}: {result}`)
				log(`require failed: {name}: {result}`)
			end
		end
	end
	local available = Boot.listModules(container)
	for _, entry in entries do
		if string.find(entry.name, "/", 1, true) then
			table.insert(available, entry.name) -- a listed folder path that resolved
		end
	end
	local missing, unlisted, duplicates = Boot.plan(order, available)
	for _, name in missing do
		log(`{container.Name}.{name} is in ORDER but has no ModuleScript`)
	end
	for _, name in unlisted do
		log(`{container.Name}.{name} is not in ORDER, so it never starts. Add it to ORDER in Main.`)
	end
	for _, name in duplicates do
		log(`{name} is listed twice in ORDER`)
	end
	for _, line in Boot.phases(entries, { "Init", "Start" }, log) do
		table.insert(failed, line)
	end
	print(string.format("[Boot] %s booted %d modules in %.2fs (%d problems)", label, #entries, os.clock() - started, #failed + #missing + #unlisted))
	return { loaded = #entries, failed = failed, missing = missing, unlisted = unlisted }
end

return Boot
