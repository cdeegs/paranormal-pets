--!strict
-- DogService: stamina, sprint speed and barks. The server owns WalkSpeed and the bark cooldown.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 1. Booted by Main.server (ORDER).
local DogService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function DogService:Init() end

-- Start: runs after every service has run Init. May yield.
function DogService:Start() end

return DogService
