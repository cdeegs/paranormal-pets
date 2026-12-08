--!strict
-- FormService: banked creatures unlock Forms for the whole squad; equip a Form; the Collection Book data.
-- Empty shell from Batch 0 (Setup). The real code arrives in Batch 7. Booted by Main.server (ORDER).
local FormService = {}

-- Init: runs once when the server starts, before any Start. Must not yield.
function FormService:Init() end

-- Start: runs after every service has run Init. May yield.
function FormService:Start() end

return FormService
