--!strict
-- CreatureService: spawning creatures and relics, and dropped creatures running back to their room (Batch 4 adds spawn points).
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 3. Booted by Main.server (ORDER).
local CreatureService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function CreatureService:Init() end

-- Start: runs after every service has run Init. May yield.
function CreatureService:Start() end

return CreatureService
