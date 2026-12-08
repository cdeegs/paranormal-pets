--!strict
-- GhostController: ghost float controls, pings and the poof effect.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 6. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local GhostController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function GhostController:Init() end

-- Start: runs after every controller has run Init. May yield.
function GhostController:Start() end

return GhostController
