--!strict
-- ExpeditionController: the Dawn timer, the squad pool counter and the van marker.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 4. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local ExpeditionController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function ExpeditionController:Init() end

-- Start: runs after every controller has run Init. May yield.
function ExpeditionController:Start() end

return ExpeditionController
