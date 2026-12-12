"""Prints a Luau script that turns the Studio copy of each given script (equal to git HEAD) into the working-tree copy.

Usage (from games/paranormal-pets/src):  python -I -X utf8 ../../../tools/sync/mkedits.py <path relative to src> ...
Each edit is (first line, last line, new text) against the HEAD source, applied from the bottom up, so no text has to match.
Run the printed script with the Studio MCP execute_luau (Edit datamodel), then compare checksums with sums.py.
A new file (not in HEAD) is created with its whole source. Paths map to instances by folder: a/b/Name.luau -> game.a.b.Name
(.client.luau / .server.luau and dots in names are handled by walking FindFirstChild).
"""
import difflib, subprocess, sys, os

PREFIX = "games/paranormal-pets/src/"

def lua_str(s):
    n = 0
    while ("]" + "=" * n + "]") in s or s.endswith("]" + "=" * n):
        n += 1
    eq = "=" * n
    return "[" + eq + "[\n" + s + "]" + eq + "]"

def head(path):
    r = subprocess.run(["git", "show", "HEAD:" + PREFIX + path], capture_output=True)
    if r.returncode != 0:
        return None
    return r.stdout.decode("utf-8").replace("\r\n", "\n")

def inst_path(path):
    parts = path.split("/")
    name = parts[-1]
    cls = "ModuleScript"
    for suf, c in ((".client.luau", "LocalScript"), (".server.luau", "Script"), (".luau", "ModuleScript")):
        if name.endswith(suf):
            name, cls = name[: -len(suf)], c
            break
    return parts[:-1] + [name], cls

out = ["""local function find(parts, cls, create)
	local at = game
	for i, p in parts do
		local nxt = at:FindFirstChild(p)
		if nxt == nil and i == #parts and create then
			nxt = Instance.new(cls)
			nxt.Name = p
			nxt.Parent = at
		end
		assert(nxt, "missing " .. table.concat(parts, "."))
		at = nxt
	end
	return at
end
local function apply(parts, cls, edits, wantOld)
	local s = find(parts, cls, false)
	local src = string.gsub(s.Source, "\\r\\n", "\\n")
	local lines = string.split(src, "\\n")
	assert(#lines == wantOld, table.concat(parts, ".") .. ": Studio has " .. #lines .. " lines, HEAD has " .. wantOld)
	for _, e in edits do
		local new = if e[3] == "" then {} else string.split(string.sub(e[3], 1, -2), "\\n")
		for _ = e[1], e[2] do
			table.remove(lines, e[1])
		end
		for i, l in new do
			table.insert(lines, e[1] + i - 1, l)
		end
	end
	s.Source = table.concat(lines, "\\n")
	return table.concat(parts, ".") .. " ok"
end
local R = {}"""]

for path in sys.argv[1:]:
    new = open(path, "rb").read().decode("utf-8").replace("\r\n", "\n")
    old = head(path)
    parts, cls = inst_path(path)
    plist = "{" + ", ".join('"%s"' % p for p in parts) + "}"
    if old is None:
        out.append('do local s = find(%s, "%s", true) s.Source = %s table.insert(R, s:GetFullName() .. " created") end' % (plist, cls, lua_str(new)))
        continue
    a, b = old.split("\n"), new.split("\n")
    edits = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        text = "".join(l + "\n" for l in b[j1:j2])
        edits.append((i1 + 1, i2, text))
    edits.reverse()
    body = ",\n".join("{%d, %d, %s}" % (f, t, ('""' if x == "" else lua_str(x))) for f, t, x in edits)
    out.append("table.insert(R, apply(%s, \"%s\", {\n%s\n}, %d))" % (plist, cls, body, len(a)))
out.append('return table.concat(R, "\\n")')
sys.stdout.write("\n".join(out) + "\n")
