--!strict
-- DogController: phone and PC controls: sprint button, bark button, stamina bar.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 1. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local DogController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function DogController:Init() end

-- Start: runs after every controller has run Init. May yield.
function DogController:Start() end

return DogController
