# Studio patch for when the Rojo plugin is disconnected: builds a Luau script that
# turns Studio's copy of each file (which must equal git HEAD) into the disk copy, as
# find/replace hunks with enough context to be unique, and proves the hunks rebuild
# the disk file exactly. Paste the output into execute_luau (Edit datamodel): it
# checks each file's size and checksum before setting Source. A file not in HEAD yet is
# created whole (LocalScript, Script or ModuleScript, by its name), and so is one given as
# "+path=..." (when most of it changed: hunks would send it twice).
#   python tools/studio_patch.py out.lua . "src/shared/GameConfig.lua=game.ReplicatedStorage.Shared.GameConfig" ...
import difflib, subprocess, sys

out_path, repo = sys.argv[1], sys.argv[2]
lua = ["local function apply(m, hunks, size, sum)",
       "\tlocal s = m.Source",
       "\tfor _, h in hunks do",
       "\t\tlocal i, j = string.find(s, h[1], 1, true)",
       "\t\tassert(i, m.Name .. ': hunk not found: ' .. string.sub(h[1], 1, 50))",
       "\t\tassert(not string.find(s, h[1], j + 1, true), m.Name .. ': hunk not unique')",
       "\t\ts = string.sub(s, 1, i - 1) .. h[2] .. string.sub(s, j + 1)",
       "\tend",
       "\tlocal c = 0",
       "\tfor k = 1, #s do c = (c * 31 + string.byte(s, k)) % 1000000007 end",
       "\tassert(#s == size and c == sum, m.Name .. ': size/checksum mismatch ' .. #s)",
       "\tm.Source = s",
       "\treturn m.Name .. ' ok'",
       "end",
       "local function create(parent, name, class, s, size, sum)",
       "\tlocal c = 0",
       "\tfor k = 1, #s do c = (c * 31 + string.byte(s, k)) % 1000000007 end",
       "\tassert(#s == size and c == sum, name .. ': size/checksum mismatch ' .. #s)",
       "\tlocal m = parent:FindFirstChild(name)",
       "\tif m and m.ClassName ~= class then m:Destroy() m = nil end",
       "\tm = m or Instance.new(class)",
       "\tm.Name = name",
       "\tm.Source = s",
       "\tm.Parent = parent",
       "\treturn name .. ' created'",
       "end",
       "local done = {}"]

def checksum(b):
    c = 0
    for x in b:
        c = (c * 31 + x) % 1000000007
    return c

def ls(text):
    return "[=====[" + text + "]=====]"

for spec in sys.argv[3:]:
    path, inst = spec.split("=")
    whole = path.startswith("+")  # "+path": send it whole (when most of it changed)
    path = path.lstrip("+")
    shown = subprocess.run(["git", "-C", repo, "show", "HEAD:" + path], capture_output=True)
    new = open(repo + "/" + path, encoding="utf-8", newline="").read()
    if whole or shown.returncode != 0:
        # a file new since HEAD: made whole, as a LocalScript / Script / ModuleScript
        assert "]=====]" not in new and not new.startswith("\n")
        parent, name = inst.rsplit(".", 1)
        cls = "LocalScript" if path.endswith(".client.lua") else "Script" if path.endswith(".server.lua") else "ModuleScript"
        nb = new.encode("utf-8")
        lua.append("table.insert(done, create(%s, %r, %r, %s, %d, %d))" % (parent, name, cls, ls(new), len(nb), checksum(nb)))
        print(path, "new", cls, len(nb), "bytes")
        continue
    old = shown.stdout.decode("utf-8")
    a, b = old.splitlines(keepends=True), new.splitlines(keepends=True)
    hunks = []
    for tag, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        ctx = 1
        while True:
            s1, e1 = max(0, i1 - ctx), min(len(a), i2 + ctx)
            s2, e2 = j1 - (i1 - s1), j2 + (e1 - i2)
            o, n = "".join(a[s1:e1]), "".join(b[s2:e2])
            if o and old.count(o) == 1 and not o.startswith("\n") and not n.startswith("\n"):
                break
            ctx += 1
        hunks.append((s1, e1, s2, e2))
    # merge overlapping hunks
    merged = []
    for h in hunks:
        if merged and h[0] <= merged[-1][1]:
            p = merged[-1]
            merged[-1] = (p[0], max(p[1], h[1]), p[2], max(p[3], h[3]))
        else:
            merged.append(h)
    # prove it
    s = old
    pairs = []
    for s1, e1, s2, e2 in merged:
        o, n = "".join(a[s1:e1]), "".join(b[s2:e2])
        assert s.count(o) == 1, (path, o[:60])
        assert "]=====]" not in o + n
        s = s.replace(o, n)
        pairs.append((o, n))
    assert s == new, path
    nb = new.encode("utf-8")
    lua.append("table.insert(done, apply(%s, {" % inst)
    for o, n in pairs:
        lua.append("\t{ %s, %s }," % (ls(o), ls(n)))
    lua.append("}, %d, %d))" % (len(nb), checksum(nb)))
    print(path, len(pairs), "hunks", sum(len(n) for _, n in pairs), "chars new")
lua.append("return table.concat(done, ', ')")
open(out_path, "w", encoding="utf-8", newline="").write("\n".join(lua))
