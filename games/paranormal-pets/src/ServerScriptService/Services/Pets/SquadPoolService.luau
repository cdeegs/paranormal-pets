--!strict
-- SquadPoolService: the shared squad coin pool for this run, and the even split on the results screen (Batch 6).
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 4. Booted by Main.server (ORDER).
local SquadPoolService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function SquadPoolService:Init() end

-- Start: runs after every service has run Init. May yield.
function SquadPoolService:Start() end

return SquadPoolService
