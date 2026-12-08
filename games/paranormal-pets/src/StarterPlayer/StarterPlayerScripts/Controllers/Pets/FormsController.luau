--!strict
-- FormsController: the equip screen, the Collection Book and the New Form! pop-up.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 7. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local FormsController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function FormsController:Init() end

-- Start: runs after every controller has run Init. May yield.
function FormsController:Start() end

return FormsController
