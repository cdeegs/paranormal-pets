# Pre-publish check

Run before every publish. It boots the game, walks a real dog into every map, frees a pet, carries it to the bank, ends the night
and reads the console. A publish only goes out when every line says PASS.

Order (Studio MCP, Play mode, solo):
1. `start_stop_play` true, wait for the dog to spawn in the lobby.
2. Server datamodel: run `server_check.luau`. Static checks: boot line, every remote exists, every map has its bank, spawn point,
   pet markers and monster route, and each monster route leg is walkable (raycast + pathfinding, body width).
3. For each map in `Lighthouse`, `Carnival`, `Greenhouse`:
   - Client datamodel: run `night_bot.luau` with `MAP = "<id>"` on the first line. It steps onto the portal, waits for the night,
     frees the nearest pet, grabs it, carries it to the bank and checks SquadPool went up. Returns PASS/FAIL lines.
   - Server datamodel: `workspace:SetAttribute("StudioEndNight", true)` ends the night (Studio only, ExpeditionService).
   - Client: wait for RunState Lobby again (the bot's next run waits for it by itself).
4. Server datamodel: run `console_check.luau`: any error since boot fails the check (warnings are listed, not failed).
5. `start_stop_play` false.

`tools/zfight/scan.luau` (Studio parts) and `tools/zfight/glb_zfight.py` (inside Blender meshes) are the z-fighting checks; run them
after any map art change.
