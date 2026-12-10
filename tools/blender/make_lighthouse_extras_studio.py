"""Studio install file for the lighthouse extras (shipwreck island, basement, spooky sea). Plain Python, no Blender.
Run after make_lighthouse_extras.py:  python tools/blender/make_lighthouse_extras_studio.py <projectDir>
Writes <projectDir>/art/LighthouseExtrasInstall.rbxmx: insert into ServerStorage, import art/glb/lighthouse_extras.glb with the 3D Importer,
then in the command bar (Edit mode): require(game.ServerStorage.LighthouseExtrasInstall.LighthouseExtrasPlace), save, publish.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
ART = os.path.join(PROJECT, "art")


def main():
    data = json.load(open(os.path.join(ART, "glb", "lighthouse_extras.json"), encoding="utf8"))
    slim = {"meshes": {k: {kk: vv for kk, vv in v.items() if kk in ("center", "glow", "section")} for k, v in data["meshes"].items()},
            "colliders": data["colliders"], "lights": data["lights"], "markers": data["markers"]}
    tpl = open(os.path.join(HERE, "lighthouse_extras_template.lua"), encoding="utf8").read()
    module = open(os.path.join(HERE, "LighthouseExtras_module.luau"), encoding="utf8").read()
    s = tpl.replace("__JSON__", json.dumps(slim, separators=(",", ":"))).replace("__MODULE__", module)
    mod = ('<Item class="ModuleScript" referent="R2"><Properties><string name="Name">LighthouseExtrasPlace</string>'
           f'<ProtectedString name="Source"><![CDATA[{s}]]></ProtectedString></Properties></Item>')
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
           f'<Item class="Folder" referent="R1"><Properties><string name="Name">LighthouseExtrasInstall</string></Properties>{mod}</Item></roblox>')
    out = os.path.join(ART, "LighthouseExtrasInstall.rbxmx")
    open(out, "w", encoding="utf8").write(xml)
    print("WROTE", out, os.path.getsize(out), "meshes", len(slim["meshes"]), "colliders", len(slim["colliders"]), "lights", len(slim["lights"]),
          "markers", len(slim["markers"]))


if __name__ == "__main__":
    main()
