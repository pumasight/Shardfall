#!/usr/bin/env python3
# Shardfall - GPL-3.0-or-later
# Fills the "covers" lists in tests/manifest.json: which scripts/*.gd files each test mode exercises directly.
# A test covers a script when its file names the script's G.<Const> (from the preload table in g.gd), a
# res://scripts/x.gd path, or a class_name, plus scripts/<mode>.gd when that exists. Core files that every
# test touches (g.gd, main.gd, unit.gd ...) are NOT listed here: tools/check.sh --changed treats a change to them as "run all fast modes".
# Run: python3 tools/fill_covers.py   (rewrites the file, keeping one mode per line). Re-run after adding a test.
import json, os, re, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.chdir(root)
CORE = {"g.gd", "main.gd", "unit.gd", "entity.gd", "building.gd", "features.gd"}
consts = {}
for m in re.finditer(r'const (\w+)\s*=\s*preload\("res://scripts/([\w/]+\.gd)"\)', open("scripts/g.gd").read()):
    consts[m.group(1)] = m.group(2)
classes = {}
for f in os.listdir("scripts"):
    if f.endswith(".gd"):
        m = re.search(r'^class_name (\w+)', open("scripts/" + f).read(), re.M)
        if m:
            classes[m.group(1)] = f
lines = open("tests/manifest.json").read().split("\n")
out = []
for ln in lines:
    m = re.search(r'"mode":"(\w+)"', ln)
    if not m:
        out.append(ln); continue
    mode = m.group(1)
    cov = set()
    tf = "scripts/tests/%s_test.gd" % mode
    text = open(tf).read() if os.path.exists(tf) else ""
    for c, f in consts.items():
        if re.search(r'\bG\.%s\b' % c, text):
            cov.add(f)
    for f in re.findall(r'res://scripts/([\w/]+\.gd)', text):
        cov.add(f)
    for c, f in classes.items():
        if re.search(r'\b%s\b' % c, text):
            cov.add(f)
    if os.path.exists("scripts/%s.gd" % mode):
        cov.add("%s.gd" % mode)
    cov = sorted("scripts/" + x for x in cov if x not in CORE and not x.startswith("tests/"))
    if '"scripts/*"' in ln:
        out.append(ln); continue   # parseall: covers everything, keep by hand
    ln = re.sub(r'"covers":\[[^\]]*\]', '"covers":' + json.dumps(cov, separators=(",", ":")), ln)
    out.append(ln)
open("tests/manifest.json", "w").write("\n".join(out))
json.loads(open("tests/manifest.json").read())   # still valid JSON
print("covers filled")
