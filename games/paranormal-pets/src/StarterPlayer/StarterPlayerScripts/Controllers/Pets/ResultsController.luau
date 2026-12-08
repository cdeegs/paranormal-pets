--!strict
-- ResultsController: the results screen with the even coin split.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 6. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local ResultsController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function ResultsController:Init() end

-- Start: runs after every controller has run Init. May yield.
function ResultsController:Start() end

return ResultsController
