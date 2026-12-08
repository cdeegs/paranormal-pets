--!strict
-- SimKit/Twist: the ONE game-specific module of a SimKit game (the SimKit analogue of a TableKit Mode). The kit ships
-- this no-op; a game overlays its own file at the same path (games/<slug>/src/ServerScriptService/Services/SimKit/
-- Twist.luau) to add its originality twist on top of the shared systems, using only the SimCore signals:
--   SimCore.Theft(event, carry, thief?, owner?)   Started | Delivered | Recovered | Returned
--   SimCore.UnitAdded(player, uid, unit, source)  Start | Conveyor | Stock | Roll | RobuxRoll | Steal | Returned
--   SimCore.UnitsChanged(player)
-- Start() is called once by ProgressService.Start after every SimKit service started (never in an idle place).
-- Rules: no runtime Instance.new for world/UI (Clone authored templates), money only through EconomyService, pure
-- rules in Shared with a spec. Worked example: games/steal-a-comet (the stardust trail).
local Twist = {
	Name = "None",
}

function Twist.Start() end

return Twist
