--!strict
-- CarryController: grab and toss input, the charge bar, and the dangle feel on your own screen.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 2. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local CarryController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function CarryController:Init() end

-- Start: runs after every controller has run Init. May yield.
function CarryController:Start() end

return CarryController
