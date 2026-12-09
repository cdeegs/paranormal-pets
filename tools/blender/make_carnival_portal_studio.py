"""Makes the Studio install for carnival RUNS + the lobby portal (plain Python, no Blender).
Run after make_carnival_portal.py:  python tools/blender/make_carnival_portal_studio.py <projectDir>
Writes art/CarnivalRunInstall.rbxmx (insert into ServerStorage) with:
  Sync/...       the changed game scripts, each with a Path (DoSync moves them into place, replacing the old ones)
  DoSync         require it: does the sync
  BuildRemotes   require it: kit/tools/build_remotes.luau (fresh remotes from the registry)
  CarnivalRun    require it after the 3D Importer brought in art/glb/carnival/carnival_portal.glb: portal, loot markers, train bank disc, store
Command bar (Edit mode):
  1) local I=game.ServerStorage.CarnivalRunInstall print(require(I.DoSync)) print(require(I.BuildRemotes))
  2) (import carnival_portal.glb)  print(require(game.ServerStorage.CarnivalRunInstall.CarnivalRun)) game.ServerStorage.CarnivalRunInstall:Destroy()
"""
import json
import os
import sys
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
PROJECT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
ART = os.path.join(PROJECT, "art")
O = (-1500.0, 0.0, 0.0)  # the carnival's local origin (make_carnival_studio.py)
P = (1546.0, 0.0, 70.0)  # the portal: lobby centre (1500, 0) + (46, 70), east of the lighthouse gate

G = "games/paranormal-pets/src/"
SYNC = [  # (repo file, Studio parent path)
    (G + "ReplicatedStorage/Shared/Config/Progression.luau", "ReplicatedStorage/Shared/Config"),
    (G + "ReplicatedStorage/Shared/Config/Expedition.luau", "ReplicatedStorage/Shared/Config"),
    (G + "ReplicatedStorage/Shared/Pets/MapPlaces.luau", "ReplicatedStorage/Shared/Pets"),
    (G + "ReplicatedStorage/Shared/Pets/Tests/ProgressionRules.spec.luau", "ReplicatedStorage/Shared/Pets/Tests"),
    (G + "ServerScriptService/Services/Pets/LobbyService.luau", "ServerScriptService/Services/Pets"),
    (G + "ServerScriptService/Services/Pets/ExpeditionService.luau", "ServerScriptService/Services/Pets"),
    (G + "ServerScriptService/Services/Pets/CreatureService.luau", "ServerScriptService/Services/Pets"),
    (G + "StarterPlayer/StarterPlayerScripts/Controllers/Pets/CarryController.luau", "StarterPlayer/StarterPlayerScripts/Controllers/Pets"),
    (G + "StarterPlayer/StarterPlayerScripts/Controllers/Pets/ExpeditionController.luau", "StarterPlayer/StarterPlayerScripts/Controllers/Pets"),
    (G + "StarterPlayer/StarterPlayerScripts/Controllers/Pets/FxController.luau", "StarterPlayer/StarterPlayerScripts/Controllers/Pets"),
    ("tools/blender/CarnivalArt_module.luau", "ServerStorage", "CarnivalArt"),
]

# Loot + patrol markers, carnival local coords: (name, kind, x, z, ray-from height, tier). The ray drops onto the colliders, so a marker on a
# catwalk starts just above that catwalk. Tier 1 = midway/paths, 2 = plaza/wheel/tent floor, 3 = big top catwalks + funhouse maze.
MARKERS = [
    ("C01", "Creature", -8, 30, 6, 1), ("C02", "Creature", 8, 72, 6, 1), ("C03", "Creature", 125, 20, 6, 1),
    ("C04", "Creature", -20, -10, 6, 2), ("C05", "Creature", -77, -15, 4, 2), ("C06", "Creature", -112, -15, 6, 2),
    ("C07", "Creature", 85, 9.5, 17, 3), ("C08", "Creature", 97, -10, 31, 3), ("C09", "Creature", -4, -91, 6, 3),
    ("C10", "Creature", 20, -107, 6, 3),
    ("R01", "Relic", 8, 36, 6, 1), ("R02", "Relic", -8, 58, 6, 1), ("R03", "Relic", -50, 98, 6, 1), ("R04", "Relic", 50, 98, 6, 1),
    ("R05", "Relic", 0, -125, 6, 1), ("R06", "Relic", -125, -60, 6, 1),
    ("R07", "Relic", 19, 10, 6, 2), ("R08", "Relic", 78, -24, 6, 2), ("R09", "Relic", -85, 8, 6, 2),
    ("R10", "Relic", 64.1, -40.9, 17, 3), ("R11", "Relic", 114.5, -20, 17, 3), ("R12", "Relic", 73, -20, 31, 3),
    ("R13", "Relic", -20, -99, 6, 3), ("R14", "Relic", 12, -83, 6, 3),
    # The Ringmaster's future patrol loop (hook only; check each straight leg is clear before he walks it).
    ("Patrol_01", "Patrol", 0, 100, 6, 1), ("Patrol_02", "Patrol", 0, 60, 6, 1), ("Patrol_03", "Patrol", 0, 26, 6, 1),
    ("Patrol_04", "Patrol", -40, -2, 6, 2), ("Patrol_05", "Patrol", -100, 20, 6, 2), ("Patrol_06", "Patrol", -60, -60, 6, 2),
    ("Patrol_07", "Patrol", 0, -60, 6, 3), ("Patrol_08", "Patrol", 50, -60, 6, 3), ("Patrol_09", "Patrol", 85, -50, 6, 3),
    ("Patrol_10", "Patrol", 50, -18, 6, 2), ("Patrol_11", "Patrol", 30, 26, 6, 1), ("Patrol_12", "Patrol", 0, 86, 6, 1),
]
BANK = (-7.5, 1.65, 120.5)  # on the platform edge at the first car's door (the car floor is at 2.0)


def main():
    pdata = json.load(open(os.path.join(ART, "glb", "carnival", "carnival_portal.json"), encoding="utf8"))
    data = {"meshes": {k: {kk: vv for kk, vv in v.items() if kk in ("center", "glow")} for k, v in pdata["meshes"].items()},
            "markers": [list(m) for m in MARKERS], "bank": list(BANK)}
    tpl = open(os.path.join(HERE, "carnival_run_template.lua"), encoding="utf8").read()
    s = tpl.replace("__JSON__", json.dumps(data, separators=(",", ":")))
    for k, v in zip(("__OX__", "__OY__", "__OZ__", "__PX__", "__PY__", "__PZ__"), O + P):
        s = s.replace(k, repr(v))
    n = [0]

    def item(cls, name, source=None, children=""):
        n[0] += 1
        props = f'<string name="Name">{escape(name)}</string>'
        if source is not None:
            props += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
        return f'<Item class="{cls}" referent="R{n[0]}"><Properties>{props}</Properties>{children}</Item>'

    sync_items = []
    for entry in SYNC:
        path, parent = entry[0], entry[1]
        name = entry[2] if len(entry) > 2 else os.path.splitext(os.path.basename(path))[0]
        src = open(os.path.join(REPO, path), encoding="utf8").read()
        n[0] += 1
        pv = (f'<Item class="StringValue" referent="R{n[0]}"><Properties><string name="Name">Path</string>'
              f'<string name="Value">{escape(parent)}</string></Properties></Item>')
        sync_items.append(item("ModuleScript", name, src, pv))
    do_sync = ("local f=script.Parent:FindFirstChild('Sync') assert(f,'no Sync folder (already synced?)') local n=0 "
               "for _,s in f:GetChildren() do local path=s:FindFirstChild('Path') local parent=nil for seg in string.gmatch(path.Value,'[^/]+') do "
               "if parent then parent=parent:FindFirstChild(seg) assert(parent,'missing '..path.Value) else parent=game:GetService(seg) end end "
               "local old=parent:FindFirstChild(s.Name) if old then old:Destroy() end path:Destroy() s.Parent=parent n+=1 end f:Destroy() "
               "return 'PXS synced '..n..' scripts'")
    build_remotes = open(os.path.join(REPO, "kit", "tools", "build_remotes.luau"), encoding="utf8").read()
    children = (item("Folder", "Sync", None, "".join(sync_items)) + item("ModuleScript", "DoSync", do_sync)
                + item("ModuleScript", "BuildRemotes", build_remotes)
                + item("ModuleScript", "CarnivalRun", s + "\nreturn 'PXP done'\n"))
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">' + item("Folder", "CarnivalRunInstall", None, children)
           + "</roblox>")
    out = os.path.join(ART, "CarnivalRunInstall.rbxmx")
    open(out, "w", encoding="utf8").write(xml)
    print("WROTE", out, os.path.getsize(out), "sync", len(SYNC), "markers", len(MARKERS))


main()
