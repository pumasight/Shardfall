#!/usr/bin/env python3
# Shardfall - GPL-3.0-or-later
"""REGRESSION SET (#206): objectives Tim reported BROKEN, the job fixed, and Tim later PASSED.
  python3 tools/regression.py --sync            add every such objective to data/regression_set.json
  python3 tools/regression.py --failed m1 m2    for each failed check mode that guards an objective: bump that objective's
                                                "rev" (it opens again for Tim), log REGRESSION in reports/test-results.md,
                                                print a line. The job must NOT silently fix it: Tim is told.
  python3 tools/regression.py --verify          every "checks" mode must exist in tests/manifest.json and not be "batch":false
An entry is {"id", "checks": [modes], "since"}. "checks" comes from the objective's optional "check" list in
data/test_objectives.json (the fix puts the headless test that proves it there). check.sh runs --verify and --failed.
"""
import datetime, json, os, subprocess, sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
obj_path = os.path.join(root, "data", "test_objectives.json")
set_path = os.path.join(root, "data", "regression_set.json")
res_path = os.path.join(root, "reports", "test-results.md")
man_path = os.path.join(root, "tests", "manifest.json")


def load(p, default):
    return json.load(open(p, encoding="utf-8")) if os.path.exists(p) else default


def answers():
    out = {}
    if os.path.exists(res_path):
        for line in open(res_path, encoding="utf-8"):
            parts = [p.strip() for p in line.split(" | ")]
            if len(parts) >= 5 and parts[2] in ("PASS", "BROKEN"):
                out.setdefault(parts[1], []).append(parts[2])
    return out


def sync():
    objs = {o["id"]: o for o in load(obj_path, [])}
    reg = load(set_path, [])
    have = {r["id"] for r in reg}
    for id, seq in answers().items():
        if id in objs and id not in have and "BROKEN" in seq and seq[-1] == "PASS":
            reg.append({"id": id, "checks": objs[id].get("check", []), "since": datetime.date.today().isoformat()})
            print("regression set: added", id)
    json.dump(reg, open(set_path, "w", encoding="utf-8"), indent=1)
    open(set_path, "a").write("\n")


def verify():
    modes = {}
    for line in open(man_path, encoding="utf-8"):
        line = line.strip().rstrip(",")
        if line.startswith("{") and '"mode"' in line:
            try:
                m = json.loads(line)
                modes[m["mode"]] = m
            except ValueError:
                pass
    bad = 0
    for r in load(set_path, []):
        for c in r.get("checks", []):
            if c not in modes or modes[c].get("batch") is False:
                print("regression set: %s guards %s but that mode is missing or not batched" % (r["id"], c))
                bad += 1
    return bad == 0


def failed(modes):
    objs = load(obj_path, [])
    reg = load(set_path, [])
    for r in reg:
        hit = [m for m in modes if m in r.get("checks", [])]
        if not hit:
            continue
        for o in objs:
            if o["id"] == r["id"]:
                o["rev"] = int(o.get("rev", 1)) + 1
        with open(res_path, "a", encoding="utf-8") as f:
            f.write("%s | %s | REGRESSION | check | check %s failed again; objective reopened for Tim |\n" % (datetime.date.today(), r["id"], ",".join(hit)))
        print("REGRESSION: objective %s is guarded by %s which FAILED: reopened for Tim (do not hide this, tell him)" % (r["id"], ",".join(hit)))
    json.dump(objs, open(obj_path, "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    open(obj_path, "a").write("\n")
    subprocess.run([sys.executable, os.path.join(root, "tools", "stamp_objectives.py")], capture_output=True)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["--sync"]:
        sync()
    elif a[:1] == ["--verify"]:
        sys.exit(0 if verify() else 1)
    elif a[:1] == ["--failed"]:
        failed(a[1:])
    else:
        print(__doc__)
