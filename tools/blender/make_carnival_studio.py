"""Makes the Studio install files for map 2 (Moonlight Carnival), phase 1. Plain Python, no Blender.
Run after make_carnival.py / make_ringmaster.py:  python tools/blender/make_carnival_studio.py <projectDir> [originY]
Writes (under <projectDir>/art):
  blender/carnival/carnival_place_in_studio.lua   command bar, after the 3D Importer brought in glb/carnival/carnival.glb
  blender/carnival/ringmaster_rig_in_studio.lua   command bar, after the 3D Importer brought in glb/ringmaster.glb
  CarnivalInstall.rbxmx                           insert into ServerStorage: the changed game scripts + one module per install step
  blender/carnival/carnival_sync_command.lua       the three command-bar lines to run, in order
The map's local origin goes to world (-1500, originY, 0): far west of the lighthouse (z ~0..215) and the lobby.
"""
import json
import os
import sys
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
PROJECT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OY = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
ART = os.path.join(PROJECT, "art")
OX, OZ = -1500.0, 0.0

SYNC = [  # (repo file, Studio parent path, class)
    ("games/paranormal-pets/src/ReplicatedStorage/Shared/Game/Remotes.luau", "ReplicatedStorage/Shared/Game", "ModuleScript"),
    ("games/paranormal-pets/src/ServerScriptService/Services/Pets/LobbyService.luau", "ServerScriptService/Services/Pets", "ModuleScript"),
    ("games/paranormal-pets/src/StarterPlayer/StarterPlayerScripts/Controllers/Pets/AdminController.luau",
     "StarterPlayer/StarterPlayerScripts/Controllers/Pets", "ModuleScript"),
]


def compact(obj):
    return json.dumps(obj, separators=(",", ":"))


def main():
    out = os.path.join(ART, "blender", "carnival")
    os.makedirs(out, exist_ok=True)
    data = json.load(open(os.path.join(ART, "glb", "carnival", "carnival.json"), encoding="utf8"))
    slim = {"meshes": {k: {kk: vv for kk, vv in v.items() if kk in ("center", "glow", "rotate", "hang", "bank", "section", "tris")}
                       for k, v in data["meshes"].items()},
            "colliders": data["colliders"], "lights": data["lights"], "spawn": data["spawn"]}
    tpl = open(os.path.join(HERE, "carnival_place_template.lua"), encoding="utf8").read()
    module = open(os.path.join(HERE, "CarnivalArt_module.luau"), encoding="utf8").read()
    s = tpl.replace("__JSON__", compact(slim)).replace("__MODULE__", module)
    s = s.replace("__OX__", repr(OX)).replace("__OY__", repr(OY)).replace("__OZ__", repr(OZ))
    s_place = s
    open(os.path.join(out, "carnival_place_in_studio.lua"), "w", encoding="utf8").write(s)

    rdata = json.load(open(os.path.join(ART, "glb", "ringmaster.json"), encoding="utf8"))
    rtpl = open(os.path.join(HERE, "ringmaster_rig_template.lua"), encoding="utf8").read()
    s_rig = rtpl.replace("__JSON__", compact(rdata))
    open(os.path.join(out, "ringmaster_rig_in_studio.lua"), "w", encoding="utf8").write(s_rig)

    # One model file for Studio: ServerStorage.CarnivalInstall with Sync (the changed game scripts, each with a Path), and modules that do each
    # step when required from the command bar (so nothing long has to be pasted): DoSync, BuildRemotes, CarnivalPlace, RingmasterRig.
    n = [0]

    def item(cls, name, source=None, children=""):
        n[0] += 1
        props = f'<string name="Name">{escape(name)}</string>'
        if source is not None:
            props += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
        return f'<Item class="{cls}" referent="R{n[0]}"><Properties>{props}</Properties>{children}</Item>'

    sync_items = []
    for path, parent, cls in SYNC:
        src = open(os.path.join(REPO, path), encoding="utf8").read()
        name = os.path.splitext(os.path.basename(path))[0]
        n[0] += 1
        pv = (f'<Item class="StringValue" referent="R{n[0]}"><Properties><string name="Name">Path</string>'
              f'<string name="Value">{escape(parent)}</string></Properties></Item>')
        sync_items.append(item(cls, name, src, pv))
    do_sync = ("local f=script.Parent:FindFirstChild('Sync') assert(f,'no Sync folder (already synced?)') local n=0 "
               "for _,s in f:GetChildren() do local path=s:FindFirstChild('Path') local parent=nil for seg in string.gmatch(path.Value,'[^/]+') do "
               "if parent then parent=parent:FindFirstChild(seg) assert(parent,'missing '..path.Value) else parent=game:GetService(seg) end end "
               "local old=parent:FindFirstChild(s.Name) if old then old:Destroy() end path:Destroy() s.Parent=parent n+=1 end f:Destroy() "
               "return 'PXS synced '..n..' scripts'")
    build_remotes = open(os.path.join(REPO, "kit", "tools", "build_remotes.luau"), encoding="utf8").read()
    children = (item("Folder", "Sync", None, "".join(sync_items)) + item("ModuleScript", "DoSync", do_sync)
                + item("ModuleScript", "BuildRemotes", build_remotes)
                + item("ModuleScript", "CarnivalPlace", s_place + "\nreturn 'PXC done'\n")
                + item("ModuleScript", "RingmasterRig", s_rig + "\nreturn 'PXR done'\n"))
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">' + item("Folder", "CarnivalInstall", None, children)
           + "</roblox>")
    open(os.path.join(ART, "CarnivalInstall.rbxmx"), "w", encoding="utf8").write(xml)
    cmd = ("-- Command bar, Studio EDIT mode, after inserting art/CarnivalInstall.rbxmx into ServerStorage:\n"
           "-- 1) scripts + remotes:   local I=game.ServerStorage.CarnivalInstall print(require(I.DoSync)) print(require(I.BuildRemotes))\n"
           "-- 2) after importing art/glb/carnival/carnival.glb:   print(require(game.ServerStorage.CarnivalInstall.CarnivalPlace))\n"
           "-- 3) after importing art/glb/ringmaster.glb:   print(require(game.ServerStorage.CarnivalInstall.RingmasterRig))"
           " game.ServerStorage.CarnivalInstall:Destroy()\n")
    open(os.path.join(out, "carnival_sync_command.lua"), "w", encoding="utf8").write(cmd)
    for f in ("carnival_place_in_studio.lua", "ringmaster_rig_in_studio.lua", "carnival_sync_command.lua"):
        print("WROTE", os.path.join(out, f), os.path.getsize(os.path.join(out, f)))
    print("WROTE", os.path.join(ART, "CarnivalInstall.rbxmx"))


main()
