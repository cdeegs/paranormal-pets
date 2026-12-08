--!strict
-- CameraController: the third-person camera behind the dog.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 1. Booted by Main.client (ORDER).
-- Client code only asks the server (Net.Client.fire) and shows effects. It never decides outcomes.
local CameraController = {}

-- Init: runs once when the client starts, before any Start. Must not yield.
function CameraController:Init() end

-- Start: runs after every controller has run Init. May yield.
function CameraController:Start() end

return CameraController
