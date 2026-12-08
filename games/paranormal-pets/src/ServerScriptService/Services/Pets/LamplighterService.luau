--!strict
-- LamplighterService: the Lamplighter's brain: Patrol, Investigate, Chase, Search, Catch. Vision, hearing and pathfinding.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 5. Booted by Main.server (ORDER).
local LamplighterService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function LamplighterService:Init() end

-- Start: runs after every service has run Init. May yield.
function LamplighterService:Start() end

return LamplighterService
