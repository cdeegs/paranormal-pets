--!strict
-- CarryService: who is carrying what. Grab, drop and toss checks, and the BallSocket from the Jaw.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 2. Booted by Main.server (ORDER).
local CarryService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function CarryService:Init() end

-- Start: runs after every service has run Init. May yield.
function CarryService:Start() end

return CarryService
