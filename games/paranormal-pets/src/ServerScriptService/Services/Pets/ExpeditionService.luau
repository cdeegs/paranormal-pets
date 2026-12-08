--!strict
-- ExpeditionService: one run: lobby, countdown, the Dawn timer, banking at the van and the end of the run.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 4. Booted by Main.server (ORDER).
local ExpeditionService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function ExpeditionService:Init() end

-- Start: runs after every service has run Init. May yield.
function ExpeditionService:Start() end

return ExpeditionService
