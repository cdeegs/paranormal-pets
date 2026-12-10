"""Studio install file for the carnival fill pass (new rides, stalls, props on top of the placed Moonlight Carnival). Plain Python, no Blender.
Run after make_carnival.py:  python tools/blender/make_carnival_fill_studio.py <projectDir> [originY]
Writes <projectDir>/art/CarnivalFillInstall.rbxmx: insert into ServerStorage, import art/glb/carnival/carnival_fill.glb with the 3D Importer,
then in the command bar (Edit mode): require(game.ServerStorage.CarnivalFillInstall.CarnivalFill), save, publish.
"""
import json
import os
import sys
from xml.sax.saxutils import escape

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OY = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
ART = os.path.join(PROJECT, "art")
OX, OZ = -1500.0, 0.0  # same as make_carnival_studio.py


def main():
    data = json.load(open(os.path.join(ART, "glb", "carnival", "carnival_fill.json"), encoding="utf8"))
    slim = {"meshes": {k: {kk: vv for kk, vv in v.items() if kk in ("center", "glow", "rotate", "section")} for k, v in data["meshes"].items()},
            "colliders": data["colliders"], "lights": data["lights"], "markers": data["markers"]}
    tpl = open(os.path.join(HERE, "carnival_fill_template.lua"), encoding="utf8").read()
    s = tpl.replace("__JSON__", json.dumps(slim, separators=(",", ":")))
    s = s.replace("__OX__", repr(OX)).replace("__OY__", repr(OY)).replace("__OZ__", repr(OZ))
    mod = (f'<Item class="ModuleScript" referent="R2"><Properties><string name="Name">CarnivalFill</string>'
           f'<ProtectedString name="Source"><![CDATA[{s}]]></ProtectedString></Properties></Item>')
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
           f'<Item class="Folder" referent="R1"><Properties><string name="Name">{escape("CarnivalFillInstall")}</string></Properties>{mod}</Item>'
           '</roblox>')
    out = os.path.join(ART, "CarnivalFillInstall.rbxmx")
    open(out, "w", encoding="utf8").write(xml)
    print("WROTE", out, os.path.getsize(out), "meshes", len(slim["meshes"]), "colliders", len(slim["colliders"]),
          "lights", len(slim["lights"]), "markers", len(slim["markers"]))


if __name__ == "__main__":
    main()
