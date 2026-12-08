--!strict
-- GhostService: caught players become ghosts who float and ping. No revive in the MVP.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 6. Booted by Main.server (ORDER).
local GhostService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function GhostService:Init() end

-- Start: runs after every service has run Init. May yield.
function GhostService:Start() end

return GhostService
